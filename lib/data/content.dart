import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'models.dart';

/// Bundled game content from `assets/content/*.json` (docs/content-plan.md § 9).
///
/// Text fields are per language (`{"tr": …, "en": …, "de": …}`); the active
/// language comes from settings and falls back to Turkish (source language)
/// when a translation is missing. Validate with
/// `dart run tool/validate_content.dart`.
abstract final class Content {
  static const chaptersPath = 'assets/content/chapters.json';
  static const questionsPath = 'assets/content/questions.json';
  static const quizzesPath = 'assets/content/quizzes.json';
  static const sourceLanguage = 'tr';

  static List<dynamic> _rawChapters = const [];
  static List<dynamic> _rawQuestions = const [];
  static Map<String, dynamic> _rawQuizzes = const {};
  static String _lang = sourceLanguage;
  static final _cache = <String, _ContentData>{};

  /// Call once before `runApp`.
  static Future<void> load([AssetBundle? bundle]) async {
    final b = bundle ?? rootBundle;
    loadJson(
      chapters: await b.loadString(chaptersPath),
      questions: await b.loadString(questionsPath),
      quizzes: await b.loadString(quizzesPath),
    );
  }

  static void loadJson({required String chapters, required String questions, required String quizzes}) {
    _rawChapters = jsonDecode(chapters) as List<dynamic>;
    _rawQuestions = jsonDecode(questions) as List<dynamic>;
    _rawQuizzes = jsonDecode(quizzes) as Map<String, dynamic>;
    _cache.clear();
  }

  /// Switch the language content is read in (called when the app locale changes).
  static void setLanguage(String code) => _lang = code;
  static String get language => _lang;

  static _ContentData get _data => _cache.putIfAbsent(_lang, () => _ContentData.parse(_lang));

  static List<Chapter> get chapters => _data.chapters;
  static List<Quiz> get heroes => _data.heroes;
  static Quiz get trending => _data.heroes.firstWhere((q) => _data.trendingIds.contains(q.id),
      orElse: () => _data.heroes.first);
  static List<Quiz> get forYou => _data.forYou;
  static List<TriviaQuestion> get allQuestions => _data.questions.values.toList();
  static TriviaQuestion? question(String id) => _data.questions[id];

  static List<TriviaQuestion> questionsFor(List<SportType> sports) =>
      [for (final q in allQuestions) if (sports.contains(q.sport)) q];

  static int get seasonCount => chapters.isEmpty ? 1 : chapters.map((c) => c.season).reduce((a, b) => a > b ? a : b);
}

class _ContentData {
  _ContentData(this.questions, this.chapters, this.heroes, this.forYou, this.trendingIds);

  final Map<String, TriviaQuestion> questions;
  final List<Chapter> chapters;
  final List<Quiz> heroes;
  final List<Quiz> forYou;
  final Set<String> trendingIds;

  static _ContentData parse(String lang) {
    String t(Object? field) {
      if (field is! Map) return '';
      return (field[lang] ?? field[Content.sourceLanguage] ?? '') as String;
    }

    List<String> tl(Object? field) {
      if (field is! Map) return const [];
      final v = field[lang] ?? field[Content.sourceLanguage];
      return v is List ? v.cast<String>() : const [];
    }

    SportType sport(Object? name) => SportType.byName(name as String) ?? SportType.football;

    final questions = <String, TriviaQuestion>{};
    for (final raw in Content._rawQuestions) {
      final j = raw as Map<String, dynamic>;
      final explanation = t(j['explanation']);
      questions[j['id'] as String] = TriviaQuestion(
        id: j['id'] as String,
        question: t(j['question']),
        options: tl(j['options']),
        answerIndex: j['answer'] as int,
        sport: sport(j['sport']),
        explanation: explanation.isEmpty ? null : explanation,
      );
    }
    List<TriviaQuestion> qs(Object? ids) =>
        [for (final id in (ids as List? ?? const [])) ?questions[id as String]];

    final chapters = [
      for (final raw in Content._rawChapters)
        () {
          final c = raw as Map<String, dynamic>;
          return Chapter(
            id: c['id'] as String,
            number: c['number'] as int,
            season: c['season'] as int,
            title: t(c['title']),
            sports: [for (final s in c['sports'] as List) sport(s)],
            stages: [
              for (final st in (c['stages'] as List).cast<Map<String, dynamic>>())
                StoryStage(
                  id: st['id'] as String,
                  number: st['number'] as int,
                  title: t(st['title']),
                  year: st['year'] as String? ?? '—',
                  summary: t(st['summary']),
                  paragraphs: tl(st['paragraphs']),
                  imageIds: (st['image_ids'] as List? ?? const []).cast<String>(),
                  branchQuestions: qs(st['branch_question_ids']),
                  isPlaceholder: st['draft'] as bool? ?? false,
                ),
            ],
            bonus: qs(c['bonus_question_ids']),
            finalQuestions: qs(c['final_question_ids']),
          );
        }(),
    ]..sort((a, b) => a.number.compareTo(b.number));

    Quiz quiz(Map<String, dynamic> j) {
      final s = sport(j['sport']);
      return Quiz(
        id: j['id'] as String,
        title: t(j['title']),
        sport: s,
        difficulty: Difficulty.values.firstWhere((d) => d.name == j['difficulty'], orElse: () => Difficulty.rookie),
        starReward: j['stars'] as int,
        colors: [for (final h in j['colors'] as List) _color(h as String)],
        icon: _icon(j['icon'] as String?, s),
        imageId: j['image'] as String?,
        imageFocus: switch (j['image_focus']) {
          [final num x, final num y] => Alignment(x.toDouble(), y.toDouble()),
          _ => Alignment.center,
        },
        questions: qs(j['question_ids']),
      );
    }

    final heroesRaw = (Content._rawQuizzes['heroes'] as List? ?? const []).cast<Map<String, dynamic>>();
    return _ContentData(
      questions,
      chapters,
      [for (final j in heroesRaw) quiz(j)],
      [for (final j in (Content._rawQuizzes['for_you'] as List? ?? const []).cast<Map<String, dynamic>>()) quiz(j)],
      {for (final j in heroesRaw) if (j['trending'] == true) j['id'] as String},
    );
  }

  static Color _color(String hex) => Color(int.parse(hex.replaceFirst('#', ''), radix: 16));

  // Const icon set (keeps icon tree-shaking working).
  static IconData _icon(String? name, SportType sport) => switch (name) {
        'trophy' => Icons.emoji_events,
        'history' => Icons.history_edu,
        'stadium' => Icons.stadium,
        _ => sport.icon,
      };
}
