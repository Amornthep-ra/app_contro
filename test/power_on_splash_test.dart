import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pb_controller/features/splash/power_on_splash.dart';

/// The startup animation plays once and hands over to Home; a tap or
/// reduced motion skips it.
void main() {
  Future<void> openSplash(
    WidgetTester tester, {
    bool reduceMotion = false,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(disableAnimations: reduceMotion),
          child: child!,
        ),
        home: PowerOnSplash(
          nextRoute: () =>
              fadeToPage(const Scaffold(body: Text('Home')), name: '/'),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('plays for 2 s, then fades into Home', (tester) async {
    await openSplash(tester);
    expect(
      find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is PowerOnPainter,
      ),
      findsOneWidget,
    );

    await tester.pump(const Duration(milliseconds: 1600));
    expect(find.text('Home'), findsNothing);

    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();
    expect(find.text('Home'), findsOneWidget);
    expect(find.byType(PowerOnSplash), findsNothing);
  });

  testWidgets('a tap skips to Home', (tester) async {
    await openSplash(tester);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.byType(PowerOnSplash));
    await tester.pumpAndSettle();

    expect(find.text('Home'), findsOneWidget);
  });

  testWidgets('with reduced motion it goes straight to Home', (tester) async {
    await openSplash(tester, reduceMotion: true);
    await tester.pumpAndSettle();

    expect(find.text('Home'), findsOneWidget);
  });

  test('the scene follows the timeline and ends still', () {
    final start = PowerOnScene.at(0);
    expect(start.pbOpacity, 0);
    expect(start.wordOpacity, 0);

    // The D-pad is pressed at 0.99 s and back by 1.17 s.
    expect(PowerOnScene.at(.99).padScale, closeTo(.975, 1e-6));
    expect(PowerOnScene.at(1.17).padScale, closeTo(1, 1e-6));

    // From 1.65 s every frame is the final one.
    for (final t in [1.65, 1.8, 2.0]) {
      final s = PowerOnScene.at(t);
      expect(s.pbOpacity, closeTo(1, 1e-6));
      expect(s.wordOpacity, closeTo(1, 1e-6));
      expect(s.pbScale, closeTo(1, 1e-6));
      expect(s.tracking, closeTo(0, 1e-6));
      expect(s.sweepAlpha, closeTo(0, 1e-6));
    }
  });
}
