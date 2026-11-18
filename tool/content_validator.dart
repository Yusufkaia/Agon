// Pure-Dart content checks (no Flutter imports) shared by
// `dart run tool/validate_content.dart` and test/content_validation_test.dart.
//
// Rules come from docs/content-plan.md (§ 3 question rules, § 2 story format,
// § 9 schemas) and docs/image-plan.md (licenses).
import 'dart:convert';
import 'dart:io';

import 'package:agon/data/story_markup.dart';

const languages = ['tr', 'en', 'de'];
const sourceLanguage = 'tr';
const sports = {'football', 'basketball', 'formula1', 'tennis', 'volleyball'};
const difficulties = {'rookie', 'pro', 'legend'};
const quizIcons = {'trophy', 'history', 'stadium', ...sports};
const allowedLicenses = {
  'Public domain', 'CC0', 'PD-USGov',
  'CC BY 2.0', 'CC BY 2.5', 'CC BY 3.0', 'CC BY 4.0',
  'CC BY-SA 2.0', 'CC BY-SA 2.5', 'CC BY-SA 3.0', 'CC BY-SA 4.0',
};

// Length limits (characters, every language).
const maxQuestion = 110;
const maxOption = 32;
const maxExplanation = 140;
const maxStoryTitle = 28;
const maxChapterTitle = 40;
const storyWords = (min: 120, max: 180);

/// Depth rules for published stories (not superficial): real people and
/// venues by name, the score and the moment (docs/content-plan.md § 2).
const minNamedHighlights = 3;
const minSummaryChars = 80;

class ContentReport {
  final errors = <String>[];
  final warnings = <String>[];

  /// language → (translated fields, total fields)
  final coverage = {for (final l in languages) l: [0, 0]};

  bool get ok => errors.isEmpty;

  void error(String m) => errors.add(m);
  void warn(String m) => warnings.add(m);

  String summary() {
    final b = StringBuffer();
    for (final e in errors) {
      b.writeln('ERROR   $e');
    }
    for (final w in warnings) {
      b.writeln('warning $w');
    }
    b.writeln();
    b.writeln('Translation coverage:');
    for (final l in languages) {
      final c = coverage[l]!;
      final pct = c[1] == 0 ? 100 : (c[0] * 100 / c[1]).round();
      b.writeln('  $l: ${c[0]}/${c[1]} ($pct%)');
    }
    b.writeln('${errors.length} error(s), ${warnings.length} warning(s)');
    return b.toString();
  }
}

ContentReport validateContentDir(String root) {
  String read(String p) => File('$root/$p').readAsStringSync();
  final casesFile = File('$root/content_src/guess/cases.json');
  return validateContent(
    guessCasesJson: casesFile.existsSync() ? casesFile.readAsStringSync() : null,
    chaptersJson: read('assets/content/chapters.json'),
    questionsJson: read('assets/content/questions.json'),
    quizzesJson: read('assets/content/quizzes.json'),
    imagesJson: read('assets/content/images.json'),
    fileExists: (p) => File('$root/$p').existsSync(),
  );
}

ContentReport validateContent({
  required String chaptersJson,
  required String questionsJson,
  required String quizzesJson,
  required String imagesJson,
  String? guessCasesJson,
  bool Function(String path)? fileExists,
}) {
  final r = ContentReport();
  final idPattern = RegExp(r'^[a-z0-9][a-z0-9-]*$');

  // ---------------------------------------------------------------- helpers
  /// Checks a localized text field; returns the source-language value.
  String text(Object? field, String where, {int? max, bool required = true}) {
    if (field == null) {
      if (required) r.error('$where: missing');
      return '';
    }
    if (field is! Map) {
      r.error('$where: must be {"tr": …, "en": …, "de": …}');
      return '';
    }
    for (final l in languages) {
      final v = field[l];
      r.coverage[l]![1]++;
      if (v == null || (v is String && v.trim().isEmpty)) {
        if (l == sourceLanguage) r.error('$where: missing "$l" text');
        continue;
      }
      r.coverage[l]![0]++;
      if (v is! String) {
        r.error('$where.$l: must be a string');
      } else if (max != null && v.length > max) {
        r.error('$where.$l: ${v.length} chars > $max ("$v")');
      }
    }
    final src = field[sourceLanguage];
    return src is String ? src : '';
  }

  void urls(Object? v, String where) {
    if (v is! String || !v.startsWith('https://')) r.error('$where: needs an https:// source');
  }

  // ---------------------------------------------------------------- images
  final images = <String>{};
  for (final raw in jsonDecode(imagesJson) as List) {
    final j = raw as Map<String, dynamic>;
    final id = j['id'] as String? ?? '?';
    if (!images.add(id)) r.error('image $id: duplicate id');
    if (!allowedLicenses.contains(j['license'])) r.error('image $id: license "${j['license']}" not allowed');
    if ((j['author'] as String? ?? '').trim().isEmpty) r.error('image $id: missing author');
    urls(j['source_url'], 'image $id.source_url');
    final variants = j['variants'] as Map<String, dynamic>? ?? const {};
    if (variants.isEmpty) r.error('image $id: no variants (run tool/images.py build)');
    for (final p in variants.values) {
      if (!(p as String).endsWith('.webp')) r.error('image $id: variant $p is not WebP');
      if (fileExists != null && !fileExists(p)) r.error('image $id: missing file $p');
    }
    if ((j['preview'] as String? ?? '').isEmpty) r.error('image $id: missing preview');
  }

  // ---------------------------------------------------------------- questions
  final questions = <String, Map<String, dynamic>>{};
  final seenText = <String, String>{};
  for (final raw in jsonDecode(questionsJson) as List) {
    final q = raw as Map<String, dynamic>;
    final id = q['id'] as String? ?? '';
    final where = 'question $id';
    if (!idPattern.hasMatch(id)) r.error('$where: bad id');
    if (questions.containsKey(id)) r.error('$where: duplicate id');
    questions[id] = q;
    if (!sports.contains(q['sport'])) r.error('$where: unknown sport ${q['sport']}');
    if (q['difficulty'] != null && !difficulties.contains(q['difficulty'])) {
      r.error('$where: unknown difficulty ${q['difficulty']}');
    }
    final qt = text(q['question'], '$where.question', max: maxQuestion);
    final norm = qt.toLowerCase().replaceAll(RegExp(r'[^a-zçğıöşü0-9]'), '');
    if (norm.isNotEmpty) {
      final other = seenText[norm];
      if (other != null) r.error('$where: same question text as $other');
      seenText[norm] = id;
    }
    final opts = q['options'];
    if (opts is! Map || opts[sourceLanguage] is! List) {
      r.error('$where.options: missing "tr" list');
    } else {
      for (final l in languages) {
        r.coverage[l]![1]++;
        final list = opts[l];
        if (list == null) continue;
        r.coverage[l]![0]++;
        final o = (list as List).cast<String>();
        if (o.length != 4) r.error('$where.options.$l: needs exactly 4 options (has ${o.length})');
        if (o.toSet().length != o.length) r.error('$where.options.$l: duplicate options');
        for (final x in o) {
          if (x.length > maxOption) r.error('$where.options.$l: "$x" ${x.length} chars > $maxOption');
          final low = x.toLowerCase();
          if (low.contains('hepsi') || low.contains('hiçbiri')) r.error('$where: no "hepsi/hiçbiri" options');
        }
      }
    }
    final a = q['answer'];
    if (a is! int || a < 0 || a > 3) r.error('$where.answer: must be 0..3');
    if (q['explanation'] != null) text(q['explanation'], '$where.explanation', max: maxExplanation);
    urls(q['source'], '$where.source');
    final vu = q['valid_until'];
    if (vu != null && (vu is! String || DateTime.tryParse(vu) == null)) {
      r.error('$where.valid_until: must be an ISO date');
    }
  }

  void refs(Object? ids, String where, {int? min, int? max}) {
    final list = (ids as List?)?.cast<String>() ?? const [];
    if (min != null && list.length < min) r.error('$where: needs at least $min (has ${list.length})');
    if (max != null && list.length > max) r.error('$where: at most $max (has ${list.length})');
    for (final id in list) {
      if (!questions.containsKey(id)) r.error('$where: unknown question $id');
    }
  }

  // ---------------------------------------------------------------- chapters
  final chapterIds = <String>{};
  final stageIds = <String>{};
  final numbers = <int>[];
  for (final raw in jsonDecode(chaptersJson) as List) {
    final c = raw as Map<String, dynamic>;
    final id = c['id'] as String? ?? '';
    final where = 'chapter $id';
    if (!chapterIds.add(id)) r.error('$where: duplicate id');
    final n = c['number'];
    if (n is! int) {
      r.error('$where.number: must be an int');
    } else {
      numbers.add(n);
    }
    if (c['season'] is! int || (c['season'] as int) < 1) r.error('$where.season: must be ≥ 1');
    text(c['title'], '$where.title', max: maxChapterTitle);
    final cs = (c['sports'] as List? ?? const []);
    if (cs.isEmpty) r.error('$where.sports: empty');
    for (final s in cs) {
      if (!sports.contains(s)) r.error('$where.sports: unknown $s');
    }
    final stages = (c['stages'] as List? ?? const []).cast<Map<String, dynamic>>();
    if (stages.length != 3) r.error('$where: needs exactly 3 stages (has ${stages.length})');
    for (final st in stages) {
      final sid = st['id'] as String? ?? '';
      final sw = 'stage $sid';
      final draft = st['draft'] == true;
      if (!stageIds.add(sid)) r.error('$sw: duplicate id');
      text(st['title'], '$sw.title', max: maxStoryTitle);
      final summary = text(st['summary'], '$sw.summary');
      if (!draft && summary.length < minSummaryChars) {
        r.warn('$sw.summary: ${summary.length} chars — name the people, place and result');
      }
      if (draft && summary.contains('yazılacak')) {
        r.warn('$sw: draft has no concrete plan yet (event, people, venue)');
      }
      final paras = st['paragraphs'];
      if (paras is! Map || paras[sourceLanguage] is! List || (paras[sourceLanguage] as List).isEmpty) {
        r.error('$sw.paragraphs: missing "tr" list');
      } else {
        for (final l in languages) {
          r.coverage[l]![1]++;
          final list = paras[l];
          if (list == null) continue;
          r.coverage[l]![0]++;
          var words = 0;
          final names = <String>{};
          var scores = 0, times = 0;
          for (final p in (list as List).cast<String>()) {
            for (final seg in parseStoryMarkup(p).whereType<HighlightSegment>()) {
              switch (seg.kind) {
                case HighlightKind.name:
                  names.add(seg.text.toLowerCase());
                case HighlightKind.score:
                  scores++;
                case HighlightKind.time:
                  times++;
                case HighlightKind.record:
                  break;
              }
            }
            for (final m in RegExp(r'\[\[(\w+):').allMatches(p)) {
              if (!HighlightKind.values.any((k) => k.name == m[1])) {
                r.error('$sw.paragraphs.$l: unknown highlight kind "${m[1]}"');
              }
            }
            final plain = stripStoryMarkup(p);
            if (plain.contains('[[') || plain.contains(']]')) {
              r.error('$sw.paragraphs.$l: broken highlight markup');
            }
            words += plain.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
          }
          if (!draft && l == sourceLanguage && (words < storyWords.min || words > storyWords.max)) {
            r.warn('$sw: $words words (target ${storyWords.min}–${storyWords.max})');
          }
          if (!draft && l == sourceLanguage) {
            if (names.length < minNamedHighlights) {
              r.error('$sw: only ${names.length} named people/venues highlighted '
                  '(need ≥ $minNamedHighlights [[name:…]] — athletes, coaches, stadiums)');
            }
            if (scores == 0) r.error('$sw: no [[score:…]] highlight');
            if (times == 0) r.error('$sw: no [[time:…]] highlight (date or minute)');
          }
        }
      }
      final imgs = (st['image_ids'] as List? ?? const []).cast<String>();
      for (final img in imgs) {
        if (!images.contains(img)) r.error('$sw.image_ids: unknown image $img');
      }
      if (!draft && imgs.length < 3) r.warn('$sw: ${imgs.length} photo(s) (target 1 cover + 2–3 gallery)');
      refs(st['branch_question_ids'], '$sw.branch_question_ids', min: 3, max: 4);
      if (!draft) {
        final src = (st['sources'] as List? ?? const []);
        if (src.isEmpty) r.error('$sw: published story needs sources');
        for (final s in src) {
          urls(s, '$sw.sources');
        }
      }
    }
    refs(c['bonus_question_ids'], '$where.bonus_question_ids', max: 2);
    final finals = (c['final_question_ids'] as List? ?? const []).length;
    refs(c['final_question_ids'], '$where.final_question_ids', min: 1);
    final seasonFinale = n is int && n % 5 == 0;
    final target = seasonFinale ? 10 : 6;
    if (finals < target) r.warn('$where: $finals final question(s) (target $target)');
  }
  numbers.sort();
  for (var i = 0; i < numbers.length; i++) {
    if (numbers[i] != i + 1) {
      r.error('chapters: numbers must run 1..${numbers.length} without gaps (got $numbers)');
      break;
    }
  }

  // ---------------------------------------------------------------- quizzes
  final quizzes = jsonDecode(quizzesJson) as Map<String, dynamic>;
  final quizIds = <String>{};
  var trending = 0;
  for (final group in ['heroes', 'for_you']) {
    for (final raw in (quizzes[group] as List? ?? const [])) {
      final q = raw as Map<String, dynamic>;
      final id = q['id'] as String? ?? '';
      final where = 'quiz $id';
      if (!quizIds.add(id)) r.error('$where: duplicate id');
      text(q['title'], '$where.title', max: maxChapterTitle);
      if (!sports.contains(q['sport'])) r.error('$where: unknown sport ${q['sport']}');
      if (!difficulties.contains(q['difficulty'])) r.error('$where: unknown difficulty');
      if (q['stars'] is! int || (q['stars'] as int) <= 0) r.error('$where.stars: must be > 0');
      if (!quizIcons.contains(q['icon'])) r.error('$where.icon: unknown "${q['icon']}"');
      for (final c in (q['colors'] as List? ?? const [])) {
        if (!RegExp(r'^#[0-9A-Fa-f]{8}$').hasMatch(c as String)) r.error('$where.colors: bad color $c');
      }
      refs(q['question_ids'], '$where.question_ids', min: 1);
      if (q['trending'] == true) trending++;
    }
  }
  if (trending != 1) r.error('quizzes: exactly one hero must be "trending" (has $trending)');

  // ---------------------------------------------------------------- guess cases
  // Server-side only (content_src/guess, never bundled). docs/content-plan.md § 4.
  if (guessCasesJson != null) {
    final ids = <String>{};
    final perSport = <String, int>{};
    for (final raw in jsonDecode(guessCasesJson) as List) {
      final c = raw as Map<String, dynamic>;
      final id = c['id'] as String? ?? '';
      final where = 'guess $id';
      if (!idPattern.hasMatch(id)) r.error('$where: bad id');
      if (!ids.add(id)) r.error('$where: duplicate id');
      if ((c['display_name'] as String? ?? '').isEmpty) r.error('$where: missing display_name');
      if (!sports.contains(c['sport'])) r.error('$where: unknown sport ${c['sport']}');
      perSport[c['sport'] as String? ?? '?'] = (perSport[c['sport']] ?? 0) + 1;
      if (!difficulties.contains(c['difficulty'])) r.error('$where: unknown difficulty');
      final born = c['birth_year'];
      if (born is! int || born < 1880 || born > 2015) r.error('$where: implausible birth_year');
      if (c['active'] is! bool) r.error('$where.active: must be true/false');
      if ((c['era'] as String? ?? '').isEmpty) r.error('$where: missing era');
      if ((c['nationality'] as String? ?? '').isEmpty) r.error('$where: missing nationality');
      for (final cl in (c['clubs'] as List? ?? const [])) {
        final m = cl as Map<String, dynamic>;
        if (m['from'] is int && m['to'] is int && (m['from'] as int) > (m['to'] as int)) {
          r.error('$where: club ${m['club']} ends before it starts');
        }
      }
      text(c['result_summary'], '$where.result_summary', max: maxExplanation);
      final srcs = (c['sources'] as List? ?? const []);
      if (srcs.isEmpty) r.error('$where: needs sources');
      for (final u in srcs) {
        urls(u, '$where.sources');
      }
      final img = c['image_id'];
      if (img != null && !images.contains(img)) r.error('$where: unknown image $img');
      if (img == null) r.warn('$where: no licensed portrait yet (result card shows initials)');
      // The reporter must never reveal the name: aliases must not leak into facts.
      final name = (c['display_name'] as String).toLowerCase();
      final facts = ((c['fun_facts'] as Map?)?[sourceLanguage] as List? ?? const []).cast<String>();
      for (final f in facts) {
        if (f.toLowerCase().contains(name.split(' ').last)) {
          r.error('$where: fun fact reveals the name ("$f")');
        }
      }
    }
    for (final s in sports) {
      if ((perSport[s] ?? 0) < 8) r.warn('guess: ${perSport[s] ?? 0} case(s) for $s (target ≥ 8)');
    }
  }

  return r;
}
