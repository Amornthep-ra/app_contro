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

  testWidgets('plays for 2.2 s, then fades into Home', (tester) async {
    await openSplash(tester);
    expect(
      find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is PowerOnPainter,
      ),
      findsOneWidget,
    );

    await tester.pump(const Duration(milliseconds: 1900));
    expect(find.text('Home'), findsNothing);

    await tester.pump(const Duration(milliseconds: 400));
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
    expect(start.seedRadius, 0);
    expect(start.pTrim, 0);
    expect(start.pFill, 0);
    expect(start.wordEdge, 910);

    // The strokes draw both letters, then the fills take over.
    expect(PowerOnScene.at(.85).pTrim, closeTo(1, 1e-6));
    expect(PowerOnScene.at(1.02).bTrim, closeTo(1, 1e-6));
    expect(PowerOnScene.at(1.08).bFill, closeTo(1, 1e-6));

    // The D-pad cuts open north, east, south, west.
    final cuts = PowerOnScene.at(.80).cuts;
    expect(cuts[0], greaterThan(cuts[1]));
    expect(cuts[1], greaterThan(cuts[2]));
    expect(cuts[2], greaterThan(cuts[3]));

    // The press peaks at 1.27 s.
    final pressed = PowerOnScene.at(1.27);
    expect(pressed.padScale, closeTo(.975, 1e-6));
    expect(pressed.eastInset, closeTo(7, 1e-6));

    // From 1.88 s every frame is the final one.
    for (final t in [1.88, 2.0, 2.2]) {
      final s = PowerOnScene.at(t);
      expect(s.settled, isTrue);
      expect(s.seedRadius, closeTo(0, 1e-6));
      expect(s.wordOpacity, closeTo(1, 1e-6));
      expect(s.wordEdge, closeTo(720, 1e-6));
      expect(s.tracking, closeTo(0, 1e-6));
    }
  });
}
