import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pb_controller/features/home/widgets/robot_scan_illustration.dart';

/// Home's robot moves only while searching, and only when motion is on.
void main() {
  Future<void> show(
    WidgetTester tester,
    RobotScanMood mood, {
    required bool animate,
  }) => tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: RobotScanIllustration(mood: mood, animate: animate),
      ),
    ),
  );

  testWidgets('searching with motion on keeps animating', (tester) async {
    await show(tester, RobotScanMood.searching, animate: true);
    await tester.pump(const Duration(milliseconds: 300));

    expect(tester.binding.hasScheduledFrame, isTrue);
    expect(tester.binding.transientCallbackCount, greaterThan(0));

    // Leaving the search stops it.
    await show(tester, RobotScanMood.connected, animate: true);
    await tester.pump();
    expect(tester.binding.transientCallbackCount, 0);
  });

  for (final mood in RobotScanMood.values) {
    testWidgets('${mood.name} with motion off is still', (tester) async {
      await show(tester, mood, animate: false);
      await tester.pumpAndSettle();

      expect(tester.binding.transientCallbackCount, 0);
    });
  }

  for (final mood in [
    RobotScanMood.idle,
    RobotScanMood.connected,
    RobotScanMood.unavailable,
  ]) {
    testWidgets('${mood.name} is still even with motion on', (tester) async {
      await show(tester, mood, animate: true);
      await tester.pumpAndSettle();

      expect(tester.binding.transientCallbackCount, 0);
    });
  }

  test('the painter repaints only when its mood or phase changes', () {
    const still = RobotScanPainter(mood: RobotScanMood.idle);
    expect(
      still.shouldRepaint(const RobotScanPainter(mood: RobotScanMood.idle)),
      isFalse,
    );
    expect(
      still.shouldRepaint(
        const RobotScanPainter(mood: RobotScanMood.searching),
      ),
      isTrue,
    );
    expect(
      const RobotScanPainter(
        mood: RobotScanMood.searching,
        phase: .2,
      ).shouldRepaint(
        const RobotScanPainter(mood: RobotScanMood.searching, phase: .1),
      ),
      isTrue,
    );
  });
}
