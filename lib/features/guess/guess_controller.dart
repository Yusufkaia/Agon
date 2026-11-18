import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models.dart';
import '../../state/entitlements.dart';
import '../../state/player_state.dart';
import '../../state/settings_state.dart';
import 'moderation/message_guard.dart';
import 'reporter_service.dart';

enum ChatRole { user, reporter, system }

/// System notes are localized by the UI.
enum SystemNote { onlyFirstQuestion, wrongGuess, reporterUnavailable }

class ChatMessage {
  const ChatMessage(this.role, this.text, {this.note});
  final ChatRole role;

  /// User/reporter text, or the argument of a [note] (question, name).
  final String text;
  final SystemNote? note;
}

/// Why a question was not sent (no quota burned).
enum AskBlock { outOfQuestions, empty, tooLong, tooManyWords, cooldown, profanity, manipulation }

enum GuessStatus { loading, playing, won }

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
  });

  final GuessStatus status;
  final GuessCase? gameCase;
  final List<ChatMessage> messages;
  final int questionsUsed;
  final bool sending;
  final String? revealedName;
  final String? revealedSummary;
  final String? revealedImageId;


  GuessState copyWith({
    GuessStatus? status,
    GuessCase? gameCase,
    List<ChatMessage>? messages,
    int? questionsUsed,
    bool? sending,
    String? revealedName,
    String? revealedSummary,
    String? revealedImageId,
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
      );
}

class GuessController extends Notifier<GuessState> {
  final _guard = MessageGuard();

  ReporterService get _service => ref.read(reporterServiceProvider);
  Set<SportType> get _sports => ref.read(settingsProvider).guessSports;
  int get maxQuestions => ref.read(entitlementsProvider).guessQuestionsPerCase;

  @override
  GuessState build() {
    _open(forceNew: false);
    return const GuessState();
  }

  Future<void> _open({required bool forceNew}) async {
    final c = await _service.currentCase(_sports, forceNew: forceNew);
    state = GuessState(status: GuessStatus.playing, gameCase: c);
  }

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
      final reply = await _service.ask(check.cleaned);
      state = state.copyWith(
        sending: false,
        questionsUsed: state.questionsUsed + (reply.consumesQuestion ? 1 : 0),
        messages: [...state.messages, ChatMessage(ChatRole.reporter, reply.text)],
      );
      if (reply.consumesQuestion && state.questionsUsed == 1) {
        ref.read(playerProvider.notifier).completeDailyTask();
      }
    } catch (_) {
      state = state.copyWith(
        sending: false,
        messages: [
          ...state.messages,
          const ChatMessage(ChatRole.system, '', note: SystemNote.reporterUnavailable),
        ],
      );
    }
    return null;
  }

  /// Unlimited guesses; a wrong guess never closes the case.
  Future<bool> submitGuess(String name) async {
    if (state.status != GuessStatus.playing) return false;
    final outcome = await _service.submitGuess(name);
    if (outcome.correct) {
      final unused = maxQuestions - state.questionsUsed;
      ref.read(playerProvider.notifier)
        ..addReward(stars: 20 + unused * 5, xp: 30)
        ..recordCorrect()
        ..solvedEvent();
      state = state.copyWith(
        status: GuessStatus.won,
        revealedName: outcome.athleteName,
        revealedSummary: outcome.summary,
        revealedImageId: outcome.imageId,
      );
      return true;
    }
    // No waiting after a wrong guess (product decision 2026-11-18).
    state = state.copyWith(
      messages: [
        ...state.messages,
        ChatMessage(ChatRole.system, name, note: SystemNote.wrongGuess),
      ],
    );
    return false;
  }

  /// Saves Guess sports. Returns true if a new case was opened right away
  /// (nothing asked yet / case solved); otherwise it applies to the next case.
  Future<bool> updateSports(Set<SportType> sports) async {
    if (!ref.read(settingsProvider.notifier).setGuessSports(sports)) return false;
    final canSwitch = state.status == GuessStatus.won || state.questionsUsed == 0;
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

  Future<List<String>> search(String query) => _service.searchAthletes(query, _sports);
}

final guessProvider = NotifierProvider<GuessController, GuessState>(GuessController.new);
