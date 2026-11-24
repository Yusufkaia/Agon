import 'dart:convert';
import 'dart:io';

import 'package:agon/data/analysis_models.dart';
import 'package:agon/data/models.dart';
import 'package:agon/features/analysis/analysis_service.dart';
import 'package:agon/features/analysis/analysis_videos.dart';
import 'package:agon/features/analysis/firebase_analysis_service.dart';
import 'package:agon/features/analysis/pose/pose_metrics.dart';
import 'package:agon/features/analysis/analysis_screen.dart';
import 'package:agon/features/analysis/report_screen.dart';
import 'package:agon/features/analysis/skill_screen.dart';
import 'package:agon/main.dart';
import 'package:agon/state/analysis_state.dart';
import 'package:agon/state/entitlements.dart';
import 'package:agon/state/settings_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

AnalysisRequest _req(String skillId, {int bytes = 4200000, double seconds = 6.4}) => AnalysisRequest(
      skill: AnalysisCatalog.byId(skillId)!,
      videoPath: '/tmp/x.mov',
      videoBytes: bytes,
      durationSeconds: seconds,
    );

Future<ProviderContainer> _container([Map<String, Object> prefs = const {}]) async {
  SharedPreferences.setMockInitialValues(prefs);
  final p = await SharedPreferences.getInstance();
  final c = ProviderContainer(overrides: [sharedPrefsProvider.overrideWithValue(p)]);
  addTearDown(c.dispose);
  return c;
}

Finder _scroller(Finder screen) =>
    find.descendant(of: screen, matching: find.byType(Scrollable)).first;

/// Scrolls [target] into the middle of [screen]'s list (clear of the tab bar).
Future<void> _reveal(WidgetTester tester, Finder target, Finder screen) async {
  await tester.scrollUntilVisible(target, 200, scrollable: _scroller(screen));
  final y = tester.getCenter(target).dy;
  if (y > 560) {
    await tester.drag(_scroller(screen), Offset(0, 420 - y));
    await tester.pumpAndSettle();
  }
}

void main() {
  setUpAll(loadBundledContent);
  tearDown(() => AnalysisController.clock = DateTime.now);

  group('Skill catalogue', () {
    final raw = (jsonDecode(File('assets/content/analysis_skills.json').readAsStringSync()) as List)
        .cast<Map<String, dynamic>>();

    test('four sports, no Formula 1, every skill complete', () {
      expect(AnalysisCatalog.sports, isNot(contains(SportType.formula1)));
      expect({for (final s in AnalysisCatalog.skills) s.sport}, AnalysisCatalog.sports.toSet());
      expect(AnalysisCatalog.forSport(SportType.football).map((s) => s.title),
          containsAll(['Frikik', 'Penaltı', 'Uzaktan şut']));
      for (final s in AnalysisCatalog.skills) {
        expect(s.phases.length, greaterThanOrEqualTo(3), reason: s.id);
        expect(s.phases.fold<double>(0, (a, p) => a + p.weight), closeTo(1, 1e-9), reason: s.id);
        expect(s.metrics, isNotEmpty, reason: s.id);
        for (final m in s.metrics) {
          expect(m.lo, lessThanOrEqualTo(m.hi), reason: '${s.id}.${m.id}');
        }
        expect(s.profiles.length, 4, reason: s.id);
        expect(s.guide.length, greaterThanOrEqualTo(3), reason: s.id);
        expect(s.minSeconds, lessThan(s.maxSeconds), reason: s.id);
      }
    });

    test('every text exists in TR, EN and DE', () {
      void check(Object? f, String where) {
        expect(f, isA<Map>(), reason: where);
        for (final lang in ['tr', 'en', 'de']) {
          expect(((f as Map)[lang] as String?)?.trim(), isNotEmpty, reason: '$where.$lang');
        }
      }

      for (final s in raw) {
        check(s['title'], '${s['id']}.title');
        for (final g in s['guide'] as List) {
          check(g, '${s['id']}.guide');
        }
        for (final p in s['phases'] as List) {
          check(p['title'], '${s['id']}.phase');
        }
        for (final m in s['metrics'] as List) {
          check(m['title'], '${s['id']}.metric');
        }
        for (final p in s['profiles'] as List) {
          check(p['title'], '${s['id']}.profile');
          check(p['text'], '${s['id']}.profile.text');
        }
      }
    });
  });

  group('Sample reports', () {
    test('same video → same report; every finding carries evidence', () {
      for (final skill in AnalysisCatalog.skills) {
        final a = SampleReports.build(_req(skill.id), now: DateTime(2026, 11, 18));
        final b = SampleReports.build(_req(skill.id), now: DateTime(2026, 11, 18, 0, 1));
        expect(a.score, b.score, reason: skill.id);
        expect(a.phases.map((p) => p.score), b.phases.map((p) => p.score), reason: skill.id);
        expect(a.score, inInclusiveRange(0, 100));
        expect(a.sample, isTrue);
        expect(a.hook, isNotEmpty);
        expect(skill.profile(a.profileId), isNotNull);
        expect(a.phases.map((p) => p.phaseId), skill.phases.map((p) => p.id));
        for (final p in a.phases) {
          expect(p.t, inInclusiveRange(0, 6.4), reason: '${skill.id}.${p.phaseId}');
          expect(p.note, isNotEmpty);
        }
        expect(a.fixes.length, lessThanOrEqualTo(3));
        for (final f in a.fixes) {
          expect(f.t, isNotNull);
          expect(f.drill, isNotEmpty);
        }
        expect(a.metrics, isEmpty, reason: 'without a pose track nothing is measured (never invented)');
        expect(a.measured, isFalse);
      }
    });

    test('score is the weighted phase average', () {
      final skill = AnalysisCatalog.byId('football.free_kick')!;
      final r = SampleReports.build(_req(skill.id, bytes: 99), now: DateTime(2026));
      final expected = r.phases.fold<double>(0, (s, p) => s + p.score * skill.phase(p.phaseId)!.weight).round();
      expect(r.score, expected);
      expect(r.level, AnalysisReport.levelFor(r.score));
    });

    test('report survives a JSON round trip', () {
      final r = SampleReports.build(_req('tennis.serve'), now: DateTime(2026, 11, 18));
      final back = AnalysisReport.fromJson(jsonDecode(jsonEncode(r.toJson())) as Map<String, dynamic>);
      expect(back.score, r.score);
      expect(back.phases.length, r.phases.length);
      expect(back.metrics, r.metrics);
      expect(back.hook, r.hook);
    });
  });

  group('Quota (free 1 / Pro 30 a month)', () {
    test('entitlement numbers', () {
      expect(const Entitlements(isPro: false).analysesPerMonth, 1);
      expect(const Entitlements(isPro: true).analysesPerMonth, 30);
      expect(const Entitlements(isPro: false).analysisFullReport, isFalse);
      expect(const Entitlements(isPro: false).analysisHistoryLimit, 3);
      expect(const Entitlements(isPro: true).analysisHistoryLimit, isNull);
    });

    test('free: one analysis, then none until next month', () async {
      AnalysisController.clock = () => DateTime(2026, 11, 18);
      final c = await _container();
      final ctrl = c.read(analysisProvider.notifier);
      const free = Entitlements(isPro: false);
      expect(ctrl.remaining(free), 1);
      ctrl.addReport(SampleReports.build(_req('football.penalty'), now: DateTime(2026, 11, 18)));
      expect(ctrl.remaining(free), 0);
      expect(ctrl.remaining(const Entitlements(isPro: true)), 29);

      AnalysisController.clock = () => DateTime(2026, 12, 1);
      ctrl.refreshMonth();
      expect(ctrl.remaining(free), 1);
      expect(c.read(analysisProvider).reports, hasLength(1), reason: 'history is kept');
    });

    test('history, quota and consent persist across launches', () async {
      AnalysisController.clock = () => DateTime(2026, 11, 18);
      final c1 = await _container();
      final ctrl = c1.read(analysisProvider.notifier)
        ..giveConsent()
        ..addReport(SampleReports.build(_req('volleyball.spike'), now: DateTime(2026, 11, 18)));
      expect(ctrl.remaining(const Entitlements(isPro: true)), 29);
      final stored = (await SharedPreferences.getInstance()).getString(AnalysisController.storageKey)!;

      final c2 = await _container({AnalysisController.storageKey: stored});
      final s = c2.read(analysisProvider);
      expect(s.consented, isTrue);
      expect(s.usedThisMonth, 1);
      expect(s.reports.single.skillId, 'volleyball.spike');
    });

    test('previousFor finds the earlier attempt at the same move', () async {
      AnalysisController.clock = () => DateTime(2026, 11, 18);
      final c = await _container();
      final ctrl = c.read(analysisProvider.notifier);
      final first = SampleReports.build(_req('basketball.free_throw', bytes: 1), now: DateTime(2026, 11, 18, 10));
      final other = SampleReports.build(_req('tennis.serve', bytes: 2), now: DateTime(2026, 11, 18, 11));
      final second = SampleReports.build(_req('basketball.free_throw', bytes: 3), now: DateTime(2026, 11, 18, 12));
      ctrl
        ..addReport(first)
        ..addReport(other)
        ..addReport(second);
      expect(ctrl.previousFor('basketball.free_throw', before: second.id)?.id, first.id);
      expect(ctrl.previousFor('basketball.free_throw', before: first.id), isNull);
    });

    test('corrupt storage starts clean instead of crashing', () async {
      final c = await _container({AnalysisController.storageKey: '{not json'});
      expect(c.read(analysisProvider).reports, isEmpty);
    });
  });

  group('Screens', () {
    Future<void> openReport(WidgetTester tester, {required bool pro}) async {
      AnalysisController.clock = () => DateTime(2026, 11, 18);
      final report = SampleReports.build(
        _req('football.free_kick'),
        now: DateTime(2026, 11, 18),
        pose: const PoseAnalysis(
          metrics: {'plant_knee': 128, 'trunk_lean': 12, 'approach_steps': 4},
          phaseTimes: {'approach': 0.6, 'plant': 1.1, 'contact': 1.2, 'follow': 1.5},
          detectedRatio: 0.9,
          crowded: false,
        ),
      );
      final state = AnalysisState(reports: [report], month: '2026-11', usedThisMonth: 1, consented: true);
      SharedPreferences.setMockInitialValues({
        'settings.locale': 'tr',
        AnalysisController.storageKey: jsonEncode(state.toJson()),
      });
      final p = await SharedPreferences.getInstance();
      tester.view.physicalSize = const Size(1179, 2556);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          sharedPrefsProvider.overrideWithValue(p),
          entitlementsProvider.overrideWithValue(Entitlements(isPro: pro)),
        ],
        child: const AgonApp(),
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.text('AI Analiz'));
      await tester.pumpAndSettle();
      await _reveal(tester, find.text('Frikik').last, find.byType(AnalysisScreen));
      await tester.tap(find.text('Frikik').last);
      await tester.pumpAndSettle();
    }

    testWidgets('Pro sees phases, measurements and every fix', (tester) async {
      await openReport(tester, pro: true);
      expect(find.text('ÖRNEK RAPOR'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Aşama aşama'), 300, scrollable: _scroller(find.byType(ReportScreen)));
      expect(find.text('Aşama aşama'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Ölçümler'), 300, scrollable: _scroller(find.byType(ReportScreen)));
      expect(find.text('Ölçümler'), findsOneWidget);
      expect(find.text('Videondan ölçüldü'), findsOneWidget);
      expect(find.text('Tam rapor Agon Pro\'da'), findsNothing);
      await tester.scrollUntilVisible(find.text('PDF olarak dışa aktar'), 300, scrollable: _scroller(find.byType(ReportScreen)));
      expect(find.text('PDF olarak dışa aktar'), findsOneWidget);
    });

    testWidgets('Free sees score, hook, one fix and the Pro lock', (tester) async {
      await openReport(tester, pro: false);
      await tester.scrollUntilVisible(find.text('Tam rapor Agon Pro\'da'), 300, scrollable: _scroller(find.byType(ReportScreen)));
      expect(find.text('Aşama aşama'), findsNothing);
      expect(find.text('Ölçümler'), findsNothing);
      expect(find.text('2'), findsNothing, reason: 'only the first fix is numbered');
    });

    testWidgets('Free user without quota gets the Pro alert, not the camera', (tester) async {
      AnalysisController.clock = () => DateTime(2026, 11, 18);
      SharedPreferences.setMockInitialValues({
        'settings.locale': 'tr',
        AnalysisController.storageKey: jsonEncode(const AnalysisState(month: '2026-11', usedThisMonth: 1, consented: true).toJson()),
      });
      final p = await SharedPreferences.getInstance();
      tester.view.physicalSize = const Size(1179, 2556);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          sharedPrefsProvider.overrideWithValue(p),
          entitlementsProvider.overrideWithValue(const Entitlements(isPro: false)),
        ],
        child: const AgonApp(),
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.text('AI Analiz'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Futbol').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Frikik'));
      await tester.pumpAndSettle();
      expect(find.byType(SkillScreen), findsOneWidget);
      await _reveal(tester, find.text('Kamerayla çek'), find.byType(SkillScreen));
      await tester.tap(find.text('Kamerayla çek'));
      await tester.pumpAndSettle();
      expect(find.text('Bu ayın analiz hakkı doldu'), findsOneWidget);
    });
  });

  group('Server contract (A4)', () {
    test('request body carries the measurements and the previous attempt', () {
      final prev = SampleReports.build(_req('football.free_kick'), now: DateTime(2026, 11, 1));
      final req = AnalysisRequest(
        skill: AnalysisCatalog.byId('football.free_kick')!,
        videoPath: '/v/a.mov',
        videoBytes: 1,
        durationSeconds: 6.4,
        previous: prev,
      );
      final body = FirebaseAnalysisService.requestBody(req, 'uploads/u1/1.mov', {'plant_knee': 128}, {'contact': 2.1});
      expect(body['skill'], 'football.free_kick');
      expect(body['path'], 'uploads/u1/1.mov');
      expect(body['duration'], 6.4);
      expect(body['lang'], 'tr');
      expect(body['metrics'], {'plant_knee': 128});
      expect((body['previous']! as Map)['score'], prev.score);
    });

    test('server report (server/agon_analysis/validate.py shape) becomes an app report', () {
      final r = FirebaseAnalysisService.reportFromServer({
        'skill': 'football.free_kick',
        'score': 71,
        'level': 'intermediate',
        'hook': 'At 2.1 s your head lifts before contact.',
        'profile': 'curler',
        'phases': [
          {'phase': 'contact', 'score': 62, 't': 2.1, 'note': 'Head comes up at 2.1 s.', 'verdict': 'improve'},
        ],
        'fixes': [
          {'title': 'Head down', 'why': 'Your head lifts at 2.1 s.', 'drill': '10 slow strikes.', 't': 2.1},
        ],
        'observations': [
          {'t': 1.2, 'text': 'Your free arm stays glued to your side.'},
        ],
        'metrics': {'plant_knee': 128.0},
        'confidence': 0.82,
        'sample': false,
        'measured': true,
        'prompt': 'v1',
      }, now: DateTime(2026, 11, 18), videoPath: '/v/a.mov');
      expect(r.sample, isFalse);
      expect(r.measured, isTrue);
      expect(r.score, 71);
      expect(r.phases.single.verdict, PhaseVerdict.improve);
      expect(r.observations.single.t, 1.2);
      expect(r.videoPath, '/v/a.mov');
      expect(r.promptVersion, 'v1');
    });

    test('server errors map to quota / rejection', () {
      expect(FirebaseAnalysisService.mapError('resource-exhausted', null), isA<AnalysisQuotaExceeded>());
      final e = FirebaseAnalysisService.mapError('failed-precondition', {'reason': 'several_people'});
      expect(e, isA<AnalysisRejected>().having((x) => x.reason, 'reason', RejectReason.crowded));
      expect(
        FirebaseAnalysisService.mapError('failed-precondition', {'reason': 'not_this_move'}),
        isA<AnalysisRejected>().having((x) => x.reason, 'reason', RejectReason.notThisMove),
      );
      expect(FirebaseAnalysisService.mapError('internal', null), isNot(isA<AnalysisRejected>()));
    });

    test('progress steps are reported in screen order', () async {
      final steps = <AnalysisStep>[];
      await const SampleAnalysisService(stepDelay: Duration.zero).analyze(_req('tennis.serve'), steps.add);
      expect(steps, AnalysisStep.values);
    });
  });

  // iOS moves the app container on every update; stored absolute paths go stale.
  test('a report video is found by name after the app container moves', () {
    final now = Directory.systemTemp.createTempSync('agon_videos');
    addTearDown(() => now.deleteSync(recursive: true));
    File('${now.path}/1795.mp4').writeAsStringSync('x');
    AnalysisVideos.directoryForTest = now.path;
    addTearDown(() => AnalysisVideos.directoryForTest = null);

    const stale = '/var/mobile/Containers/Data/Application/OLD-UUID/Documents/analysis/1795.mp4';
    expect(AnalysisVideos.resolve(stale), '${now.path}/1795.mp4');
    expect(AnalysisVideos.resolve('${now.path}/1795.mp4'), '${now.path}/1795.mp4');
    expect(AnalysisVideos.resolve('/old/analysis/missing.mp4'), isNull);
    expect(AnalysisVideos.resolve(null), isNull);
  });
}
