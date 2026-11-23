import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models.dart';
import 'firebase_reporter_service.dart';

enum ReporterVerdict { yes, no, partly, rejected }

class ReporterReply {
  const ReporterReply({
    required this.verdict,
    required this.text,
    required this.consumesQuestion,
    this.questionsUsed,
    this.repeat = false,
  });

  final ReporterVerdict verdict;

  /// Full display text: "Evet/Hayır/Kısmen" + a one-sentence comment.
  final String text;

  /// Rejected (off-topic / unsafe) questions do not burn a question.
  final bool consumesQuestion;

  /// Questions used in this case after this answer (server count), if known.
  final int? questionsUsed;

  /// The same question was asked before: this is the earlier answer (free).
  final bool repeat;
}

/// How a typed name compares with the hidden athlete (checked on the server, no AI).
enum GuessResult {
  correct,

  /// A typo or swapped letters — shown yellow ("close"); free twice per case.
  close,
  wrong,

  /// Third wrong name: the case closes and the athlete is revealed (no photo).
  lost,

  /// Not a name at all (digits, a question, noise): no attempt used.
  invalid,
}

class GuessOutcome {
  const GuessOutcome({
    required this.result,
    this.attemptsLeft,
    this.attemptUsed = false,
    this.athleteName,
    this.summary,
    this.imageId,
  });

  final GuessResult result;
  bool get correct => result == GuessResult.correct;

  /// Guesses left in this case (server count), if known.
  final int? attemptsLeft;

  /// A "close" that still cost an attempt (the free near misses are used up).
  final bool attemptUsed;

  /// Only after the case ends (correct or lost) — never before.
  final String? athleteName;
  final String? summary;

  /// Licensed photo (image credits registry) — only for a correct guess.
  final String? imageId;
}

/// Why the reporter could not answer (nothing was charged).
enum ReporterError { unavailable, outOfQuestions, rateLimited, dailyLimit, solved, caseExpired }

class ReporterException implements Exception {
  const ReporterException(this.error);
  final ReporterError error;

  @override
  String toString() => 'ReporterException(${error.name})';
}

/// Contract for the mystery-athlete backend (docs/guess-backend.md).
/// The hidden athlete lives only on the server; the app never ships dossiers.
abstract interface class ReporterService {
  /// Opens (or returns) the active case, picking a random athlete from
  /// [sports]. [forceNew] starts a new case (settings change / training).
  Future<GuessCase> currentCase(Set<SportType> sports, {bool forceNew = false});
  Future<ReporterReply> ask(String question);
  Future<GuessOutcome> submitGuess(String athleteName);
}

/// Live reporter (server/agon_guess via Firebase). Tests override this with a fake.
final reporterServiceProvider = Provider<ReporterService>((ref) => FirebaseReporterService());
