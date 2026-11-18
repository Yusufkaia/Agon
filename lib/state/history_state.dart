import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models.dart';

/// Finished quizzes, newest first — feeds "Quiz Geçmişi".
class QuizHistoryController extends Notifier<List<QuizRecord>> {
  @override
  List<QuizRecord> build() => const [];

  void add(QuizRecord r) => state = [r, ...state];
}

final quizHistoryProvider =
    NotifierProvider<QuizHistoryController, List<QuizRecord>>(QuizHistoryController.new);
