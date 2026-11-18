import 'package:material_ui/material_ui.dart';

import 'models.dart';

/// Placeholder content. Replace with `assets/content/` JSON (Faz 0/1).
/// Chapter 1 has real story text; chapters 2–15 carry the planned titles
/// with placeholder text until content production (docs/content-plan.md).
abstract final class MockContent {
  // ---------------------------------------------------------------- Questions

  static const _football = [
    TriviaQuestion(
      id: 'ucl1',
      question: 'Şampiyonlar Ligi\'ni en çok kazanan kulüp hangisidir?',
      options: ['AC Milan', 'Real Madrid', 'Bayern Münih', 'Liverpool'],
      answerIndex: 1,
      sport: SportType.football,
      explanation: 'Real Madrid, turnuvanın açık ara en başarılı kulübü.',
    ),
    TriviaQuestion(
      id: 'ucl2',
      question: '2005 İstanbul finalinde kupayı hangi takım kaldırdı?',
      options: ['AC Milan', 'Liverpool', 'Chelsea', 'Barcelona'],
      answerIndex: 1,
      sport: SportType.football,
      explanation: '0-3 geriden gelip penaltılarla kazanılan efsane gece.',
    ),
    TriviaQuestion(
      id: 'ucl3',
      question: 'Kupa Avrupa\'nın adı hangi sezon Şampiyonlar Ligi oldu?',
      options: ['1988-89', '1992-93', '1995-96', '1999-00'],
      answerIndex: 1,
      sport: SportType.football,
    ),
    TriviaQuestion(
      id: 'pl1',
      question: 'Premier Lig hangi yıl kuruldu?',
      options: ['1988', '1990', '1992', '1995'],
      answerIndex: 2,
      sport: SportType.football,
    ),
    TriviaQuestion(
      id: 'pl2',
      question: 'Bir sezonu yenilgisiz tamamlayan "Invincibles" hangi takım?',
      options: ['Manchester United', 'Chelsea', 'Arsenal', 'Liverpool'],
      answerIndex: 2,
      sport: SportType.football,
    ),
    TriviaQuestion(
      id: 'll1',
      question: 'El Clásico hangi iki takım arasında oynanır?',
      options: [
        'Real Madrid – Atletico',
        'Barcelona – Espanyol',
        'Real Madrid – Barcelona',
        'Sevilla – Betis',
      ],
      answerIndex: 2,
      sport: SportType.football,
    ),
  ];

  static const _basketball = [
    TriviaQuestion(
      id: 'nba1',
      question: 'NBA\'de tek maçta 100 sayı atan oyuncu kimdir?',
      options: ['Kobe Bryant', 'Wilt Chamberlain', 'Michael Jordan', 'Elgin Baylor'],
      answerIndex: 1,
      sport: SportType.basketball,
    ),
    TriviaQuestion(
      id: 'nba2',
      question: 'NBA\'de 3 sayı çizgisi hangi sezon getirildi?',
      options: ['1969-70', '1979-80', '1985-86', '1991-92'],
      answerIndex: 1,
      sport: SportType.basketball,
    ),
    TriviaQuestion(
      id: 'bb1',
      question: 'FIBA kurallarında bir periyot kaç dakikadır?',
      options: ['8', '10', '12', '15'],
      answerIndex: 1,
      sport: SportType.basketball,
      explanation: 'FIBA\'da 10, NBA\'de 12 dakika.',
    ),
  ];

  static const _formula1 = [
    TriviaQuestion(
      id: 'f11',
      question: 'F1 Dünya Şampiyonası ilk kez hangi yıl düzenlendi?',
      options: ['1946', '1950', '1955', '1961'],
      answerIndex: 1,
      sport: SportType.formula1,
    ),
    TriviaQuestion(
      id: 'f12',
      question: 'Monaco Grand Prix\'si nasıl bir pistte yapılır?',
      options: ['Oval pist', 'Sokak pisti', 'Kalıcı yarış pisti', 'Toprak pist'],
      answerIndex: 1,
      sport: SportType.formula1,
    ),
    TriviaQuestion(
      id: 'f13',
      question: 'Yarışın bittiğini hangi bayrak gösterir?',
      options: ['Kırmızı', 'Sarı', 'Damalı', 'Mavi'],
      answerIndex: 2,
      sport: SportType.formula1,
    ),
  ];

  static const _tennis = [
    TriviaQuestion(
      id: 't1',
      question: 'Wimbledon hangi zeminde oynanır?',
      options: ['Toprak', 'Çim', 'Sert kort', 'Halı'],
      answerIndex: 1,
      sport: SportType.tennis,
    ),
    TriviaQuestion(
      id: 't2',
      question: 'Hangi Grand Slam turnuvası toprak kortta oynanır?',
      options: ['Wimbledon', 'ABD Açık', 'Roland Garros', 'Avustralya Açık'],
      answerIndex: 2,
      sport: SportType.tennis,
    ),
    TriviaQuestion(
      id: 't3',
      question: 'Tenis\'te 40-40 eşitliğine ne denir?',
      options: ['Advantage', 'Deuce', 'Love', 'Let'],
      answerIndex: 1,
      sport: SportType.tennis,
    ),
  ];

  static const _volleyball = [
    TriviaQuestion(
      id: 'v1',
      question: 'Voleybolda bir takım sahada kaç oyuncuyla oynar?',
      options: ['5', '6', '7', '8'],
      answerIndex: 1,
      sport: SportType.volleyball,
    ),
    TriviaQuestion(
      id: 'v2',
      question: 'Yalnızca savunma yapan özel formalı oyuncuya ne denir?',
      options: ['Pasör', 'Libero', 'Smaçör', 'Orta oyuncu'],
      answerIndex: 1,
      sport: SportType.volleyball,
    ),
    TriviaQuestion(
      id: 'v3',
      question: 'Voleybolda ilk dört set kaç sayıda biter?',
      options: ['15', '21', '25', '30'],
      answerIndex: 2,
      sport: SportType.volleyball,
    ),
  ];

  static const _bySport = {
    SportType.football: _football,
    SportType.basketball: _basketball,
    SportType.formula1: _formula1,
    SportType.tennis: _tennis,
    SportType.volleyball: _volleyball,
  };

  static List<TriviaQuestion> get allQuestions =>
      [for (final list in _bySport.values) ...list];

  static List<TriviaQuestion> questionsFor(List<SportType> sports) =>
      [for (final s in sports) ...?_bySport[s]];

  // ---------------------------------------------------------------- Trivia

  static final trending = Quiz(
    id: 'ucl-nights',
    title: 'Şampiyonlar Ligi Geceleri',
    sport: SportType.football,
    difficulty: Difficulty.pro,
    starReward: 20,
    colors: const [Color(0xFF0A1A6B), Color(0xFF3B1E8C), Color(0xFF0C0C2A)],
    icon: Icons.emoji_events,
    questions: _football.sublist(0, 3),
  );

  static final heroes = [
    trending,
    Quiz(
      id: 'f1-classics',
      title: 'F1: Unutulmaz Yarışlar',
      sport: SportType.formula1,
      difficulty: Difficulty.legend,
      starReward: 25,
      colors: const [Color(0xFF7A0B0B), Color(0xFF2B0606), Color(0xFF0D0D0D)],
      icon: Icons.sports_motorsports,
      questions: _formula1,
    ),
  ];

  static final forYou = [
    Quiz(
      id: 'pl-giants',
      title: 'Premier Lig Devleri',
      sport: SportType.football,
      difficulty: Difficulty.pro,
      starReward: 15,
      colors: const [Color(0xFF1F5E2C), Color(0xFF0E2B16)],
      icon: Icons.sports_soccer,
      questions: _football.sublist(3, 5),
    ),
    Quiz(
      id: 'nba-legends',
      title: 'NBA Efsaneleri',
      sport: SportType.basketball,
      difficulty: Difficulty.legend,
      starReward: 25,
      colors: const [Color(0xFF7A3A10), Color(0xFF2A1406)],
      icon: Icons.sports_basketball,
      questions: _basketball,
    ),
    Quiz(
      id: 'laliga-history',
      title: 'La Liga Tarihi',
      sport: SportType.football,
      difficulty: Difficulty.rookie,
      starReward: 10,
      colors: const [Color(0xFF5A1030), Color(0xFF1E0610)],
      icon: Icons.history_edu,
      questions: _football.sublist(5),
    ),
    Quiz(
      id: 'grand-slam',
      title: 'Grand Slam Şampiyonları',
      sport: SportType.tennis,
      difficulty: Difficulty.rookie,
      starReward: 10,
      colors: const [Color(0xFF3F5A12), Color(0xFF151E06)],
      icon: Icons.sports_tennis,
      questions: _tennis,
    ),
    Quiz(
      id: 'file-sultans',
      title: 'Filenin Sultanları',
      sport: SportType.volleyball,
      difficulty: Difficulty.pro,
      starReward: 15,
      colors: const [Color(0xFF14406E), Color(0xFF071628)],
      icon: Icons.sports_volleyball,
      questions: _volleyball,
    ),
  ];

  // ---------------------------------------------------------------- Arena

  // Facts checked against the 2005 / 1999 / 2014 European Cup finals.
  static const _chapter1Stories = [
    StoryStage(
      id: 'ch1-s1',
      number: 1,
      title: 'İstanbul Mucizesi',
      year: '2005',
      imageIds: ['istanbul-ataturk-olympic-stadium'],
      summary: 'Devre arası 0-3 geride olan bir takım, altı dakikada maçı '
          'dengeliyor ve kupayı penaltılarla kaldırıyor. Futbolun en büyük '
          'geri dönüşlerinden biri İstanbul\'da yazıldı.',
      paragraphs: [
        '[[name:Atatürk Olimpiyat Stadı|İstanbul, 2005 Şampiyonlar Ligi finali]], '
            '[[time:25 Mayıs 2005]]. Devre arasında skor [[score:0-3|Milan ilk yarıyı '
            '3 golle kapattı]]. Tribünlerde sessizlik, soyunma odasında ise tek bir cümle: '
            '"Bir gol atarsak, her şey değişir."',
        'İkinci yarıda [[time:6 dakika|54. ile 60. dakikalar arası]] içinde gelen üç gol, '
            'futbol tarihinin [[record:en büyük geri dönüşlerinden]] birini başlattı. '
            'Skor tabelası [[score:3-3]] gösterdiğinde stadyum yerinden oynuyordu.',
        'Uzatmalarda yapılan [[record:çifte kurtarış|117. dakikada art arda iki kurtarış]] '
            've ardından gelen [[score:penaltılar|Seri 3-2 bitti]]... O gece, "imkânsız" '
            'kelimesi futbol sözlüğünden silindi.',
      ],
      branchQuestions: [
        TriviaQuestion(
          id: 'ch1-s1-q1',
          question: 'İlk yarı sonunda Milan kaç farkla öndeydi?',
          options: ['1', '2', '3', '4'],
          answerIndex: 2,
          sport: SportType.football,
          explanation: 'Devre 3-0 Milan üstünlüğüyle kapandı.',
        ),
        TriviaQuestion(
          id: 'ch1-s1-q2',
          question: 'Liverpool üç golünü kaç dakika içinde attı?',
          options: ['6', '10', '15', '20'],
          answerIndex: 0,
          sport: SportType.football,
          explanation: 'Goller 54., 56. ve 60. dakikalarda geldi.',
        ),
        TriviaQuestion(
          id: 'ch1-s1-q3',
          question: '2005 finali İstanbul\'da hangi stadyumda oynandı?',
          options: ['Şükrü Saracoğlu', 'Atatürk Olimpiyat', 'Ali Sami Yen', 'İnönü'],
          answerIndex: 1,
          sport: SportType.football,
        ),
        TriviaQuestion(
          id: 'ch1-s1-q4',
          question: 'Kupa nasıl kazanıldı?',
          options: ['Normal sürede', 'Uzatmada golle', 'Penaltılarla', 'Tekrar maçıyla'],
          answerIndex: 2,
          sport: SportType.football,
          explanation: 'Penaltı serisi 3-2 bitti.',
        ),
      ],
    ),
    StoryStage(
      id: 'ch1-s2',
      number: 2,
      title: 'Uzatmalarda Gelen Kupa',
      year: '1999',
      summary: '90 dakika bittiğinde kupanın kurdeleleri rakibin renklerine '
          'bağlanmıştı. Uzatma dakikalarındaki iki korner, finali baştan yazdı.',
      paragraphs: [
        '[[name:Camp Nou|Barselona, 1999 Şampiyonlar Ligi finali]], [[time:26 Mayıs 1999]]. '
            'Maçın [[time:6. dakikasında|Serbest vuruştan gelen gol]] gelen golle skor '
            'tabelası 90 dakika boyunca [[score:0-1]] gösterdi.',
        'Normal sürenin [[time:uzatma dakikalarında|90+1 ve 90+3]] iki kornerden iki gol '
            'çıktı. Üç dakikada yazılan [[score:2-1]] senaryosu, "maç bitmeden bitmez" '
            'sözünün [[record:en ünlü kanıtı]] oldu.',
      ],
      branchQuestions: [
        TriviaQuestion(
          id: 'ch1-s2-q1',
          question: '1999 finali hangi stadyumda oynandı?',
          options: ['Wembley', 'Camp Nou', 'San Siro', 'Bernabéu'],
          answerIndex: 1,
          sport: SportType.football,
        ),
        TriviaQuestion(
          id: 'ch1-s2-q2',
          question: 'Geri dönüşü getiren iki gol ne zaman geldi?',
          options: [
            'İlk yarıda',
            'İkinci yarının başında',
            'Normal sürenin uzatma dakikalarında',
            'Uzatma devrelerinde',
          ],
          answerIndex: 2,
          sport: SportType.football,
          explanation: 'Goller 90+1 ve 90+3. dakikalarda geldi.',
        ),
        TriviaQuestion(
          id: 'ch1-s2-q3',
          question: 'Maçın ilk golü nasıl geldi?',
          options: ['Penaltı', 'Serbest vuruş', 'Korner', 'Kendi kalesine'],
          answerIndex: 1,
          sport: SportType.football,
          explanation: '6. dakikada serbest vuruştan.',
        ),
      ],
    ),
    StoryStage(
      id: 'ch1-s3',
      number: 3,
      title: 'Kafa Vuruşu ve Tarih',
      year: '2014',
      summary: 'Lizbon\'da uzatma dakikası 93. Bir kafa vuruşu, on iki yıllık '
          'bekleyişi ve "La Décima" hayalini yeniden canlandırdı.',
      paragraphs: [
        '[[name:Estádio da Luz|Lizbon, 2014 Şampiyonlar Ligi finali]], '
            '[[time:24 Mayıs 2014]]. Madrid derbisi olarak oynanan finalde skor uzun süre '
            '[[score:0-1]] kaldı.',
        'Uzatma dakikası [[time:90+3]]. Bir korner, bir kafa vuruşu ve skor [[score:1-1]]. '
            'Uzatma devrelerinde gelen goller maçı [[score:4-1]] bitirdi; kulüp '
            '[[record:10. Avrupa kupasını|"La Décima"]] kazandı.',
      ],
      branchQuestions: [
        TriviaQuestion(
          id: 'ch1-s3-q1',
          question: '"La Décima" neyi ifade eder?',
          options: ['10. Avrupa kupası', '10. lig şampiyonluğu', '10 gollük maç', '10 maçlık seri'],
          answerIndex: 0,
          sport: SportType.football,
        ),
        TriviaQuestion(
          id: 'ch1-s3-q2',
          question: '2014 finali hangi şehirde oynandı?',
          options: ['Madrid', 'Porto', 'Lizbon', 'Milano'],
          answerIndex: 2,
          sport: SportType.football,
        ),
        TriviaQuestion(
          id: 'ch1-s3-q3',
          question: 'Eşitlik golü hangi dakikada geldi?',
          options: ['85', '88', '90+3', '120'],
          answerIndex: 2,
          sport: SportType.football,
        ),
        TriviaQuestion(
          id: 'ch1-s3-q4',
          question: 'Final kaç kaç bitti?',
          options: ['2-1', '3-1', '4-1', '1-1 (pen.)'],
          answerIndex: 2,
          sport: SportType.football,
        ),
      ],
    ),
  ];

  // (number, season, title, sports, story titles)
  static const _plan = <(int, int, String, List<SportType>, List<String>)>[
    (2, 1, 'Son Saniye', [SportType.basketball], ['Son Saniye Basketi', '100 Sayılık Gece', '3-1\'den Dönüş']),
    (3, 1, 'Pistin Efsaneleri', [SportType.formula1], ['İlk Şampiyona', 'Yağmurda Zafer', 'Son Turda Şampiyon']),
    (4, 1, 'Uzun Maçlar', [SportType.tennis], ['Karanlıkta Final', '11 Saatlik Maç', 'Maç Puanından Dönüş']),
    (5, 1, 'Filenin Sultanları', [SportType.volleyball], ['Avrupa Zirvesi', 'Olimpiyat Yolu', 'Rekor Seri']),
    (6, 2, 'Türk Futbolunun Zirveleri', [SportType.football], ['Kopenhag Gecesi', 'Dünya Üçüncüsü', 'EURO 2008 Geri Dönüşleri']),
    (7, 2, '12 Dev Adam', [SportType.basketball], ['EuroBasket 2001', 'Ev Sahibi Finalde', 'Avrupa Kupaları']),
    (8, 2, 'Büyük Rekabetler', [SportType.formula1], ['Takım Arkadaşı Düellosu', 'Tek Puanla Şampiyon', 'İstanbul Park']),
    (9, 2, 'Grand Slam Rekorları', [SportType.tennis], ['Takvim Yılı Grand Slam', 'Toprağın Kralı', 'En Genç Şampiyon']),
    (10, 2, 'Dünya Kupası Anları', [SportType.football], ['İlk Dünya Kupası', '1970 Finali', 'Uzatma Golleri']),
    (11, 3, 'Hanedanlar', [SportType.basketball], ['Sekiz Üst Üste', 'Üçlük Devrimi', '73 Galibiyet']),
    (12, 3, 'Altın Nesil', [SportType.volleyball], ['İlk Büyük Madalya', 'Milletler Ligi', 'Kulüp Zirvesi']),
    (13, 3, 'Rekorlar', [SportType.formula1], ['En Çok Galibiyet', 'En Genç Kazanan', 'Pole Rekorları']),
    (14, 3, 'Yenilmezler', [SportType.football], ['Yenilgisiz Sezon', 'Üç Kupalı Sezon', 'Bitmeyen Seri']),
    (15, 3, 'Olimpiyat Anları', [SportType.football, SportType.basketball, SportType.tennis, SportType.volleyball],
        ['Olimpiyat Altını', 'Rüya Takım', 'Altın Smaç']),
  ];

  static final List<Chapter> chapters = [
    Chapter(
      id: 'ch1',
      number: 1,
      season: 1,
      title: 'Efsane Geceler',
      sports: const [SportType.football],
      stages: _chapter1Stories,
      bonus: [_football[2], _football[3]],
      finalQuestions: _football.sublist(0, 3),
    ),
    for (final (n, season, title, sports, stories) in _plan)
      Chapter(
        id: 'ch$n',
        number: n,
        season: season,
        title: title,
        sports: sports,
        stages: [
          for (var i = 0; i < stories.length; i++)
            StoryStage(
              id: 'ch$n-s${i + 1}',
              number: i + 1,
              title: stories[i],
              year: '—',
              isPlaceholder: true,
              summary: 'Bu hikayenin özeti içerik üretiminde (Faz 1) yazılacak.',
              paragraphs: const [
                'Bu hikaye içerik üretimi aşamasında (Faz 1) yazılacak. '
                    'Format: kısa özet, 120–180 kelimelik vurgulu metin, '
                    '[[record:2–3 gerçek fotoğraf]] ve 3–4 dallanan soru.',
              ],
              branchQuestions: questionsFor(sports).skip(i).take(3).toList(),
            ),
        ],
        bonus: questionsFor(sports).take(2).toList(),
        finalQuestions: questionsFor(sports).take(6).toList(),
      ),
  ];

  static int get seasonCount => chapters.map((c) => c.season).reduce((a, b) => a > b ? a : b);
}
