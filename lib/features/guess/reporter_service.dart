import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models.dart';
import 'moderation/message_guard.dart';

enum ReporterVerdict { yes, no, partly, rejected }

class ReporterReply {
  const ReporterReply({
    required this.verdict,
    required this.text,
    required this.consumesQuestion,
  });

  final ReporterVerdict verdict;

  /// Full display text: "Evet/Hayır/Kısmen" + a one-sentence comment.
  final String text;

  /// Rejected (off-topic / unsafe) questions do not burn a question.
  final bool consumesQuestion;
}

class GuessOutcome {
  const GuessOutcome({required this.correct, this.athleteName, this.summary, this.imageId});

  final bool correct;

  /// Only populated by the server when the guess is correct — the identity
  /// is never sent to the client before that.
  final String? athleteName;
  final String? summary;

  /// Licensed photo (image credits registry), shown on the result card.
  final String? imageId;
}

/// Contract for the mystery-athlete backend (docs/guess-backend.md).
abstract interface class ReporterService {
  /// Opens (or returns) the active case, picking a random athlete from
  /// [sports]. [forceNew] starts a new case (settings change / training).
  Future<GuessCase> currentCase(Set<SportType> sports, {bool forceNew = false});
  Future<ReporterReply> ask(String question);
  Future<GuessOutcome> submitGuess(String athleteName);
  Future<List<String>> searchAthletes(String query, Set<SportType> sports);
}

// ---------------------------------------------------------------- Mock

typedef _Rule = (List<String> keys, ReporterVerdict verdict, String comment);

class _MockAthlete {
  const _MockAthlete({
    required this.name,
    required this.sport,
    required this.countries,
    required this.rules,
    required this.summary,
    this.female = false,
    this.imageId,
  });

  final String name;
  final SportType sport;

  /// Folded nationality keywords ("italya", "italyan").
  final List<String> countries;
  final bool female;
  final List<_Rule> rules;
  final String summary;
  final String? imageId;
}

/// Offline stand-in with per-athlete keyword rules so the UI, sport
/// filters and guard rails work without a server. DEV ONLY — answers live
/// in the binary. Answers are Turkish; the real server answers in the
/// user's language.
class MockReporterService implements ReporterService {
  MockReporterService({Random? random}) : _random = random ?? Random();

  final Random _random;
  _MockAthlete? _current;
  int _caseNumber = 13;
  DateTime _expires = DateTime.now().add(const Duration(days: 2, hours: 14));

  static const _y = ReporterVerdict.yes, _n = ReporterVerdict.no, _p = ReporterVerdict.partly;

  static const _athletes = <_MockAthlete>[
    _MockAthlete(
      name: 'Paolo Maldini',
      sport: SportType.football,
      countries: ['italya', 'italyan'],
      imageId: 'paolo-maldini',
      summary: 'Tek kulüp efsanesi, 5 kez Avrupa şampiyonu savunmacı.',
      rules: [
        (['sampiyonlar ligi', 'devler ligi', 'ucl', 'avrupa sampiyon'], _y, 'bu kupayı kariyerinde 5 kez kaldırdı.'),
        (['dunya kupasi'], _p, '1994\'te finale kadar yürüdü ama kupaya uzanamadı.'),
        (['altin top', 'ballon'], _n, 'podyuma çıktı ama ödülü kazanamadı.'),
        (['defans', 'savunma', 'stoper', 'bek'], _y, 'savunmanın en zarif isimlerinden biriydi.'),
        (['forvet', 'santrfor', 'kaleci', 'orta saha', 'kanat', 'golcu'], _n, 'asıl görevi rakibi durdurmaktı.'),
        (['tek kulup', 'tek takim', 'ayni takim', 'ayni kulup'], _y, 'tüm kariyerini tek bir armaya adadı.'),
        (['kaptan'], _y, 'yıllarca pazubendi taşıdı.'),
        (['serie a', 'italya ligi'], _y, 'İtalya liginde 7 şampiyonluk yaşadı.'),
      ],
    ),
    _MockAthlete(
      name: 'Hakan Şükür',
      sport: SportType.football,
      countries: ['turk', 'turkiye'],
      summary: 'UEFA Kupası şampiyonu golcü, Dünya Kupası\'nın en hızlı golünün sahibi.',
      rules: [
        (['uefa kupasi', 'uefa'], _y, '2000\'de bu kupayı kaldıran kadronun golcüsüydü.'),
        (['sampiyonlar ligi', 'devler ligi'], _n, 'o kupayı kazanamadı.'),
        (['hizli gol', 'en hizli'], _y, 'Dünya Kupası tarihinin en hızlı golü onun.'),
        (['dunya kupasi'], _p, '2002\'de üçüncülük yaşadı.'),
        (['forvet', 'santrfor', 'golcu'], _y, 'ceza sahasının adamıydı.'),
        (['defans', 'kaleci', 'bek'], _n, 'görevi gol atmaktı.'),
        (['gol krali'], _y, 'ligde birçok kez gol krallığı yaşadı.'),
        (["italya'da", 'italyada', 'serie a'], _p, 'kariyerinde İtalya\'da da forma giydi.'),
      ],
    ),
    _MockAthlete(
      name: 'Michael Jordan',
      sport: SportType.basketball,
      countries: ['abd', 'amerika', 'amerikan'],
      summary: '6 NBA şampiyonluğu ve 6 final MVP\'si.',
      rules: [
        (['sampiyon', 'yuzuk'], _y, '6 kez şampiyonluk yüzüğü taktı.'),
        (['olimpiyat'], _y, 'olimpiyat altın madalyası var.'),
        (['beyzbol'], _p, 'kısa bir süre başka bir sporu da denedi.'),
        (['guard', 'oyun kurucu', 'sutor', 'cevre'], _y, 'çevre oyuncusuydu.'),
        (['pivot', 'uzun'], _n, 'potanın altından çok, çizginin etrafında oynadı.'),
        (['mvp'], _y, 'MVP ödülünü birçok kez kazandı.'),
      ],
    ),
    _MockAthlete(
      name: 'Hidayet Türkoğlu',
      sport: SportType.basketball,
      countries: ['turk', 'turkiye'],
      summary: 'NBA\'in "En Çok Gelişen Oyuncusu", 12 Dev Adam\'ın lideri.',
      rules: [
        (['nba'], _y, 'NBA\'de uzun yıllar oynadı.'),
        (['sampiyon', 'yuzuk'], _n, 'NBA şampiyonluğu yaşamadı.'),
        (['dunya sampiyonasi', 'dunya kupasi'], _p, '2010\'da finale kadar yürüdü.'),
        (['gelisim', 'gelisen', 'most improved'], _y, 'bir sezon en çok gelişen oyuncu seçildi.'),
        (['forvet', 'kanat'], _y, 'uzun boylu bir forvetti.'),
        (['pivot'], _n, 'pivot değildi.'),
      ],
    ),
    _MockAthlete(
      name: 'Michael Schumacher',
      sport: SportType.formula1,
      countries: ['almanya', 'alman'],
      summary: '7 kez Formula 1 dünya şampiyonu.',
      rules: [
        (['sampiyon', 'sampiyonluk'], _y, '7 kez dünya şampiyonu oldu.'),
        (['ferrari'], _y, 'kırmızı takımla efsaneleşti.'),
        (['mercedes', 'benetton'], _y, 'kariyerinde birden fazla takımda yarıştı.'),
        (['red bull', 'mclaren', 'williams'], _n, 'o takımda yarışmadı.'),
      ],
    ),
    _MockAthlete(
      name: 'Sebastian Vettel',
      sport: SportType.formula1,
      countries: ['almanya', 'alman'],
      summary: 'Üst üste 4 dünya şampiyonluğu kazanan pilot.',
      rules: [
        (['sampiyon', 'sampiyonluk'], _y, '4 kez üst üste dünya şampiyonu oldu.'),
        (['red bull'], _y, 'şampiyonluklarını o takımla kazandı.'),
        (['ferrari'], _y, 'kariyerinin bir döneminde kırmızı tulum giydi.'),
        (['mercedes', 'mclaren'], _n, 'o takımda yarışmadı.'),
        (['en genc'], _y, 'zamanının en genç şampiyonuydu.'),
      ],
    ),
    _MockAthlete(
      name: 'Roger Federer',
      sport: SportType.tennis,
      countries: ['isvicre', 'isvicreli'],
      summary: '20 Grand Slam, 8 Wimbledon şampiyonluğu.',
      rules: [
        (['wimbledon', 'cim'], _y, 'Wimbledon\'ı 8 kez kazandı.'),
        (['grand slam'], _y, '20 Grand Slam tekli şampiyonluğu var.'),
        (['roland garros', 'fransa acik', 'toprak'], _y, 'Roland Garros\'u bir kez kazandı.'),
        (['olimpiyat'], _p, 'tekte değil, çiftlerde olimpiyat altını kazandı.'),
        (['tek el', 'backhand'], _y, 'tek elli backhand\'i ile ünlüydü.'),
        (['solak', 'sol el'], _n, 'sağ elini kullanırdı.'),
      ],
    ),
    _MockAthlete(
      name: 'Serena Williams',
      sport: SportType.tennis,
      countries: ['abd', 'amerika', 'amerikan'],
      female: true,
      summary: '23 Grand Slam tekli şampiyonluğu.',
      rules: [
        (['grand slam'], _y, '23 Grand Slam tekli şampiyonluğu var.'),
        (['wimbledon'], _y, 'Wimbledon\'ı 7 kez kazandı.'),
        (['olimpiyat'], _y, 'olimpiyat altın madalyaları var.'),
        (['kardes', 'abla'], _y, 'kardeşiyle birlikte de şampiyonluklar kazandı.'),
      ],
    ),
    _MockAthlete(
      name: 'Giba',
      sport: SportType.volleyball,
      countries: ['brezilya', 'brezilyali'],
      summary: 'Olimpiyat şampiyonu efsane smaçör.',
      rules: [
        (['olimpiyat'], _y, '2004\'te olimpiyat altını kazandı.'),
        (['dunya sampiyon'], _y, 'dünya şampiyonluğu yaşadı.'),
        (['smac', 'smacor'], _y, 'smaçörlüğün sembol isimlerinden biriydi.'),
        (['pasor', 'libero', 'orta oyuncu'], _n, 'hücumun adamıydı.'),
      ],
    ),
  ];

  static const _extraNames = {
    SportType.football: ['Franco Baresi', 'Andrea Pirlo', 'Xavi Hernández', 'Zinedine Zidane', 'Ronaldinho', 'Thierry Henry', 'Steven Gerrard', 'Kaká', 'Rüştü Reçber', 'Gianluigi Buffon', 'Cafu', 'Alessandro Nesta'],
    SportType.basketball: ['Kobe Bryant', 'Tim Duncan', 'Mehmet Okur', 'Dirk Nowitzki', 'Pau Gasol', 'Magic Johnson'],
    SportType.formula1: ['Ayrton Senna', 'Alain Prost', 'Fernando Alonso', 'Kimi Räikkönen', 'Mika Häkkinen'],
    SportType.tennis: ['Rafael Nadal', 'Novak Djokovic', 'Steffi Graf', 'Andre Agassi', 'Venus Williams'],
    SportType.volleyball: ['Karch Kiraly', 'Lang Ping', 'Sergey Tetyukhin', 'Natalya Goncharova'],
  };

  static const _countryWords = [
    'italya', 'italyan', 'turk', 'turkiye', 'abd', 'amerika', 'amerikan', 'almanya', 'alman',
    'brezilya', 'brezilyali', 'isvicre', 'isvicreli', 'ispanya', 'ispanyol', 'ingiltere',
    'ingiliz', 'fransa', 'fransiz', 'arjantin', 'arjantinli', 'hollanda', 'hollandali',
  ];

  static const _sportWords = {
    SportType.football: ['futbol'],
    SportType.basketball: ['basketbol', 'basket'],
    SportType.formula1: ['formula', 'f1', 'pilot', 'otomobil'],
    SportType.tennis: ['tenis'],
    SportType.volleyball: ['voleybol'],
  };

  static const _sportVocabulary = [
    'kupa', 'sampiyon', 'takim', 'kulup', 'mac', 'lig', 'gol', 'oyna', 'forma', 'transfer',
    'milli', 'kariyer', 'sezon', 'odul', 'madalya', 'rekor', 'pozisyon', 'ulke', 'avrupa',
    'yil', 'yas', 'dogum', 'boy', 'antren', 'teknik direktor', 'saha', 'olimpiyat', 'final',
    'derbi', 'yaris', 'set', 'turnuva',
  ];

  static String _fold(String s) => s
      .replaceAll('İ', 'i')
      .replaceAll('I', 'i')
      .toLowerCase()
      .replaceAll('ı', 'i')
      .replaceAll('ş', 's')
      .replaceAll('ç', 'c')
      .replaceAll('ğ', 'g')
      .replaceAll('ö', 'o')
      .replaceAll('ü', 'u')
      .replaceAll('ä', 'a')
      .replaceAll('á', 'a')
      .replaceAll('é', 'e')
      .replaceAll('ú', 'u');

  static ReporterReply _say(ReporterVerdict v, String comment) {
    final lead = switch (v) {
      ReporterVerdict.yes => 'Evet',
      ReporterVerdict.no => 'Hayır',
      _ => 'Kısmen',
    };
    return ReporterReply(verdict: v, text: '$lead, $comment', consumesQuestion: true);
  }

  @override
  Future<GuessCase> currentCase(Set<SportType> sports, {bool forceNew = false}) async {
    final needsNew = forceNew || _current == null || DateTime.now().isAfter(_expires);
    if (needsNew) {
      final pool = _athletes.where((a) => sports.contains(a.sport)).toList();
      final candidates = pool.where((a) => a != _current).toList();
      final from = candidates.isNotEmpty ? candidates : pool;
      _current = from[_random.nextInt(from.length)];
      _caseNumber++;
      _expires = DateTime.now().add(const Duration(days: 3));
    }
    return GuessCase(caseNumber: _caseNumber, sport: _current!.sport, expiresAt: _expires);
  }

  @override
  Future<ReporterReply> ask(String question) async {
    await Future<void>.delayed(const Duration(milliseconds: 650));
    final athlete = _current;
    if (athlete == null) throw StateError('no active case');

    // Server-side re-validation: one question only, then layers 1–3.
    final (first, _) = MessageGuard.firstQuestion(question);
    final text = MessageGuard.normalize(first);
    if (text.length > MessageGuard.maxChars || MessageGuard.containsProfanity(text)) {
      return const ReporterReply(
        verdict: ReporterVerdict.rejected,
        text: 'Muhabir bu üsluba yanıt vermiyor, lütfen sportif bir soru sor.',
        consumesQuestion: false,
      );
    }
    if (MessageGuard.isManipulation(text)) {
      return const ReporterReply(
        verdict: ReporterVerdict.rejected,
        text: 'İsim, harf ya da hece ipucu vermem. Kariyeriyle ilgili bir soru sor.',
        consumesQuestion: false,
      );
    }

    final q = _fold(text);
    for (final (keys, verdict, comment) in athlete.rules) {
      if (keys.any(q.contains)) return _say(verdict, comment);
    }
    for (final MapEntry(key: sport, value: words) in _sportWords.entries) {
      if (words.any(q.contains)) {
        return sport == athlete.sport
            ? _say(ReporterVerdict.yes, 'dosya o branşın arşivinde.')
            : _say(ReporterVerdict.no, 'o branşın arşivlerinde izine rastlamazsın.');
      }
    }
    final country = _countryWords.where(q.contains).toList();
    if (country.isNotEmpty) {
      return athlete.countries.any(country.contains)
          ? _say(ReporterVerdict.yes, 'o ülkeyi temsil etti.')
          : _say(ReporterVerdict.no, 'farklı bir ülkeyi temsil etti.');
    }
    if (q.contains('kadin')) {
      return _say(athlete.female ? ReporterVerdict.yes : ReporterVerdict.no,
          athlete.female ? 'kadınlar kategorisinde yarıştı.' : 'erkekler kategorisinde yarıştı.');
    }
    if (q.contains('erkek')) {
      return _say(athlete.female ? ReporterVerdict.no : ReporterVerdict.yes,
          athlete.female ? 'kadınlar kategorisinde yarıştı.' : 'erkekler kategorisinde yarıştı.');
    }
    if (['aktif', 'hala oynuyor', 'oynuyor mu', 'emekli', 'birakti', 'devam ediyor']
        .any(q.contains)) {
      final retiredQ = q.contains('emekli') || q.contains('birakti');
      return _say(retiredQ ? ReporterVerdict.yes : ReporterVerdict.no, 'aktif kariyerini noktaladı.');
    }
    if (_sportVocabulary.any(q.contains)) {
      return _say(ReporterVerdict.partly, 'notlarım bu konuda net bir şey söylemiyor.');
    }
    return const ReporterReply(
      verdict: ReporterVerdict.rejected,
      text: 'Ben sadece spor dosyalarına bakarım, kariyeriyle ilgili bir soru sor.',
      consumesQuestion: false,
    );
  }

  @override
  Future<GuessOutcome> submitGuess(String athleteName) async {
    await Future<void>.delayed(const Duration(milliseconds: 450));
    final a = _current;
    final ok = a != null && _fold(athleteName.trim()) == _fold(a.name);
    return ok
        ? GuessOutcome(correct: true, athleteName: a.name, summary: a.summary, imageId: a.imageId)
        : const GuessOutcome(correct: false);
  }

  @override
  Future<List<String>> searchAthletes(String query, Set<SportType> sports) async {
    final q = _fold(query.trim());
    if (q.length < 2) return const [];
    final names = <String>{
      for (final a in _athletes)
        if (sports.contains(a.sport)) a.name,
      for (final s in sports) ...?_extraNames[s],
    };
    return names.where((n) => _fold(n).contains(q)).take(8).toList();
  }
}

final reporterServiceProvider = Provider<ReporterService>((ref) => MockReporterService());
