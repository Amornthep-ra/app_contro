import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pb_controller/features/splash/power_on_splash.dart';

/// A 1x1 PNG stands in for the artwork.
final _pixel = MemoryImage(
  base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
  ),
);

/// The startup animation plays once and hands over to Home; a tap or
/// reduced motion skips it.
void main() {
  Future<void> openSplash(
    WidgetTester tester, {
    ImageProvider? artwork,
    bool reduceMotion = false,
  }) async {
    final image = artwork ?? _pixel;
    if (artwork == null) {
      await tester.runAsync(
        () => precacheImage(image, tester.binding.rootElement!),
      );
    }
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(disableAnimations: reduceMotion),
          child: child!,
        ),
        home: PowerOnSplash(
          artwork: image,
          nextRoute: () =>
              fadeToPage(const Scaffold(body: Text('Home')), name: '/'),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('plays for 2.6 s, then fades into Home', (tester) async {
    await openSplash(tester);
    expect(
      find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is PowerOnPainter,
      ),
      findsOneWidget,
    );

    await tester.pump(const Duration(milliseconds: 2000));
    expect(find.text('Home'), findsNothing);

    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump(const Duration(milliseconds: 400));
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

  testWidgets('artwork that cannot load does not hold up the app', (
    tester,
  ) async {
    await openSplash(tester, artwork: const AssetImage('missing.png'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Home'), findsOneWidget);
  });
}
