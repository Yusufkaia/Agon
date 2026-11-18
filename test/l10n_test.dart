import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _arb(String lang) =>
    jsonDecode(File('lib/l10n/app_$lang.arb').readAsStringSync()) as Map<String, dynamic>;

Set<String> _keys(Map<String, dynamic> m) => {for (final k in m.keys) if (!k.startsWith('@')) k};

void main() {
  test('TR, EN and DE have exactly the same strings', () {
    final tr = _keys(_arb('tr'));
    for (final lang in ['en', 'de']) {
      final other = _keys(_arb(lang));
      expect(tr.difference(other), isEmpty, reason: 'missing in $lang');
      expect(other.difference(tr), isEmpty, reason: 'extra in $lang');
    }
  });

  test('placeholders match across languages', () {
    final tr = _arb('tr');
    final ph = RegExp(r'\{(\w+)\}');
    for (final lang in ['en', 'de']) {
      final other = _arb(lang);
      for (final k in _keys(tr)) {
        if (k == '@@locale') continue;
        final a = ph.allMatches(tr[k] as String).map((m) => m[1]).toSet();
        final b = ph.allMatches(other[k] as String).map((m) => m[1]).toSet();
        expect(b, a, reason: '$lang.$k placeholders');
      }
    }
  });
}
