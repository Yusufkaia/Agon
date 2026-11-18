import 'dart:math' as math;

import 'package:agon/data/analysis_models.dart';
import 'package:agon/features/analysis/analysis_service.dart';
import 'package:agon/features/analysis/pose/pose_metrics.dart';
import 'package:agon/features/analysis/pose/pose_track.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

/// Standing athlete, side view, ~450 px tall (pixels, origin top-left).
Map<int, Offset> _stand() => {
      J.nose: const Offset(200, 100),
      J.lEye: const Offset(196, 96),
      J.rEye: const Offset(204, 96),
      J.neck: const Offset(200, 150),
      J.lShoulder: const Offset(180, 155),
      J.rShoulder: const Offset(220, 155),
      J.lElbow: const Offset(170, 220),
      J.rElbow: const Offset(230, 220),
      J.lWrist: const Offset(165, 280),
      J.rWrist: const Offset(235, 280),
      J.root: const Offset(200, 300),
      J.lHip: const Offset(185, 300),
      J.rHip: const Offset(215, 300),
      J.lKnee: const Offset(185, 400),
      J.rKnee: const Offset(215, 400),
      J.lAnkle: const Offset(185, 500),
      J.rAnkle: const Offset(215, 500),
    };

PoseTrack _track(double seconds, void Function(double t, Map<int, Offset> j) pose, {int people = 1}) {
  const fps = 15.0;
  final frames = <PoseFrame>[];
  for (var i = 0; i < (seconds * fps).round(); i++) {
    final t = i / fps;
    final j = _stand();
    pose(t, j);
    frames.add(PoseFrame(
      t: t,
      people: people,
      joints: [for (var k = 0; k < J.count; k++) j[k]],
    ));
  }
  return PoseTrack(fps: fps, width: 400, height: 600, duration: seconds, frames: frames);
}

class _FakePose implements PoseSource {
  _FakePose(this.track);
  final PoseTrack? track;
  @override
  Future<PoseTrack?> analyze(String videoPath) async => track;
}

void main() {
  setUpAll(loadBundledContent);

  test('angle helpers', () {
    expect(angleAt(const Offset(0, -1), Offset.zero, const Offset(1, 0)), closeTo(90, 1e-9));
    expect(angleAt(const Offset(0, -1), Offset.zero, const Offset(0, 1)), closeTo(180, 1e-9));
    expect(leanFromVertical(const Offset(0, 100), const Offset(0, 0)), closeTo(0, 1e-9));
    expect(leanFromVertical(const Offset(0, 100), Offset(100 * math.tan(math.pi / 9), 0)), closeTo(20, 1e-6));
  });

  group('Free kick', () {
    final lean = 10 * math.pi / 180;
    // Right foot kicks at t = 1.0; left leg is the plant leg, bent to a known angle.
    final track = _track(2, (t, j) {
      j[J.lKnee] = const Offset(205, 400);
      j[J.neck] = Offset(200 - 150 * math.tan(lean), 150);
      // Three foot crossings in the run-up, then the kick.
      j[J.rAnkle] = Offset(
          t >= 1.0
              ? 415
              : (t >= 0.2 && t < 0.4) || (t >= 0.6)
                  ? 150
                  : 215,
          500);
    });
    late AnalysisSkill skill;
    late PoseAnalysis a;
    setUpAll(() {
      loadBundledContent();
      skill = AnalysisCatalog.byId('football.free_kick')!;
      a = PoseMetrics.analyze(skill, track);
    });
    final expectedKnee = angleAt(const Offset(185, 300), const Offset(205, 400), const Offset(185, 500));

    test('finds contact, plant knee, trunk lean and run-up steps', () {
      expect(a.usable, isTrue);
      expect(a.phaseTimes['contact'], closeTo(1.0, 0.1));
      expect(a.metrics['plant_knee'], closeTo(expectedKnee, 1));
      expect(a.metrics['trunk_lean'], closeTo(10, 1));
      expect(a.metrics['approach_steps'], 3);
      expect(a.phaseTimes['plant']!, lessThan(a.phaseTimes['contact']!));
      expect(a.phaseTimes['follow']!, greaterThan(a.phaseTimes['contact']!));
    });

    test('measured values drive the report: out-of-range plant knee is not "good"', () async {
      final report = await const SampleAnalysisService(stepDelay: Duration.zero)
          .analyze(
            AnalysisRequest(skill: skill, videoPath: '/nonexistent/x.mov', videoBytes: 1, durationSeconds: 2),
            (_) {},
          );
      expect(report.measured, isFalse, reason: 'no pose source → nothing measured');
      expect(report.metrics, isEmpty, reason: 'never invent measurements');

      final measured = await SampleAnalysisService(pose: _FakePose(track), stepDelay: Duration.zero).analyze(
        AnalysisRequest(skill: skill, videoPath: '/nonexistent/x.mov', videoBytes: 1, durationSeconds: 2),
        (_) {},
      );
      expect(measured.measured, isTrue);
      expect(measured.metrics['plant_knee'], a.metrics['plant_knee']);
      final plant = measured.phases.firstWhere((p) => p.phaseId == 'plant');
      expect(plant.t, a.phaseTimes['plant']);
      final inRange = a.metrics['plant_knee']! >= 135 && a.metrics['plant_knee']! <= 155;
      expect(plant.verdict == PhaseVerdict.good, inRange);
      expect(plant.note, contains('Ölçüm'));
    });
  });

  test('Free throw: load → release time, set-point elbow, knee bend', () {
    final track = _track(2, (t, j) {
      final bend = (t - 0.8).abs() < 0.03 ? 40.0 : 10.0;
      j[J.lKnee] = Offset(185 + bend, 400);
      j[J.rKnee] = Offset(215 + bend, 400);
      if ((t - 1.0).abs() < 0.03) {
        j[J.rElbow] = const Offset(260, 155);
        j[J.rWrist] = const Offset(260, 115);
      }
      if ((t - 1.2).abs() < 0.03) j[J.rWrist] = const Offset(240, 50);
    });
    final a = PoseMetrics.analyze(AnalysisCatalog.byId('basketball.free_throw')!, track);
    expect(a.phaseTimes['release'], closeTo(1.2, 0.04));
    expect(a.metrics['release_time'], closeTo(0.4, 0.07));
    expect(a.metrics['elbow'], closeTo(90, 1));
    expect(a.metrics['knee_bend'], closeTo(180 - 2 * math.atan(40 / 100) * 180 / math.pi, 1));
  });

  test('Rebound: hip rise becomes an estimated jump height', () {
    final track = _track(2, (t, j) {
      if ((t - 1.0).abs() < 0.03) {
        j[J.lHip] = const Offset(185, 240);
        j[J.rHip] = const Offset(215, 240);
      }
    });
    final a = PoseMetrics.analyze(AnalysisCatalog.byId('basketball.rebound')!, track);
    const stature = 400 / 0.89;
    expect(a.metrics['jump_height'], closeTo(60 / stature * PoseMetrics.assumedStatureCm, 1));
  });

  test('Tennis serve: contact height in % of stature', () {
    final track = _track(2, (t, j) {
      if ((t - 1.0).abs() < 0.03) j[J.rWrist] = const Offset(230, -150);
    });
    final a = PoseMetrics.analyze(AnalysisCatalog.byId('tennis.serve')!, track);
    expect(a.phaseTimes['contact'], closeTo(1.0, 0.04));
    expect(a.metrics['contact_height'], closeTo((500 + 150) / (400 / 0.89) * 100, 1));
  });

  group('Unusable clips', () {
    test('nobody in frame', () async {
      final empty = PoseTrack(
        fps: 15,
        width: 400,
        height: 600,
        duration: 2,
        frames: [for (var i = 0; i < 30; i++) PoseFrame(t: i / 15, people: 0, joints: List.filled(J.count, null))],
      );
      final a = PoseMetrics.analyze(AnalysisCatalog.byId('volleyball.spike')!, empty);
      expect(a.usable, isFalse);
      await expectLater(
        SampleAnalysisService(pose: _FakePose(empty), stepDelay: Duration.zero).analyze(
          AnalysisRequest(skill: AnalysisCatalog.byId('volleyball.spike')!, videoPath: '/x', videoBytes: 1, durationSeconds: 2),
          (_) {},
        ),
        throwsA(isA<AnalysisRejected>().having((e) => e.reason, 'reason', RejectReason.noPerson)),
      );
    });

    test('two people most of the time', () async {
      final crowd = _track(2, (_, _) {}, people: 2);
      await expectLater(
        SampleAnalysisService(pose: _FakePose(crowd), stepDelay: Duration.zero).analyze(
          AnalysisRequest(skill: AnalysisCatalog.byId('tennis.forehand')!, videoPath: '/x', videoBytes: 1, durationSeconds: 2),
          (_) {},
        ),
        throwsA(isA<AnalysisRejected>().having((e) => e.reason, 'reason', RejectReason.crowded)),
      );
    });
  });

  test('pose track survives the sidecar JSON round trip', () {
    final track = _track(1, (t, j) => j[J.rWrist] = Offset(235, 280 - t * 100));
    final back = PoseTrack.fromMap(track.toMap());
    expect(back.frames.length, track.frames.length);
    expect(back.frames[7][J.rWrist]!.dy, closeTo(track.frames[7][J.rWrist]!.dy, 0.1));
    expect(back.at(0.5)!.t, closeTo(0.5, 0.04));
  });

  test('every skill gets a time for every phase from a plain track', () {
    final track = _track(3, (t, j) {
      final x = 215.0 + (t > 1.5 ? 200.0 : 0.0);
      j[J.rAnkle] = Offset(x, 500);
      j[J.rWrist] = Offset(235, t > 1.4 && t < 1.6 ? 40.0 : 280.0);
    });
    for (final skill in AnalysisCatalog.skills) {
      final a = PoseMetrics.analyze(skill, track);
      for (final p in skill.phases) {
        expect(a.phaseTimes[p.id], isNotNull, reason: '${skill.id}.${p.id}');
        expect(a.phaseTimes[p.id], inInclusiveRange(0, 3), reason: '${skill.id}.${p.id}');
      }
    }
  });
}
