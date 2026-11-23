import 'package:material_ui/material_ui.dart';

/// Every sport in the app. Arena and Guess filters are built on this.
enum SportType {
  football('⚽', Icons.sports_soccer, Color(0xFF2E9E4F)),
  basketball('🏀', Icons.sports_basketball, Color(0xFFE0732C)),
  formula1('🏎️', Icons.sports_motorsports, Color(0xFFD7263D)),
  tennis('🎾', Icons.sports_tennis, Color(0xFFB8D432)),
  volleyball('🏐', Icons.sports_volleyball, Color(0xFF3A8DDE));

  const SportType(this.emoji, this.icon, this.color);
  final String emoji;
  final IconData icon;
  final Color color;

  static SportType? byName(String name) {
    for (final s in values) {
      if (s.name == name) return s;
    }
    return null;
  }
}

/// Labels are product terms and stay the same in every language.
enum Difficulty {
  rookie('Rookie', Color(0xFF34C759)),
  pro('Pro', Color(0xFFFF9F0A)),
  legend('Legend', Color(0xFFFF453A));

  const Difficulty(this.label, this.color);
  final String label;
  final Color color;
}

class TriviaQuestion {
  const TriviaQuestion({
    required this.id,
    required this.question,
    required this.options,
    required this.answerIndex,
    required this.sport,
    this.explanation,
  });

  final String id;
  final String question;
  final List<String> options;
  final int answerIndex;
  final SportType sport;
  final String? explanation;
}

class Quiz {
  const Quiz({
    required this.id,
    required this.title,
    required this.sport,
    required this.difficulty,
    required this.starReward,
    required this.colors,
    required this.icon,
    required this.questions,
    this.imageId,
    this.imageFocus = Alignment.center,
  });

  final String id;
  final String title;
  final SportType sport;

  /// Background photo (ImageCredits id) that stands for the pack's theme.
  final String? imageId;

  /// Where the subject sits in that photo, so the card crop keeps it.
  final Alignment imageFocus;
  final Difficulty difficulty;
  final int starReward;
  final List<Color> colors;
  final IconData icon;
  final List<TriviaQuestion> questions;
}

class StoryStage {
  const StoryStage({
    required this.id,
    required this.number,
    required this.title,
    required this.year,
    required this.summary,
    required this.paragraphs,
    this.imageIds = const [],
    this.branchQuestions = const [],
    this.isPlaceholder = false,
  });

  final String id;
  final int number;
  final String title;
  final String year;

  /// 2–3 sentence teaser shown on the story card (free).
  final String summary;

  /// Full story. May contain highlight markup: `[[kind:text]]` or
  /// `[[kind:text|note]]` — kinds: score, time, name, record
  /// (see `story_markup.dart`). Reading it costs 1 🔑 on the free tier.
  final List<String> paragraphs;

  /// Licensed photos: first = cover, the rest = gallery inside the story.
  final List<String> imageIds;

  /// 3–4 questions that branch off this stage on the map, each about a
  /// critical (highlighted) moment of the story. Answering all completes
  /// the stage and earns a key.
  final List<TriviaQuestion> branchQuestions;

  /// True until real content is produced (Faz 1).
  final bool isPlaceholder;

  String? get coverId => imageIds.isEmpty ? null : imageIds.first;
  List<String> get galleryIds => imageIds.length > 1 ? imageIds.sublist(1) : const [];

  String branchId(int i) => '$id#$i';
}

class Chapter {
  const Chapter({
    required this.id,
    required this.number,
    required this.season,
    required this.title,
    required this.sports,
    required this.stages,
    required this.bonus,
    required this.finalQuestions,
  });

  final String id;
  final int number;
  final int season;
  final String title;

  /// One sport, or several for mixed chapters.
  final List<SportType> sports;
  final List<StoryStage> stages;

  /// One quick single-question challenge per bonus bubble.
  final List<TriviaQuestion> bonus;
  final List<TriviaQuestion> finalQuestions;

  Color get color => sports.length == 1 ? sports.first.color : const Color(0xFFD9A93B);
  bool get isSeasonFinale => number % 5 == 0;
}

/// Public metadata of a mystery-athlete case. The secret identity never
/// lives on the client in production — only on the server.
class GuessCase {
  const GuessCase({
    required this.caseNumber,
    required this.sport,
    required this.expiresAt,
    this.questionsUsed = 0,
    this.maxQuestions,
    this.solved = false,
    this.lost = false,
    this.attemptsLeft,
    this.revealedName,
    this.revealedSummary,
    this.revealedImageId,
    this.history = const [],
    this.named = const [],
  });

  final int caseNumber;

  /// Known to the app but never shown before a correct guess (it is a clue to ask for).
  final SportType sport;
  final DateTime expiresAt;

  /// Server-side counters (the server is authoritative; the app only displays them).
  final int questionsUsed;
  final int? maxQuestions;

  /// Reopened after a correct guess (or after three wrong ones: [lost]) — the identity comes with it.
  final bool solved;
  final bool lost;

  /// Name guesses left (server count), if known.
  final int? attemptsLeft;
  final String? revealedName;
  final String? revealedSummary;
  final String? revealedImageId;

  /// The chat so far (question, answer), so a reopened page shows it again.
  final List<(String, String)> history;

  /// Names typed so far with their server verdict ('close' / 'wrong').
  final List<(String, String)> named;
}

/// A finished quiz, for "Quiz Geçmişi".
class QuizRecord {
  const QuizRecord({
    required this.title,
    required this.sport,
    required this.correct,
    required this.total,
    required this.stars,
    required this.playedAt,
  });

  final String title;
  final SportType? sport;
  final int correct;
  final int total;
  final int stars;
  final DateTime playedAt;
}
