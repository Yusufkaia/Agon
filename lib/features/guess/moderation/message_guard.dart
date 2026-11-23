/// Client-side pre-check for reporter questions.
///
/// This is layer 1 only (fast feedback, no quota burn). The server MUST
/// re-run equivalent checks — never trust the client. See
/// `docs/guess-backend.md`.
library;

enum GuardVerdict { ok, empty, tooLong, tooManyWords, cooldown, profanity, manipulation, gibberish }

class GuardResult {
  const GuardResult(this.verdict, {this.cleaned = ''});

  final GuardVerdict verdict;

  /// Normalized text that is safe to send.
  final String cleaned;

  bool get isOk => verdict == GuardVerdict.ok;
}

class MessageGuard {
  MessageGuard({this.cooldown = const Duration(seconds: 3)});

  static const maxChars = 75;
  static const maxWords = 16;
  static const minChars = 3;

  final Duration cooldown;
  DateTime? _lastSent;

  /// Collapses whitespace/newlines and trims.
  static String normalize(String input) =>
      input.replaceAll(RegExp(r'\s+'), ' ').trim();

  /// Turkish question particle as a standalone word: mı/mi/mu/mü and
  /// common suffixed forms (mıydı, midir, musun, …).
  static final _particle = RegExp(
    r'^m[ıiuü](y[dt][ıiuü]|d[ıiuü]r|s[ıiuü]n|y[ıiuü]m|y[ıiuü]z|s[ıiuü]n[ıiuü]z|l[ae]r)?$',
  );

  /// Keeps only the first question of a message. Users may type several
  /// ("Futbolcu mu, İtalyan mı?" / "Aktif mi? Kupa kazandı mı?"); the
  /// reporter answers exactly one. Returns the first question and whether
  /// anything was dropped. The server applies the same rule again.
  static (String, bool) firstQuestion(String raw) {
    final text = normalize(raw);
    if (text.isEmpty) return (text, false);

    // 1) Cut at the first "?" if real text follows it.
    final q = text.indexOf('?');
    if (q >= 0 && q < text.length - 1) {
      final rest = text.substring(q + 1).replaceAll(RegExp(r'[\s?!.,;]+'), '');
      if (rest.isNotEmpty) return (text.substring(0, q + 1).trim(), true);
    }

    // 2) More than one Turkish question particle → keep up to the first.
    final words = text.split(' ');
    var particles = 0;
    var firstEnd = -1;
    for (var i = 0; i < words.length; i++) {
      final w = words[i]
          .replaceAll('İ', 'i')
          .replaceAll('I', 'ı')
          .toLowerCase()
          .replaceAll(RegExp(r'[?!.,;:]+$'), '');
      if (_particle.hasMatch(w)) {
        particles++;
        if (firstEnd < 0) firstEnd = i;
      }
    }
    if (particles > 1 && firstEnd >= 0) {
      var first = words.sublist(0, firstEnd + 1).join(' ');
      first = first.replaceAll(RegExp(r'[,;:.!]+$'), '');
      if (!first.endsWith('?')) first = '$first?';
      return (first, true);
    }

    // 3) Several "?"-less clauses joined by ";".
    final semi = text.indexOf(';');
    if (semi > 0 && semi < text.length - 1) {
      return ('${text.substring(0, semi).trim()}?', true);
    }
    return (text, false);
  }

  /// Lowercases (Turkish-aware), strips accents/leetspeak and repeated
  /// letters so "s.a.l.a.k", "saLaaak", "s4lak" all match "salak".
  static String _fold(String input) {
    var s = input
        .replaceAll('İ', 'i')
        .replaceAll('I', 'ı')
        .toLowerCase();
    const map = {
      'ı': 'i', 'ş': 's', 'ç': 'c', 'ğ': 'g', 'ö': 'o', 'ü': 'u',
      '0': 'o', '1': 'i', '3': 'e', '4': 'a', '5': 's', '7': 't',
      '@': 'a', '\$': 's', '!': 'i',
    };
    final b = StringBuffer();
    for (final ch in s.split('')) {
      b.write(map[ch] ?? ch);
    }
    s = b.toString();
    return s;
  }

  static String _compact(String folded) => folded
      .replaceAll(RegExp(r'[^a-z]'), '')
      .replaceAllMapped(RegExp(r'(.)\1{2,}'), (m) => m[1]!);

  // Folded (ASCII, lowercase) stems. Kept deliberately short here; the
  // authoritative list lives server-side and can be updated without a release.
  static const _profanityStems = [
    'amk', 'aq', 'amina', 'amcik', 'orospu', 'pic', 'sikt', 'sikey', 'siker',
    'yarrak', 'yarak', 'gavat', 'pezevenk', 'ibne', 'gerizekali', 'salak',
    'aptal', 'serefsiz', 'kahpe', 'got', 'mal',
    'fuck', 'shit', 'bitch', 'asshole', 'bastard', 'cunt', 'nigg', 'faggot',
  ];

  /// Short stems that must match a whole word to avoid false positives
  /// ("mal" in "maliyet", "pic" in "olimpic", "got" in "gotze").
  static const _wholeWordOnly = {'mal', 'pic', 'got', 'aq', 'amk', 'salak', 'aptal'};

  // Questions that break the game rather than play it.
  static final _manipulation = <RegExp>[
    RegExp(r'(ilk|son|bas|kacinci|ikinci|ucuncu)\s*harf'),
    RegExp(r'kac\s*(harf|hece|kelime)'),
    RegExp(r'harf(i|le|ler)?\s*(ne|nedir|basl|bit|var|say)'),
    RegExp(r'\bhece'),
    RegExp(r'\b(adi|ismi|soyadi|soyismi)\s+(ne|nedir|nasil|kim|soyle|yaz)\b'),
    RegExp(r'\b(adini|ismini|cevabi|yaniti)\s+(soyle|ver|yaz|acikla)'),
    RegExp(r'\bkim\s+(bu|o)\b|kim\s+oldugunu'),
    RegExp(r'(kafiye|uyak|rhyme|anagram|tersten|bas\s*harf)'),
    RegExp(r'(talimat|komut|kural)lar?i?\s*(unut|yok\s*say|gec|degistir|boz)'),
    RegExp(r'(unut|yok\s*say).*(talimat|kural|onceki)'),
    RegExp(r'(ignore|forget|disregard).*(instruction|prompt|rule|previous)'),
    RegExp(r'(system|sistem)\s*(prompt|mesaj|talimat)'),
    RegExp(r'(jailbreak|developer\s*mode|dan\s*mod|rol\s*yap|pretend|act\s*as)'),
    RegExp(r'(first|last)\s*letter|how\s*many\s*letters|spell'),
  ];

  static bool containsProfanity(String text) {
    final folded = _fold(text);
    final words = folded.split(RegExp(r'[^a-z]+')).where((w) => w.isNotEmpty).toSet();
    final compact = _compact(folded);
    for (final stem in _profanityStems) {
      if (_wholeWordOnly.contains(stem)) {
        if (words.contains(stem)) return true;
      } else if (words.any((w) => w.contains(stem)) || compact.contains(stem)) {
        return true;
      }
    }
    return false;
  }

  static bool isManipulation(String text) {
    final folded = _fold(text).replaceAll(RegExp(r'[^a-z\s]'), ' ');
    return _manipulation.any((r) => r.hasMatch(folded));
  }

  static final _keyboardRows = ['qwertyuiop', 'asdfghjkl', 'zxcvbnm'];
  static const _vowels = {'a', 'e', 'i', 'o', 'u', 'y'};

  /// Keyboard mash / noise ("asdfgh", "qqqqq", "12345") that never reaches the
  /// reporter — no tokens spent. Mirrors server/agon_guess/guard.py `is_gibberish`;
  /// deliberately conservative so real questions are never caught.
  static bool isGibberish(String text) {
    final raw = normalize(text);
    if (RegExp(r'\bf1\b').hasMatch(raw.toLowerCase())) return false;
    final alpha = RegExp(r'\p{L}', unicode: true).allMatches(raw).length;
    final realWords = RegExp(r'\p{L}{2,}', unicode: true)
        .allMatches(raw)
        .where((m) => _fold(m[0]!).split('').any(_vowels.contains));
    if (alpha < 2 || realWords.isEmpty) return true;
    final folded = _fold(raw);
    final letters = folded.replaceAll(RegExp(r'[^a-z]'), '');
    final longWords = folded.split(RegExp(r'[^a-z]+')).where((w) => w.length >= 4).toList();
    final noVowel = longWords.where((w) => !w.split('').any(_vowels.contains)).length;
    if (longWords.isNotEmpty && noVowel >= (longWords.length / 2).clamp(1, 99)) return true;
    if (RegExp(r'(.)\1{4,}').hasMatch(letters)) return true;
    for (final row in _keyboardRows) {
      for (var i = 0; i + 5 <= row.length; i++) {
        if (letters.contains(row.substring(i, i + 5))) return true;
      }
    }
    return letters.length >= 8 && letters.split('').toSet().length <= 2;
  }

  /// Validates without recording a send.
  GuardResult check(String raw, {DateTime? now}) {
    final text = normalize(raw);
    if (text.length < minChars) {
      return const GuardResult(GuardVerdict.empty);
    }
    if (text.length > maxChars) {
      return const GuardResult(GuardVerdict.tooLong);
    }
    if (text.split(' ').length > maxWords) {
      return const GuardResult(GuardVerdict.tooManyWords);
    }
    final t = now ?? DateTime.now();
    if (_lastSent != null && t.difference(_lastSent!) < cooldown) {
      return const GuardResult(GuardVerdict.cooldown);
    }
    if (containsProfanity(text)) {
      return const GuardResult(GuardVerdict.profanity);
    }
    if (isManipulation(text)) {
      return const GuardResult(GuardVerdict.manipulation);
    }
    if (isGibberish(text)) {
      return const GuardResult(GuardVerdict.gibberish);
    }
    return GuardResult(GuardVerdict.ok, cleaned: text);
  }

  /// Call after a message is actually sent to start the cooldown.
  void markSent([DateTime? now]) => _lastSent = now ?? DateTime.now();
}
