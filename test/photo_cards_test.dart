import 'package:agon/data/analysis_models.dart';
import 'package:agon/data/content.dart';
import 'package:agon/data/image_credits.dart';
import 'package:agon/features/analysis/sport_moves_screen.dart';
import 'package:agon/main.dart';
import 'package:agon/state/settings_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

void main() {
  setUpAll(loadBundledContent);

  test('every pack, move and sport card has a credited photo', () {
    for (final q in [...Content.heroes, ...Content.forYou]) {
      expect(ImageCredits.byId(q.imageId), isNotNull, reason: 'pack ${q.id} → ${q.imageId}');
    }
    for (final s in AnalysisCatalog.skills) {
      expect(ImageCredits.byId(s.imageId), isNotNull, reason: 'move ${s.id} → ${s.imageId}');
    }
    for (final s in AnalysisCatalog.sports) {
      expect(ImageCredits.byId(AnalysisCatalog.sportPhoto(s)), isNotNull, reason: 'sport $s');
    }
    final mystery = ImageCredits.byId('mystery-interview');
    expect(mystery, isNotNull);
    expect(mystery!.modified, isTrue, reason: 'faces are cropped out (tool/ui_photos.py CROPS)');
  });

  // Small phone (iPhone SE, 320 × 568 pt) and a large text setting: no card may overflow.
  for (final (label, size, scale) in [
    ('iPhone SE', const Size(960, 1704), 1.0),
    ('large text', const Size(1179, 2556), 1.35),
  ]) {
    testWidgets('photo cards never overflow — $label', (tester) async {
      SharedPreferences.setMockInitialValues({'settings.locale': 'de'}); // longest labels
      final p = await SharedPreferences.getInstance();
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 3;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(ProviderScope(
        overrides: [sharedPrefsProvider.overrideWithValue(p)],
        child: const AgonApp(),
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Quiz').last); // Trivia tab (DE)
      await tester.pumpAndSettle();
      await tester.tap(find.text('KI-Analyse').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Fußball').last);
      await tester.pumpAndSettle();
      expect(find.byType(SportMovesScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
