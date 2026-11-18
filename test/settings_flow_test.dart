import 'package:agon/features/arena/arena_settings_sheet.dart';
import 'package:agon/features/guess/guess_settings_sheet.dart';
import 'package:agon/main.dart';
import 'package:agon/state/settings_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

Future<void> _pumpApp(WidgetTester tester, {Map<String, Object> prefs = const {}}) async {
  SharedPreferences.setMockInitialValues({'settings.locale': 'tr', ...prefs});
  final p = await SharedPreferences.getInstance();
  tester.view.physicalSize = const Size(1206, 2622);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [sharedPrefsProvider.overrideWithValue(p)],
    child: const AgonApp(),
  ));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadBundledContent);
  testWidgets('Arena settings opens from the tune button', (tester) async {
    await _pumpApp(tester);
    await tester.tap(find.bySemanticsLabel('Arena Ayarları'));
    await tester.pumpAndSettle();
    expect(find.byType(ArenaSettingsSheet), findsOneWidget);
  });

  testWidgets('Arena hides chapters of removed sports', (tester) async {
    await _pumpApp(tester, prefs: {'settings.arenaSports': ['tennis']});
    // Only tennis chapters (4, 9) remain; the first visible one is current.
    expect(find.text('Uzun Maçlar'), findsOneWidget);
    expect(find.text('Efsane Geceler'), findsNothing);
  });

  testWidgets('Guess settings opens on the Guess tab', (tester) async {
    await _pumpApp(tester);
    await tester.tap(find.text('Tahmin'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Tahmin Ayarları'));
    await tester.pumpAndSettle();
    expect(find.byType(GuessSettingsSheet), findsOneWidget);
  });

  testWidgets('Language switch to German relabels tabs', (tester) async {
    await _pumpApp(tester, prefs: {'settings.locale': 'de'});
    expect(find.text('Raten'), findsOneWidget);
    expect(find.text('Profil'), findsOneWidget);
  });
}
