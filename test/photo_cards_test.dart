import 'package:agon/data/analysis_models.dart';
import 'package:agon/data/content.dart';
import 'package:agon/core/widgets/credited_photo.dart';
import 'package:agon/data/image_credits.dart';
import 'package:agon/l10n/app_localizations.dart';
import 'package:agon/features/analysis/sport_moves_screen.dart';
import 'package:agon/main.dart';
import 'package:agon/state/settings_state.dart';
import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations;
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

  // The credit chip must stay inside a narrow photo (the solved-case card is ~170 pt wide).
  for (final width in [170.0, 360.0]) {
    testWidgets('credit chip fits a $width pt photo', (tester) async {
      final src = ImageCredits.byId('mystery-interview')!;
      final credit = ImageCredit(
        id: src.id,
        title: src.title,
        author: 'Edwin Martinez from The Bronx, New York, United States of America',
        license: 'CC BY 2.0',
        licenseUrl: src.licenseUrl,
        sourceUrl: src.sourceUrl,
        width: src.width,
        height: src.height,
        variants: src.variants,
        preview: src.preview,
      );
      await tester.pumpWidget(MaterialApp(
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        home: Center(
          child: SizedBox(width: width, child: CreditedPhoto(credit: credit, height: 210)),
        ),
      ));
      await tester.pump();
      expect(tester.takeException(), isNull);
      final photo = tester.getRect(find.byType(CreditedPhoto));
      final chip = tester.getRect(find.byIcon(Icons.info_outline).hitTestable());
      final label = tester.getRect(find.descendant(of: find.byType(CreditedPhoto), matching: find.byType(Text)));
      expect(photo.contains(chip.topLeft) && photo.contains(label.topLeft), isTrue);
      expect(label.left, greaterThanOrEqualTo(photo.left + 8));
      expect(label.right, lessThanOrEqualTo(photo.right - 8));
    });
  }
}

