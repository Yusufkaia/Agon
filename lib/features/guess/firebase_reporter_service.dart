import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../core/firebase_bootstrap.dart';
import '../../data/content.dart';
import '../../data/models.dart';
import 'reporter_service.dart';

/// Mystery Athlete on the server (server/agon_guess, docs/guess-backend.md):
/// `guess_case`, `guess_ask`, `guess_submit` (names are typed freely; no list). The hidden athlete,
/// the question counter and the 3-day rhythm all live there.
class FirebaseReporterService implements ReporterService {
  FirebaseReporterService({this.region = 'europe-west1'});
  final String region;

  Future<Map<String, dynamic>> _call(String name, Map<String, Object?> body) async {
    if (!FirebaseBootstrap.ready) throw const ReporterException(ReporterError.unavailable);
    try {
      final auth = FirebaseAuth.instance;
      if (auth.currentUser == null) await auth.signInAnonymously();
      final r = await FirebaseFunctions.instanceFor(region: region)
          .httpsCallable(name, options: HttpsCallableOptions(timeout: const Duration(seconds: 30)))
          .call<Map<String, dynamic>>(body);
      return Map<String, dynamic>.from(r.data);
    } on FirebaseFunctionsException catch (e) {
      throw ReporterException(errorFor(e.code, e.details));
    } on ReporterException {
      rethrow;
    } on Object {
      throw const ReporterException(ReporterError.unavailable);
    }
  }

  /// Server error → app error (server/main.py `_GUESS_CODES`).
  static ReporterError errorFor(String code, Object? details) {
    final reason = details is Map ? details['reason'] : null;
    return switch (reason) {
      'limit' => ReporterError.outOfQuestions,
      'rate' => ReporterError.rateLimited,
      'daily' => ReporterError.dailyLimit,
      'solved' => ReporterError.solved,
      'no_case' => ReporterError.caseExpired,
      _ => ReporterError.unavailable,
    };
  }

  static List<String> _sports(Set<SportType> s) => [for (final x in s) x.name];

  /// `guess_case` JSON → model. Unknown sport falls back to football (never shown anyway).
  static GuessCase caseFromJson(Map<String, dynamic> j) {
    final athlete = j['athlete'] is Map ? Map<String, dynamic>.from(j['athlete'] as Map) : null;
    return GuessCase(
      caseNumber: (j['caseNumber'] as num?)?.toInt() ?? 0,
      sport: SportType.values.asNameMap()[j['sport']] ?? SportType.football,
      expiresAt: DateTime.tryParse(j['expiresAt'] as String? ?? '')?.toLocal() ??
          DateTime.now().add(const Duration(days: 3)),
      questionsUsed: (j['questionsUsed'] as num?)?.toInt() ?? 0,
      maxQuestions: (j['maxQuestions'] as num?)?.toInt(),
      solved: j['solved'] == true,
      lost: j['lost'] == true,
      attemptsLeft: (j['attemptsLeft'] as num?)?.toInt(),
      revealedName: athlete?['name'] as String?,
      revealedSummary: athlete?['summary'] as String?,
      revealedImageId: athlete?['imageId'] as String?,
      history: [
        for (final e in (j['history'] as List? ?? const []))
          if (e is Map) ('${e['q'] ?? ''}', '${e['a'] ?? ''}'),
      ],
      named: [
        for (final e in (j['named'] as List? ?? const []))
          if (e is Map) ('${e['name'] ?? ''}', '${e['result'] ?? 'wrong'}'),
      ],
    );
  }

  static ReporterReply replyFromJson(Map<String, dynamic> j) => ReporterReply(
        verdict: ReporterVerdict.values.asNameMap()[j['verdict']] ?? ReporterVerdict.partly,
        text: j['text'] as String? ?? '',
        consumesQuestion: j['consumesQuestion'] == true,
        questionsUsed: (j['questionsUsed'] as num?)?.toInt(),
        repeat: j['repeat'] == true,
      );

  @override
  Future<GuessCase> currentCase(Set<SportType> sports, {bool forceNew = false}) async =>
      caseFromJson(await _call('guess_case', {'sports': _sports(sports), 'forceNew': forceNew, 'lang': Content.language}));

  @override
  Future<ReporterReply> ask(String question) async =>
      replyFromJson(await _call('guess_ask', {'question': question, 'lang': Content.language}));

  @override
  Future<GuessOutcome> submitGuess(String athleteName) async {
    return outcomeFromJson(await _call('guess_submit', {'name': athleteName, 'lang': Content.language}));
  }

  static GuessOutcome outcomeFromJson(Map<String, dynamic> j) {
    final a = j['athlete'] is Map ? Map<String, dynamic>.from(j['athlete'] as Map) : null;
    return GuessOutcome(
      result: GuessResult.values.asNameMap()[j['result']] ??
          (j['correct'] == true ? GuessResult.correct : GuessResult.wrong),
      attemptsLeft: (j['attemptsLeft'] as num?)?.toInt(),
      attemptUsed: j['used'] == true,
      athleteName: a?['name'] as String?,
      summary: a?['summary'] as String?,
      imageId: a?['imageId'] as String?,
    );
  }

}
