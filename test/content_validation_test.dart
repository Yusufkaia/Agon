import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../tool/content_validator.dart';

String _read(String p) => File(p).readAsStringSync();

ContentReport _validate({
  List<dynamic>? chapters,
  List<dynamic>? questions,
  Map<String, dynamic>? quizzes,
}) =>
    validateContent(
      chaptersJson: chapters == null ? _read('assets/content/chapters.json') : jsonEncode(chapters),
      questionsJson: questions == null ? _read('assets/content/questions.json') : jsonEncode(questions),
      quizzesJson: quizzes == null ? _read('assets/content/quizzes.json') : jsonEncode(quizzes),
      imagesJson: _read('assets/content/images.json'),
      fileExists: (p) => File(p).existsSync(),
    );

List<dynamic> _questions() => jsonDecode(_read('assets/content/questions.json')) as List;
List<dynamic> _chapters() => jsonDecode(_read('assets/content/chapters.json')) as List;

void main() {
  test('bundled content has no errors', () {
    final r = validateContentDir(Directory.current.path);
    expect(r.errors, isEmpty, reason: r.summary());
  });

  group('catches broken content', () {
    test('option too long / wrong option count / bad answer', () {
      final q = _questions();
      (q[0]['options']['tr'] as List)[0] = 'x' * 40;
      (q[1]['options']['tr'] as List).removeLast();
      q[2]['answer'] = 7;
      final r = _validate(questions: q);
      expect(r.errors.join('\n'), allOf(contains('> 32'), contains('exactly 4'), contains('0..3')));
    });

    test('missing source and duplicate question text', () {
      final q = _questions();
      q[0]['source'] = null;
      q[1]['question'] = Map.of(q[2]['question'] as Map);
      final r = _validate(questions: q);
      expect(r.errors.join('\n'), allOf(contains('https:// source'), contains('same question text')));
    });

    test('unknown references, broken markup, too few branches', () {
      final c = _chapters();
      final stage = (c[0]['stages'] as List)[0] as Map;
      stage['image_ids'] = ['no-such-photo'];
      (stage['paragraphs']['tr'] as List)[0] = 'Skor [[color:3-0]] ve [[score:1-1';
      stage['branch_question_ids'] = ['ucl1'];
      final r = _validate(chapters: c);
      final all = r.errors.join('\n');
      expect(all, contains('unknown image no-such-photo'));
      expect(all, contains('unknown highlight kind "color"'));
      expect(all, contains('broken highlight markup'));
      expect(all, contains('needs at least 3'));
    });

    test('published story without sources is an error, draft is not', () {
      final c = _chapters();
      ((c[0]['stages'] as List)[0] as Map).remove('sources');
      expect(_validate(chapters: c).errors.join('\n'), contains('needs sources'));
      final d = _chapters();
      final draft = [
        for (final c in d)
          for (final st in (c as Map)['stages'] as List)
            if ((st as Map)['draft'] == true) st,
      ].first;
      draft.remove('sources');
      expect(_validate(chapters: d).errors, isEmpty);
    });

    test('published stories must name people/venues, score and moment', () {
      final c = _chapters();
      final st = (c[0]['stages'] as List)[0] as Map;
      st['paragraphs'] = {
        'tr': ['Bir takım geriden geldi ve kupayı kazandı. Çok güzel bir geceydi.'],
      };
      final all = _validate(chapters: c).errors.join('\n');
      expect(all, contains('named people/venues'));
      expect(all, contains('no [[score:'));
      expect(all, contains('no [[time:'));
    });

    test('guess case facts must not reveal the athlete', () {
      final cases = jsonDecode(_read('content_src/guess/cases.json')) as List;
      (cases.first as Map)['fun_facts'] = {
        'tr': ['Babası Cesare Maldini de kaptandı.'],
      };
      final r = validateContent(
        chaptersJson: _read('assets/content/chapters.json'),
        questionsJson: _read('assets/content/questions.json'),
        quizzesJson: _read('assets/content/quizzes.json'),
        imagesJson: _read('assets/content/images.json'),
        guessCasesJson: jsonEncode(cases),
      );
      expect(r.errors.join('\n'), contains('reveals the name'));
    });

    test('chapter numbers must be continuous', () {
      final c = _chapters()..removeAt(3);
      expect(_validate(chapters: c).errors.join('\n'), contains('without gaps'));
    });
  });
}
