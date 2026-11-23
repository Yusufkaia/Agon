import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show Alignment;

import 'content.dart';
import 'models.dart';

/// Picks the current content language from a {tr, en, de} map (TR fallback).
String _tx(Object? field) {
  if (field is String) return field;
  if (field is Map) {
    return (field[Content.language] ?? field[Content.sourceLanguage] ?? '') as String;
  }
  return '';
}

class AnalysisPhase {
  const AnalysisPhase({required this.id, required this.title, required this.weight});
  final String id;
  final String title;
  final double weight;
}

class AnalysisMetricSpec {
  const AnalysisMetricSpec({
    required this.id,
    required this.title,
    required this.unit,
    required this.lo,
    required this.hi,
  });
  final String id;
  final String title;
  final String unit;
  final double lo;
  final double hi;
}

class AnalysisProfileSpec {
  const AnalysisProfileSpec({required this.id, required this.title, required this.text});
  final String id;
  final String title;
  final String text;
}

/// One analysable movement (football.free_kick, tennis.serve…).
/// Catalogue: assets/content/analysis_skills.json (tool/build_analysis_skills.py).
class AnalysisSkill {
  const AnalysisSkill({
    required this.id,
    required this.sport,
    required this.title,
    required this.minSeconds,
    required this.maxSeconds,
    required this.guide,
    required this.phases,
    required this.metrics,
    required this.profiles,
    this.imageId,
    this.imageFocus,
  });

  final String id;
  final SportType sport;

  /// Card photo (ImageCredits id).
  final String? imageId;

  /// Where the subject sits in the photo, so the card crop keeps it.
  /// Crop focus for this card; null = the photo's own focus.
  final Alignment? imageFocus;
  final String title;
  final int minSeconds;
  final int maxSeconds;
  final List<String> guide;
  final List<AnalysisPhase> phases;
  final List<AnalysisMetricSpec> metrics;
  final List<AnalysisProfileSpec> profiles;

  AnalysisPhase? phase(String id) => phases.where((p) => p.id == id).firstOrNull;
  AnalysisMetricSpec? metric(String id) => metrics.where((m) => m.id == id).firstOrNull;
  AnalysisProfileSpec? profile(String id) => profiles.where((p) => p.id == id).firstOrNull;

  static AnalysisSkill fromJson(Map<String, dynamic> j) => AnalysisSkill(
        id: j['id'] as String,
        sport: SportType.values.byName(j['sport'] as String),
        imageId: j['image'] as String?,
        imageFocus: switch (j['image_focus']) {
          [final num x, final num y] => Alignment(x.toDouble(), y.toDouble()),
          _ => null,
        },
        title: _tx(j['title']),
        minSeconds: j['min'] as int,
        maxSeconds: j['max'] as int,
        guide: [for (final g in j['guide'] as List) _tx(g)],
        phases: [
          for (final p in j['phases'] as List)
            AnalysisPhase(id: p['id'] as String, title: _tx(p['title']), weight: (p['weight'] as num).toDouble()),
        ],
        metrics: [
          for (final m in j['metrics'] as List)
            AnalysisMetricSpec(
              id: m['id'] as String,
              title: _tx(m['title']),
              unit: m['unit'] as String,
              lo: (m['lo'] as num).toDouble(),
              hi: (m['hi'] as num).toDouble(),
            ),
        ],
        profiles: [
          for (final p in j['profiles'] as List)
            AnalysisProfileSpec(id: p['id'] as String, title: _tx(p['title']), text: _tx(p['text'])),
        ],
      );
}

/// Loaded once in main(); re-parsed when the language changes.
abstract final class AnalysisCatalog {
  static List<Map<String, dynamic>> _raw = const [];
  static String? _lang;
  static List<AnalysisSkill> _skills = const [];

  /// Sports offered in AI Analiz (no Formula 1: users can't film an F1 move).
  static const sports = [SportType.football, SportType.basketball, SportType.tennis, SportType.volleyball];

  static Future<void> load() async =>
      loadJson(await rootBundle.loadString('assets/content/analysis_skills.json'));

  static void loadJson(String json) {
    _raw = (jsonDecode(json) as List).cast<Map<String, dynamic>>();
    _lang = null;
  }

  static List<AnalysisSkill> get skills {
    if (_lang != Content.language) {
      _skills = [for (final j in _raw) AnalysisSkill.fromJson(j)];
      _lang = Content.language;
    }
    return _skills;
  }

  /// Tile photo for a sport (ImageCredits id).
  static String sportPhoto(SportType s) => 'sport-${s.name}';

  static List<AnalysisSkill> forSport(SportType s) => skills.where((k) => k.sport == s).toList();
  static AnalysisSkill? byId(String id) => skills.where((k) => k.id == id).firstOrNull;
}

enum PhaseVerdict { good, improve, miss }

enum AnalysisLevel { beginner, intermediate, advanced }

class PhaseResult {
  const PhaseResult({required this.phaseId, required this.verdict, required this.score, required this.t, required this.note});
  final String phaseId;
  final PhaseVerdict verdict;

  /// 0–100 for this phase; the total is the weighted average (see plan § 3b).
  final int score;

  /// Second in the video where the evidence is.
  final double t;
  final String note;

  Map<String, dynamic> toJson() => {'phase': phaseId, 'verdict': verdict.name, 'score': score, 't': t, 'note': note};
  static PhaseResult fromJson(Map<String, dynamic> j) => PhaseResult(
        phaseId: j['phase'] as String,
        verdict: PhaseVerdict.values.asNameMap()[j['verdict']] ?? PhaseVerdict.improve,
        score: (j['score'] as num?)?.toInt() ?? 0,
        t: (j['t'] as num?)?.toDouble() ?? 0,
        note: j['note'] as String? ?? '',
      );
}

class AnalysisFix {
  const AnalysisFix({required this.title, required this.why, required this.drill, this.t});
  final String title;
  final String why;
  final String drill;
  final double? t;

  Map<String, dynamic> toJson() => {'title': title, 'why': why, 'drill': drill, 't': t};
  static AnalysisFix fromJson(Map<String, dynamic> j) => AnalysisFix(
        title: j['title'] as String? ?? '',
        why: j['why'] as String? ?? '',
        drill: j['drill'] as String? ?? '',
        t: (j['t'] as num?)?.toDouble(),
      );
}

/// A small, specific thing the coach noticed (gaze, free arm, rhythm…), with its moment.
class AnalysisObservation {
  const AnalysisObservation({required this.t, required this.text});
  final double t;
  final String text;

  Map<String, dynamic> toJson() => {'t': t, 'text': text};
  static AnalysisObservation fromJson(Map<String, dynamic> j) =>
      AnalysisObservation(t: (j['t'] as num?)?.toDouble() ?? 0, text: j['text'] as String? ?? '');
}

/// A finished analysis. Text arrives already in the user's language.
class AnalysisReport {
  const AnalysisReport({
    required this.id,
    required this.skillId,
    required this.createdAt,
    required this.score,
    required this.level,
    required this.hook,
    required this.profileId,
    required this.phases,
    required this.fixes,
    required this.metrics,
    required this.confidence,
    required this.sample,
    this.measured = false,
    this.observations = const [],
    this.videoPath,
    this.promptVersion = 'v1',
  });

  final String id;
  final String skillId;
  final DateTime createdAt;
  final int score;
  final AnalysisLevel level;

  /// One-sentence, most surprising finding (plan § 3b-4).
  final String hook;
  final String profileId;
  final List<PhaseResult> phases;
  final List<AnalysisFix> fixes;

  /// Measured values (on-device in A3), id → value.
  final Map<String, double> metrics;
  final double confidence;

  /// true = produced by the offline sample generator, not the real AI.
  final bool sample;

  /// Metrics come from the on-device body pose of this video (A3).
  final bool measured;

  /// "What we noticed" — micro details from the AI coach (plan § 3b-9).
  final List<AnalysisObservation> observations;

  /// Local copy of the video for replay (never uploaded with the report).
  final String? videoPath;
  final String promptVersion;

  Map<String, dynamic> toJson() => {
        'id': id,
        'skill': skillId,
        'at': createdAt.toIso8601String(),
        'score': score,
        'level': level.name,
        'hook': hook,
        'profile': profileId,
        'phases': [for (final p in phases) p.toJson()],
        'fixes': [for (final f in fixes) f.toJson()],
        'metrics': metrics,
        'confidence': confidence,
        'sample': sample,
        'measured': measured,
        'observations': [for (final o in observations) o.toJson()],
        'video': videoPath,
        'prompt': promptVersion,
      };

  static AnalysisReport fromJson(Map<String, dynamic> j) => AnalysisReport(
        id: j['id'] as String,
        skillId: j['skill'] as String,
        createdAt: DateTime.tryParse(j['at'] as String? ?? '') ?? DateTime.fromMillisecondsSinceEpoch(0),
        score: ((j['score'] as num?)?.toInt() ?? 0).clamp(0, 100),
        level: AnalysisLevel.values.asNameMap()[j['level']] ?? AnalysisLevel.beginner,
        hook: j['hook'] as String? ?? '',
        profileId: j['profile'] as String? ?? '',
        phases: [for (final p in (j['phases'] as List? ?? const [])) PhaseResult.fromJson((p as Map).cast())],
        fixes: [for (final f in (j['fixes'] as List? ?? const [])) AnalysisFix.fromJson((f as Map).cast())],
        metrics: {
          for (final e in ((j['metrics'] as Map?) ?? const {}).entries) e.key as String: (e.value as num).toDouble(),
        },
        confidence: (j['confidence'] as num?)?.toDouble() ?? 0,
        sample: j['sample'] as bool? ?? true,
        measured: j['measured'] as bool? ?? false,
        observations: [
          for (final o in (j['observations'] as List? ?? const []))
            if (o is Map) AnalysisObservation.fromJson(o.cast()),
        ],
        videoPath: j['video'] as String?,
        promptVersion: j['prompt'] as String? ?? 'v1',
      );

  static AnalysisLevel levelFor(int score) => score >= 75
      ? AnalysisLevel.advanced
      : score >= 50
          ? AnalysisLevel.intermediate
          : AnalysisLevel.beginner;
}

