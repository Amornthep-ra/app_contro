import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pb_controller/features/home/widgets/robot_scan_illustration.dart';

/// Home's robot: it searches while the app scans, plays while it waits,
/// and stands still when Bluetooth is off or motion is turned off.
void main() {
  Future<void> show(
    WidgetTester tester,
    RobotScanMood mood, {
    required bool animate,
  }) => tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: RobotScanIllustration(
          mood: mood,
          animate: animate,
          anticPause: const Duration(milliseconds: 300),
        ),
      ),
    ),
  );

  RobotScanPainter painterOf(WidgetTester tester) =>
      tester
              .widget<CustomPaint>(
                find.descendant(
                  of: find.byType(RobotScanIllustration),
                  matching: find.byType(CustomPaint),
                ),
              )
              .painter!
          as RobotScanPainter;

  testWidgets('searching with motion on keeps animating', (tester) async {
    await show(tester, RobotScanMood.searching, animate: true);
    await tester.pump(const Duration(milliseconds: 300));

    expect(tester.binding.transientCallbackCount, greaterThan(0));
    expect(painterOf(tester).phase, isNotNull);
    expect(painterOf(tester).antic, isNull);
  });

  for (final mood in [RobotScanMood.idle, RobotScanMood.connected]) {
    testWidgets('${mood.name} with motion on breathes and plays', (
      tester,
    ) async {
      await show(tester, mood, animate: true);
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.binding.transientCallbackCount, greaterThan(0));
      expect(painterOf(tester).breath, isNotNull);

      // After the pause an antic starts, then the next ones follow.
      final seen = <RobotAntic>{};
      for (var i = 0; i < 200; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        final antic = painterOf(tester).antic;
        if (antic != null) seen.add(antic);
      }
      expect(seen.length, greaterThanOrEqualTo(4));
    });
  }

  testWidgets('leaving play for Bluetooth off stops every motion', (
    tester,
  ) async {
    await show(tester, RobotScanMood.idle, animate: true);
    await tester.pump(const Duration(milliseconds: 600));

    await show(tester, RobotScanMood.unavailable, animate: true);
    await tester.pumpAndSettle();
    expect(tester.binding.transientCallbackCount, 0);
    expect(painterOf(tester).antic, isNull);
    expect(painterOf(tester).breath, isNull);

    // No antic comes back later either.
    await tester.pump(const Duration(seconds: 3));
    expect(tester.binding.transientCallbackCount, 0);
  });

  for (final mood in RobotScanMood.values) {
    testWidgets('${mood.name} with motion off is still', (tester) async {
      await show(tester, mood, animate: false);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 2));

      expect(tester.binding.transientCallbackCount, 0);
    });
  }

  test('every antic is in the play order, never twice in a row', () {
    expect(
      RobotScanIllustration.anticOrder.toSet(),
      RobotAntic.values.toSet(),
      reason: 'every antic is played',
    );
    for (var i = 1; i < RobotScanIllustration.anticOrder.length; i++) {
      expect(
        RobotScanIllustration.anticOrder[i],
        isNot(RobotScanIllustration.anticOrder[i - 1]),
        reason: 'never the same antic twice in a row',
      );
    }
  });

  test('the painter repaints when anything it draws changes', () {
    const still = RobotScanPainter(mood: RobotScanMood.idle);
    expect(
      still.shouldRepaint(const RobotScanPainter(mood: RobotScanMood.idle)),
      isFalse,
    );
    for (final other in const [
      RobotScanPainter(mood: RobotScanMood.searching),
      RobotScanPainter(mood: RobotScanMood.idle, phase: .1),
      RobotScanPainter(mood: RobotScanMood.idle, antic: RobotAntic.hop),
      RobotScanPainter(mood: RobotScanMood.idle, breath: .4),
    ]) {
      expect(other.shouldRepaint(still), isTrue);
    }
  });
}
