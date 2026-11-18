import 'dart:async';
import 'dart:io';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';

import '../../data/analysis_models.dart';
import '../../data/content.dart';
import 'analysis_service.dart';
import 'pose/pose_track.dart';

/// Real analysis (A4): measure on the phone → upload to the user's own Storage
/// folder → `analyze_video` (Gemini on Vertex AI, server/main.py) → report.
/// The server deletes the upload; the local copy stays for replay.
class FirebaseAnalysisService implements AnalysisService {
  const FirebaseAnalysisService({this.pose, this.region = 'europe-west1'});
  final PoseSource? pose;
  final String region;

  @override
  Future<AnalysisReport> analyze(AnalysisRequest req, void Function(AnalysisStep) onStep) async {
    onStep(AnalysisStep.pose);
    final measured = await measureOnDevice(req, pose);

    onStep(AnalysisStep.upload);
    final auth = FirebaseAuth.instance;
    final user = auth.currentUser ?? (await auth.signInAnonymously()).user!;
    final ext = req.videoPath.contains('.') ? req.videoPath.substring(req.videoPath.lastIndexOf('.')).toLowerCase() : '.mov';
    final path = 'uploads/${user.uid}/${DateTime.now().microsecondsSinceEpoch}$ext';
    await FirebaseStorage.instance.ref(path).putFile(
          File(req.videoPath),
          SettableMetadata(contentType: ext == '.mov' ? 'video/quicktime' : 'video/mp4'),
        );

    onStep(AnalysisStep.check);
    // The server checks and coaches in one call; flip to "coach" after a moment.
    final coachTimer = Timer(const Duration(seconds: 4), () => onStep(AnalysisStep.coach));
    try {
      final result = await FirebaseFunctions.instanceFor(region: region)
          .httpsCallable('analyze_video', options: HttpsCallableOptions(timeout: const Duration(minutes: 3)))
          .call<Map<String, dynamic>>(requestBody(req, path, measured?.metrics ?? const {}, measured?.phaseTimes ?? const {}));
      onStep(AnalysisStep.coach);
      return reportFromServer(result.data, now: DateTime.now(), videoPath: req.videoPath);
    } on FirebaseFunctionsException catch (e) {
      throw mapError(e.code, e.details);
    } finally {
      coachTimer.cancel();
    }
  }

  /// Payload for `analyze_video` (validated again on the server).
  static Map<String, Object?> requestBody(
    AnalysisRequest req,
    String storagePath,
    Map<String, double> metrics,
    Map<String, double> phaseTimes,
  ) =>
      {
        'skill': req.skill.id,
        'path': storagePath,
        'duration': req.durationSeconds,
        'lang': Content.language,
        'metrics': metrics,
        'phaseTimes': phaseTimes,
        if (req.previous case final p?) 'previous': {'score': p.score, 'metrics': p.metrics, 'hook': p.hook},
      };

  /// Server report (server/agon_analysis/validate.py) → app model.
  static AnalysisReport reportFromServer(Map<String, dynamic> data, {required DateTime now, required String videoPath}) =>
      AnalysisReport.fromJson({
        ...data,
        'id': 'a${now.microsecondsSinceEpoch}',
        'at': now.toIso8601String(),
        'video': videoPath,
        'sample': false,
      });

  static Exception mapError(String code, Object? details) => switch (code) {
        'resource-exhausted' => const AnalysisQuotaExceeded(),
        'failed-precondition' => AnalysisRejected(
            AnalysisRejected.fromServer(details is Map ? details['reason'] as String? : null),
          ),
        _ => Exception('analysis failed: $code'),
      };
}
