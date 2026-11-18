// Tests for the experience phases D1–D5 (docs/experience-plan.md).

import 'package:agon/core/fx/fx.dart';
import 'package:agon/core/scene/scene_background.dart';
import 'package:agon/core/widgets/celebration.dart';
import 'package:agon/data/content.dart';
import 'package:agon/data/models.dart';
import 'package:agon/data/story_markup.dart';
import 'package:agon/features/arena/arena_screen.dart';
import 'package:agon/main.dart';
import 'package:agon/state/player_state.dart';
import 'package:agon/state/settings_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

Future<ProviderContainer> _pumpApp(WidgetTester tester, {bool reduceMotion = false}) async {
  SharedPreferences.setMockInitialValues({'settings.locale': 'tr'});
  final prefs = await SharedPreferences.getInstance();
  tester.view.physicalSize = const Size(1206, 2622);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final container = ProviderContainer(overrides: [sharedPrefsProvider.overrideWithValue(prefs)]);
  addTearDown(container.dispose);
  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: MediaQuery(
      data: MediaQueryData.fromView(tester.view).copyWith(disableAnimations: reduceMotion),
      child: const AgonApp(),
    ),
  ));
  await tester.pumpAndSettle();
  return container;
}

void main() {
  setUpAll(loadBundledContent);

  group('D1 · story markup', () {
    test('parses highlights with and without notes', () {
      final s = parseStoryMarkup('Skor [[score:0-3|Devre arası]] ve [[time:6 dakika]]!');
      expect(s, hasLength(5));
      expect(s[1], isA<HighlightSegment>());
      final h = s[1] as HighlightSegment;
      expect((h.kind, h.text, h.note), (HighlightKind.score, '0-3', 'Devre arası'));
      expect((s[3] as HighlightSegment).note, isNull);
      expect(stripStoryMarkup('a [[record:b|c]] d'), 'a b d');
    });

    test('unknown kinds degrade to plain text', () {
      final s = parseStoryMarkup('x [[color:y]] z');
      expect(s.whereType<HighlightSegment>(), isEmpty);
      expect(stripStoryMarkup('x [[color:y]] z'), 'x y z');
    });

    test('chapter 1 stories have summaries, highlights and 3–4 branch questions', () {
      for (final st in Content.chapters.first.stages) {
        expect(st.summary, isNotEmpty);
        expect(st.paragraphs.any((p) => parseStoryMarkup(p).any((x) => x is HighlightSegment)), isTrue);
        expect(st.branchQuestions.length, inInclusiveRange(3, 4), reason: st.id);
        for (final q in st.branchQuestions) {
          expect(q.answerIndex, inInclusiveRange(0, q.options.length - 1));
        }
      }
    });
  });

  group('D1 · key economy', () {
    late ProviderContainer c;
    late PlayerController p;
    late StoryStage stage;

    setUp(() async {
      stage = Content.chapters.first.stages.first;
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      c = ProviderContainer(overrides: [sharedPrefsProvider.overrideWithValue(prefs)]);
      p = c.read(playerProvider.notifier);
    });
    tearDown(() => c.dispose());

    test('answering every branch completes the stage once and earns one key', () {
      for (var i = 0; i < stage.branchQuestions.length; i++) {
        final done = p.answerBranch(stage, i, correct: i.isEven);
        expect(done, i == stage.branchQuestions.length - 1);
      }
      expect(c.read(playerProvider).completedStages, contains(stage.id));
      expect(c.read(playerProvider).keys, 1);
      expect(p.answerBranch(stage, 0, correct: true), isFalse); // no double count
      expect(c.read(playerProvider).keys, 1);
    });

    test('free detailed read spends a key; re-read and Pro are free; no key → refused', () {
      expect(p.unlockDetailedRead(stage.id, free: false), isFalse);
      for (var i = 0; i < stage.branchQuestions.length; i++) {
        p.answerBranch(stage, i, correct: true);
      }
      expect(c.read(playerProvider).keys, 1);
      expect(p.unlockDetailedRead(stage.id, free: false), isTrue);
      expect(c.read(playerProvider).keys, 0);
      expect(p.unlockDetailedRead(stage.id, free: false), isTrue); // already read
      expect(p.unlockDetailedRead('other', free: true), isTrue); // Pro
      expect(c.read(playerProvider).keys, 0);
    });

    test('bonus gives a key only when correct', () {
      p.completeBonus('b1', correct: false);
      p.completeBonus('b2', correct: true);
      p.completeBonus('b2', correct: true);
      expect(c.read(playerProvider).keys, 1);
    });
  });

  group('D2 · scene backgrounds', () {
    testWidgets('figure tiles are recorded once, not per frame', (tester) async {
      await _pumpApp(tester);
      final before = SceneCache.recordings;
      final list = find.descendant(of: find.byType(ArenaScreen), matching: find.byType(Scrollable)).first;
      for (var i = 0; i < 6; i++) {
        await tester.drag(list, const Offset(0, 300));
        await tester.pump(const Duration(milliseconds: 16));
      }
      // Scrolling may reveal at most a couple of new sport sets, never one per frame.
      expect(SceneCache.recordings - before, lessThanOrEqualTo(3));
    });

    test('cycle resolver crossfades between consecutive sets', () {
      final r = SceneResolvers.cycle(const [FigureSet.trivia, FigureSet.scoreboard], every: 100);
      expect(r(10, 800).a, FigureSet.trivia);
      expect(r(10, 800).t, 0);
      expect(r(95, 800).t, greaterThan(0.5));
      expect(r(150, 800).a, FigureSet.scoreboard);
    });

    test('every sport has its own figure set', () {
      expect(SportType.values.map(FigureSet.forSport).toSet(), hasLength(SportType.values.length));
    });
  });

  group('D3/D5 · effects and GPU budget', () {
    testWidgets('no live blur inside the scrolling Arena', (tester) async {
      await _pumpApp(tester);
      final list = find.descendant(of: find.byType(ArenaScreen), matching: find.byType(ListView));
      expect(find.descendant(of: list, matching: find.byType(BackdropFilter)), findsNothing);
    });

    testWidgets('inactive tabs are offstage (not painted)', (tester) async {
      await _pumpApp(tester);
      expect(find.text('Sorgula'), findsNothing); // Trivia tab content (Mystery Athlete card)
      await tester.tap(find.text('Trivia').last);
      await tester.pumpAndSettle();
      expect(find.text('Sorgula'), findsOneWidget);
    });

    testWidgets('Reduce Motion skips confetti and bursts', (tester) async {
      await _pumpApp(tester, reduceMotion: true);
      final ctx = tester.element(find.byType(ArenaScreen));
      expect(Fx.reduced(ctx), isTrue);
      final overlayBefore = find.byType(CustomPaint).evaluate().length;
      CelebrationOverlay.show(ctx, heavyHaptics: false);
      FxBurst.at(ctx, const Offset(100, 100));
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(CustomPaint).evaluate().length, overlayBefore);
    });

    testWidgets('streak / key / star increases never throw during build', (tester) async {
      final c = await _pumpApp(tester);
      final p = c.read(playerProvider.notifier);
      p.completeDailyTask(); // streak 0 → 1 (top bar ignite)
      p.completeBonus('ch1-b0', correct: true); // keys 0 → 1 (Arena header ignite)
      p.addReward(stars: 20); // stars fly into the top bar
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(tester.takeException(), isNull);
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);
    });

    testWidgets('story card opens from the first stage and shows the summary', (tester) async {
      await _pumpApp(tester);
      await tester.tap(find.text('1').first);
      await tester.pumpAndSettle();
      expect(find.text('İstanbul Mucizesi'), findsWidgets);
      expect(find.text('Devam et'), findsWidgets);
      expect(find.text('Detaylı oku'), findsOneWidget);
    });
  });
}
