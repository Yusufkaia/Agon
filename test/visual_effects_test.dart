import 'package:agon/core/widgets/app_toast.dart';
import 'package:agon/core/widgets/celebration.dart';
import 'package:agon/core/widgets/shimmer_effect.dart';
import 'package:agon/core/widgets/spring_button.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('AppToast renders and shows banner overlay', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => AppToast.show(context, 'Test Toast'),
              child: const Text('Show'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Show'));
    await tester.pump();
    expect(find.text('Test Toast'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('AppHud renders center tile overlay', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => AppHud.show(
                context,
                icon: Icons.check,
                label: 'Kaydedildi',
              ),
              child: const Text('Show HUD'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Show HUD'));
    await tester.pump();
    expect(find.text('Kaydedildi'), findsOneWidget);
    expect(find.byIcon(Icons.check), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('SpringButton squishes and triggers onTap', (tester) async {
    var tapped = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SpringButton(
              onTap: () => tapped = true,
              child: const Text('Tap Me'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Tap Me'));
    await tester.pumpAndSettle();
    expect(tapped, isTrue);
  });

  testWidgets('ShimmerGlow and PulsingGlow wrap children cleanly', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: PulsingGlow(
            child: ShimmerGlow(
              child: Text('Glowing'),
            ),
          ),
        ),
      ),
    );

    expect(find.text('Glowing'), findsOneWidget);
  });

  testWidgets('SunburstRays and ShockwaveRing render cleanly', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ShockwaveRing(
            active: true,
            child: SunburstRays(size: 200),
          ),
        ),
      ),
    );

    expect(find.byType(SunburstRays), findsOneWidget);
    expect(find.byType(ShockwaveRing), findsOneWidget);
  });
}
