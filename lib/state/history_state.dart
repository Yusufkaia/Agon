import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models.dart';
import 'settings_state.dart';

/// Finished quizzes, newest first — feeds "Quiz Geçmişi".
/// Persisted on device (key [storageKey]), capped at [maxRecords].
class QuizHistoryController extends Notifier<List<QuizRecord>> {
  static const storageKey = 'history.v1';
  static const maxRecords = 300;

  @override
  List<QuizRecord> build() {
    final prefs = ref.watch(sharedPrefsProvider);
    listenSelf((_, next) => prefs.setString(
          storageKey,
          jsonEncode([for (final r in next) _toJson(r)]),
        ));
    final raw = prefs.getString(storageKey);
    if (raw == null) return const [];
    try {
      return [
        for (final e in jsonDecode(raw) as List)
          ?_fromJson(e as Map<String, dynamic>),
      ];
    } on FormatException {
      return const [];
    } on TypeError {
      return const [];
    }
  }

  void add(QuizRecord r) => state = [r, ...state].take(maxRecords).toList();

  static Map<String, Object?> _toJson(QuizRecord r) => {
        'title': r.title,
        'sport': r.sport?.name,
        'correct': r.correct,
        'total': r.total,
        'stars': r.stars,
        'at': r.playedAt.toIso8601String(),
      };

  static QuizRecord? _fromJson(Map<String, dynamic> j) {
    final at = DateTime.tryParse(j['at'] as String? ?? '');
    if (at == null) return null;
    return QuizRecord(
      title: j['title'] as String? ?? '',
      sport: SportType.byName(j['sport'] as String? ?? ''),
      correct: j['correct'] as int? ?? 0,
      total: j['total'] as int? ?? 0,
      stars: j['stars'] as int? ?? 0,
      playedAt: at,
    );
  }
}

final quizHistoryProvider =
    NotifierProvider<QuizHistoryController, List<QuizRecord>>(QuizHistoryController.new);
