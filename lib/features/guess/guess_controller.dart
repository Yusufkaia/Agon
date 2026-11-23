import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models.dart';
import '../../state/entitlements.dart';
import '../../state/player_state.dart';
import '../../state/settings_state.dart';
import 'moderation/message_guard.dart';
import 'reporter_service.dart';

enum ChatRole { user, reporter, system }

/// System notes are localized by the UI.
enum SystemNote { onlyFirstQuestion, wrongGuess, reporterUnavailable, slowDown, alreadyAsked, dailyLimit }

class ChatMessage {
  const ChatMessage(this.role, this.text, {this.note, this.restored = false});
  final ChatRole role;

  /// Loaded from the server when the page reopens: shown as-is, never typed out again.
  final bool restored;

  /// User/reporter text, or the argument of a [note] (question, name).
  final String text;
  final SystemNote? note;
}

/// Why a question was not sent (no quota burned).
enum AskBlock { outOfQuestions, empty, tooLong, tooManyWords, cooldown, profanity, manipulation, gibberish }

/// unavailable: the server could not be reached (offline / Firebase off); retry from the screen.
/// lost: three wrong names — the case closed and the athlete is revealed (no photo).
enum GuessStatus { loading, playing, won, lost, unavailable }

class GuessState {
  const GuessState({
    this.status = GuessStatus.loading,
    this.gameCase,
    this.messages = const [],
    this.questionsUsed = 0,
    this.sending = false,
    this.revealedName,
    this.revealedSummary,
    this.revealedImageId,
    this.attemptsLeft = GuessController.attempts,
    this.guesses = const [],
  });

  final GuessStatus status;
  final GuessCase? gameCase;
  final List<ChatMessage> messages;
  final int questionsUsed;
  final bool sending;
  final String? revealedName;
  final String? revealedSummary;
  final String? revealedImageId;

  /// Name guesses left in this case (server count).
  final int attemptsLeft;

  /// This session's name guesses with their result (close = yellow, wrong = red).
  final List<(String, GuessResult)> guesses;

  GuessState copyWith({
    GuessStatus? status,
    GuessCase? gameCase,
    List<ChatMessage>? messages,
    int? questionsUsed,
    bool? sending,
    String? revealedName,
    String? revealedSummary,
    String? revealedImageId,
    int? attemptsLeft,
    List<(String, GuessResult)>? guesses,
  }) =>
      GuessState(
        status: status ?? this.status,
        gameCase: gameCase ?? this.gameCase,
        messages: messages ?? this.messages,
        questionsUsed: questionsUsed ?? this.questionsUsed,
        sending: sending ?? this.sending,
        revealedName: revealedName ?? this.revealedName,
        revealedSummary: revealedSummary ?? this.revealedSummary,
        revealedImageId: revealedImageId ?? this.revealedImageId,
        attemptsLeft: attemptsLeft ?? this.attemptsLeft,
        guesses: guesses ?? this.guesses,
      );
}

class GuessController extends Notifier<GuessState> {
  /// Name guesses per case (server: GUESS_ATTEMPTS).
  static const attempts = 3;

  /// The reporter is seen "typing" at least this long, even for instant answers
  /// (cached repeats, canned refusals) — a real chat never answers in 50 ms.
  static Duration minTyping = const Duration(milliseconds: 900);

  final _guard = MessageGuard();

  ReporterService get _service => ref.read(reporterServiceProvider);
  Set<SportType> get _sports => ref.read(settingsProvider).guessSports;
  /// The server's limit for this case; Entitlements until the case is loaded.
  int get maxQuestions =>
      state.gameCase?.maxQuestions ?? ref.read(entitlementsProvider).guessQuestionsPerCase;

  @override
  GuessState build() {
    Future.microtask(() => _open(forceNew: false));
    return const GuessState();
  }

  Future<void> _open({required bool forceNew}) async {
    try {
      final c = await _service.currentCase(_sports, forceNew: forceNew);
      state = GuessState(
        status: c.solved
            ? GuessStatus.won
            : c.lost
                ? GuessStatus.lost
                : GuessStatus.playing,
        gameCase: c,
        questionsUsed: c.questionsUsed,
        attemptsLeft: c.attemptsLeft ?? attempts,
        revealedName: c.revealedName,
        revealedSummary: c.revealedSummary,
        revealedImageId: c.revealedImageId,
        messages: [
          for (final (q, a) in c.history) ...[
            ChatMessage(ChatRole.user, q, restored: true),
            ChatMessage(ChatRole.reporter, a, restored: true),
          ],
        ],
        guesses: [
          for (final (name, r) in c.named)
            (name, r == 'close' ? GuessResult.close : GuessResult.wrong),
        ],
      );
    } on Object {
      state = const GuessState(status: GuessStatus.unavailable);
    }
  }

  /// Try again after [GuessStatus.unavailable].
  Future<void> retry() async {
    state = const GuessState();
    await _open(forceNew: false);
  }

  void _note(SystemNote note, [String text = '']) =>
      state = state.copyWith(sending: false, messages: [...state.messages, ChatMessage(ChatRole.system, text, note: note)]);

  /// Returns why the question was blocked, or null when it was sent.
  Future<AskBlock?> ask(String raw) async {
    if (state.status != GuessStatus.playing || state.sending) return null;
    if (state.questionsUsed >= maxQuestions) return AskBlock.outOfQuestions;

    // One question per message: keep only the first.
    final (first, truncated) = MessageGuard.firstQuestion(raw);
    final check = _guard.check(first);
    if (!check.isOk) {
      return switch (check.verdict) {
        GuardVerdict.empty => AskBlock.empty,
        GuardVerdict.tooLong => AskBlock.tooLong,
        GuardVerdict.tooManyWords => AskBlock.tooManyWords,
        GuardVerdict.cooldown => AskBlock.cooldown,
        GuardVerdict.profanity => AskBlock.profanity,
        GuardVerdict.gibberish => AskBlock.gibberish,
        _ => AskBlock.manipulation,
      };
    }
    _guard.markSent();

    state = state.copyWith(
      sending: true,
      messages: [
        ...state.messages,
        ChatMessage(ChatRole.user, check.cleaned),
        if (truncated)
          ChatMessage(ChatRole.system, check.cleaned, note: SystemNote.onlyFirstQuestion),
      ],
    );

    try {
      final started = DateTime.now();
      final reply = await _service.ask(check.cleaned);
      final rest = minTyping - DateTime.now().difference(started);
      if (rest > Duration.zero) await Future<void>.delayed(rest);
      final before = state.questionsUsed;
      state = state.copyWith(
        sending: false,
        // The server count wins (it survives reinstalls and other devices).
        questionsUsed: reply.questionsUsed ?? before + (reply.consumesQuestion ? 1 : 0),
        messages: [
          ...state.messages,
          if (reply.repeat) const ChatMessage(ChatRole.system, '', note: SystemNote.alreadyAsked),
          ChatMessage(ChatRole.reporter, reply.text),
        ],
      );
      if (reply.consumesQuestion && before == 0) {
        ref.read(playerProvider.notifier).completeDailyTask();
      }
    } on ReporterException catch (e) {
      switch (e.error) {
        case ReporterError.outOfQuestions:
          state = state.copyWith(sending: false, questionsUsed: maxQuestions);
          return AskBlock.outOfQuestions;
        case ReporterError.rateLimited:
          _note(SystemNote.slowDown);
        case ReporterError.dailyLimit:
          _note(SystemNote.dailyLimit);
        case ReporterError.caseExpired || ReporterError.solved:
          await _open(forceNew: false);
        case ReporterError.unavailable:
          _note(SystemNote.reporterUnavailable);
      }
    } on Object {
      _note(SystemNote.reporterUnavailable);
    }
    return null;
  }

  /// A typed name, checked by the server (no AI). Three wrong names close the case;
  /// a near miss (typo, swapped letters) is "close" and free twice. Returns null when
  /// the server could not be reached (a chat note explains it).
  Future<GuessOutcome?> submitGuess(String name) async {
    if (state.status != GuessStatus.playing) return null;
    final GuessOutcome outcome;
    try {
      outcome = await _service.submitGuess(name.trim());
    } on ReporterException catch (e) {
      if (e.error == ReporterError.caseExpired || e.error == ReporterError.solved) {
        await _open(forceNew: false);
      } else {
        _note(e.error == ReporterError.rateLimited ? SystemNote.slowDown : SystemNote.reporterUnavailable);
      }
      return null;
    } on Object {
      _note(SystemNote.reporterUnavailable);
      return null;
    }
    final left = outcome.attemptsLeft ?? state.attemptsLeft;
    switch (outcome.result) {
      case GuessResult.invalid:
        break;
      case GuessResult.correct:
        final unusedQuestions = maxQuestions - state.questionsUsed;
        ref.read(playerProvider.notifier)
          ..addReward(stars: 20 + unusedQuestions * 5 + left * 5, xp: 30)
          ..recordCorrect()
          ..solvedEvent();
        state = state.copyWith(
          status: GuessStatus.won,
          attemptsLeft: left,
          guesses: [...state.guesses, (name.trim(), outcome.result)],
          revealedName: outcome.athleteName,
          revealedSummary: outcome.summary,
          revealedImageId: outcome.imageId,
        );
      case GuessResult.lost:
        state = state.copyWith(
          status: GuessStatus.lost,
          attemptsLeft: 0,
          guesses: [...state.guesses, (name.trim(), outcome.result)],
          revealedName: outcome.athleteName,
          revealedSummary: outcome.summary,
        );
      case GuessResult.close || GuessResult.wrong:
        state = state.copyWith(
          attemptsLeft: left,
          guesses: [...state.guesses, (name.trim(), outcome.result)],
          messages: [
            ...state.messages,
            if (outcome.result == GuessResult.wrong) ChatMessage(ChatRole.system, name.trim(), note: SystemNote.wrongGuess),
          ],
        );
    }
    return outcome;
  }

  /// Saves Guess sports. Returns true if a new case was opened right away
  /// (nothing asked yet / case solved); otherwise it applies to the next case.
  Future<bool> updateSports(Set<SportType> sports) async {
    if (!ref.read(settingsProvider.notifier).setGuessSports(sports)) return false;
    final canSwitch = state.status == GuessStatus.won || state.status == GuessStatus.lost || state.questionsUsed == 0;
    if (canSwitch) {
      state = const GuessState();
      await _open(forceNew: true);
      return true;
    }
    return false;
  }

  /// Pro training mode: open a fresh random case immediately.
  Future<void> newTrainingCase() async {
    if (!ref.read(entitlementsProvider).guessTraining) return;
    state = const GuessState();
    await _open(forceNew: true);
  }

}

final guessProvider = NotifierProvider<GuessController, GuessState>(GuessController.new);
