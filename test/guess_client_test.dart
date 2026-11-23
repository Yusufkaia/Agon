import 'dart:convert';
import 'dart:io';

import 'package:agon/data/models.dart';
import 'package:agon/features/guess/firebase_reporter_service.dart';
import 'package:agon/features/guess/guess_controller.dart';
import 'package:agon/features/guess/guess_screen.dart';
import 'package:agon/features/guess/reporter_service.dart';
import 'package:agon/main.dart';
import 'package:material_ui/material_ui.dart';
import 'package:agon/state/settings_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Scriptable server stand-in.
class _FakeServer implements ReporterService {
  GuessCase gameCase = GuessCase(caseNumber: 4, sport: SportType.tennis, expiresAt: DateTime(2030), maxQuestions: 5);
  Object? failNext;
  int asked = 0;

  @override
  Future<GuessCase> currentCase(Set<SportType> sports, {bool forceNew = false}) async {
    if (failNext case final e?) {
      failNext = null;
      throw e;
    }
    return gameCase;
  }

  @override
  Future<ReporterReply> ask(String question) async {
    if (failNext case final e?) {
      failNext = null;
      throw e;
    }
    asked++;
    return ReporterReply(verdict: ReporterVerdict.yes, text: 'Evet. Çimde.', consumesQuestion: true, questionsUsed: 3);
  }

  final results = <GuessOutcome>[];

  @override
  Future<GuessOutcome> submitGuess(String athleteName) async =>
      results.isEmpty ? const GuessOutcome(result: GuessResult.correct, athleteName: 'X Y', summary: 's') : results.removeAt(0);
}

Future<(ProviderContainer, _FakeServer)> _setup() async {
  SharedPreferences.setMockInitialValues({});
  final p = await SharedPreferences.getInstance();
  final server = _FakeServer();
  final c = ProviderContainer(overrides: [
    sharedPrefsProvider.overrideWithValue(p),
    reporterServiceProvider.overrideWithValue(server),
  ]);
  addTearDown(c.dispose);
  return (c, server);
}

Future<void> _settle() => Future<void>.delayed(Duration.zero);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GuessController.minTyping = Duration.zero;

  test('server JSON → case, reply and errors', () {
    final c = FirebaseReporterService.caseFromJson({
      'caseNumber': 7, 'sport': 'volleyball', 'expiresAt': '2026-11-26T20:00:00+00:00',
      'questionsUsed': 2, 'maxQuestions': 10, 'solved': true,
      'athlete': {'name': 'Giba', 'summary': 'özet', 'imageId': null},
    });
    expect((c.caseNumber, c.sport, c.questionsUsed, c.maxQuestions, c.solved, c.revealedName),
        (7, SportType.volleyball, 2, 10, true, 'Giba'));
    final r = FirebaseReporterService.replyFromJson(
        {'verdict': 'rejected', 'text': 'Kariyer sor.', 'consumesQuestion': false, 'questionsUsed': 2});
    expect((r.verdict, r.consumesQuestion, r.questionsUsed), (ReporterVerdict.rejected, false, 2));
    expect(FirebaseReporterService.errorFor('resource-exhausted', {'reason': 'limit'}), ReporterError.outOfQuestions);
    expect(FirebaseReporterService.errorFor('resource-exhausted', {'reason': 'rate'}), ReporterError.rateLimited);
    expect(FirebaseReporterService.errorFor('not-found', {'reason': 'no_case'}), ReporterError.caseExpired);
    expect(FirebaseReporterService.errorFor('internal', null), ReporterError.unavailable);
  });

  test('the server counter and limit drive the game', () async {
    final (c, server) = await _setup();
    server.gameCase = GuessCase(caseNumber: 4, sport: SportType.tennis, expiresAt: DateTime(2030), questionsUsed: 2, maxQuestions: 5);
    c.read(guessProvider);
    await _settle();
    expect(c.read(guessProvider).questionsUsed, 2);
    expect(c.read(guessProvider.notifier).maxQuestions, 5);
    await c.read(guessProvider.notifier).ask('Wimbledon kazandı mı?');
    expect(c.read(guessProvider).questionsUsed, 3, reason: 'taken from the server reply');
  });

  test('offline → unavailable → retry', () async {
    final (c, server) = await _setup();
    server.failNext = const ReporterException(ReporterError.unavailable);
    c.read(guessProvider);
    await _settle();
    expect(c.read(guessProvider).status, GuessStatus.unavailable);
    await c.read(guessProvider.notifier).retry();
    expect(c.read(guessProvider).status, GuessStatus.playing);
  });

  test('rate limit and out-of-questions from the server cost nothing', () async {
    final (c, server) = await _setup();
    c.read(guessProvider);
    await _settle();
    server.failNext = const ReporterException(ReporterError.rateLimited);
    await c.read(guessProvider.notifier).ask('Kadın sporcu mu?');
    expect(c.read(guessProvider).messages.last.note, SystemNote.slowDown);
    expect(c.read(guessProvider).questionsUsed, 0);
    await Future<void>.delayed(const Duration(seconds: 3, milliseconds: 100)); // client cooldown
    server.failNext = const ReporterException(ReporterError.outOfQuestions);
    final block = await c.read(guessProvider.notifier).ask('Avrupalı mı?');
    expect(block, AskBlock.outOfQuestions);
    expect(c.read(guessProvider).questionsUsed, 5);
  });

  test('a solved case reopens as won with its reveal', () async {
    final (c, server) = await _setup();
    server.gameCase = GuessCase(caseNumber: 4, sport: SportType.tennis, expiresAt: DateTime(2030), solved: true,
        revealedName: 'X Y', revealedSummary: 's');
    c.read(guessProvider);
    await _settle();
    expect(c.read(guessProvider).status, GuessStatus.won);
    expect(c.read(guessProvider).revealedName, 'X Y');
  });

  test('a reopened case restores the chat and the typed names (not typed out again)', () async {
    final (c, server) = await _setup();
    server.gameCase = FirebaseReporterService.caseFromJson({
      'caseNumber': 4, 'sport': 'tennis', 'expiresAt': '2030-01-01T00:00:00Z', 'questionsUsed': 1,
      'history': [{'q': 'Avrupalı mı?', 'a': 'Evet. Kuzeyden.'}],
      'named': [{'name': 'Andy M', 'result': 'close'}],
    });
    c.read(guessProvider);
    await _settle();
    final st = c.read(guessProvider);
    expect([for (final m in st.messages) (m.role, m.text, m.restored)], [
      (ChatRole.user, 'Avrupalı mı?', true),
      (ChatRole.reporter, 'Evet. Kuzeyden.', true),
    ]);
    expect(st.guesses, [('Andy M', GuessResult.close)]);
  });

  test('the app ships no hidden-athlete dossier', () {
    final names = [
      for (final a in (jsonDecode(File('server/guess_athletes.json').readAsStringSync())['athletes'] as List))
        a['name'] as String,
    ];
    final offenders = <String>[];
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart') || f.path.contains('/l10n/')) continue;
      final src = f.readAsStringSync();
      for (final n in names) {
        if (src.contains(n)) offenders.add('${f.path}: $n');
      }
    }
    expect(offenders, isEmpty, reason: 'dossiers live only in server/guess_athletes.json');
  });

  test('three wrong names: close (yellow, free) → wrong → lost with the reveal', () async {
    final (c, server) = await _setup();
    c.read(guessProvider);
    await _settle();
    server.results.addAll(const [
      GuessOutcome(result: GuessResult.close, attemptsLeft: 3),
      GuessOutcome(result: GuessResult.wrong, attemptsLeft: 2, attemptUsed: true),
      GuessOutcome(result: GuessResult.wrong, attemptsLeft: 1, attemptUsed: true),
      GuessOutcome(result: GuessResult.lost, attemptsLeft: 0, athleteName: 'Paolo M', summary: 's'),
    ]);
    final ctrl = c.read(guessProvider.notifier);
    expect((await ctrl.submitGuess('Paolo Maldni'))!.result, GuessResult.close);
    expect(c.read(guessProvider).attemptsLeft, 3);
    await ctrl.submitGuess('Franco Baresi');
    await ctrl.submitGuess('Andrea Pirlo');
    expect(c.read(guessProvider).attemptsLeft, 1);
    expect([for (final g in c.read(guessProvider).guesses) g.$2],
        [GuessResult.close, GuessResult.wrong, GuessResult.wrong]);
    await ctrl.submitGuess('Alessandro Nesta');
    final st = c.read(guessProvider);
    expect((st.status, st.revealedName, st.attemptsLeft), (GuessStatus.lost, 'Paolo M', 0));
    expect(await ctrl.submitGuess('Too late'), isNull, reason: 'the case is closed');
  });

  test('server JSON → guess outcome', () {
    final o = FirebaseReporterService.outcomeFromJson(
        {'result': 'close', 'correct': false, 'attemptsLeft': 2, 'used': true});
    expect((o.result, o.attemptsLeft, o.attemptUsed, o.athleteName), (GuessResult.close, 2, true, null));
    final lost = FirebaseReporterService.outcomeFromJson({'result': 'lost', 'attemptsLeft': 0,
        'athlete': {'name': 'Giba', 'summary': 'x', 'imageId': null}});
    expect((lost.result, lost.athleteName, lost.imageId), (GuessResult.lost, 'Giba', null));
  });

  // Each visit pushes a fresh GuessScreen (new State), so the opening line is typed every time.
  testWidgets('"typing…", then the reporter types the opening line; answers type too',
      (tester) async {
    SharedPreferences.setMockInitialValues({'settings.locale': 'tr'});
    final p = await SharedPreferences.getInstance();
    final server = _FakeServer();
    GuessController.minTyping = const Duration(milliseconds: 900);
    addTearDown(() => GuessController.minTyping = Duration.zero);
    await tester.pumpWidget(ProviderScope(
      overrides: [sharedPrefsProvider.overrideWithValue(p), reporterServiceProvider.overrideWithValue(server)],
      child: const AgonApp(),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Trivia'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sorgula'));
    for (var i = 0; i < 30 && find.byType(GuessScreen).evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(GuessScreen), findsOneWidget);
    expect(find.text('Muhabir yazıyor…'), findsOneWidget);
    expect(find.textContaining('Dosya masamda'), findsNothing);

    await tester.pump(const Duration(seconds: 2)); // typing ends
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 600)); // typewriter finishes
    }
    expect(find.text('Muhabir yazıyor…'), findsNothing);
    expect(find.textContaining('Dosya masamda'), findsWidgets);

    await tester.enterText(find.byType(TextField), 'Wimbledon kazandı mı?');
    await tester.tap(find.byIcon(Icons.send_rounded));
    await tester.pump(const Duration(milliseconds: 10));
    expect(server.asked, 1);
    expect(find.text('Muhabir yazıyor…'), findsOneWidget, reason: 'typing while the answer is on its way');
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 600));
    }
    expect(find.textContaining('Çimde'), findsWidgets);

  });
}
