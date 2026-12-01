// Joystick idle keepalive: while Start is on and nothing is touched, the
// page re-sends the zero frame every 150 ms (kMinIdleMs), so the board's
// 400 ms watchdog (docs/PB_CONTROL_PROTOCOL_V2.md) never drops the
// session. Ported from PR #2 (8e455c0) onto main's own keepalive.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pb_controller/core/ble/ble_manager.dart';
import 'package:pb_controller/core/ble/control_timing.dart';
import 'package:pb_controller/core/ble/joystick_packet.dart';
import 'package:pb_controller/core/utils/orientation_utils.dart';
import 'package:pb_controller/core/widgets/gamepad_appbar_controls.dart';
import 'package:pb_controller/features/joystick/joystick/presentation/joystick.dart';
import 'package:shared_preferences/shared_preferences.dart';

typedef _Frame = (int ms, JoystickPacket packet, Set<int> buttons);

void main() {
  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('vibration'), (
          call,
        ) async {
          return call.method == 'hasVibrator' ? true : null;
        });
    SharedPreferences.setMockInitialValues({});
    OrientationUtils.resetForTesting();
    BleManager.instance.setTrafficMode(BleTrafficMode.textCommand);
  });
  tearDown(() => ControlClock.debugNowMs = null);

  test('the control clock only moves forward', () async {
    final a = ControlClock.nowMs();
    await Future<void>.delayed(const Duration(milliseconds: 5));
    final b = ControlClock.nowMs();
    expect(b, greaterThanOrEqualTo(a));
    // "Never sent" (0) always reads as long ago.
    expect(a - 0, greaterThan(kMinIdleMs));
  });

  /// Opens the Joystick page with a Start that claims control at once and
  /// records when each control frame is sent. Time is the test's fake
  /// clock, which moves with pump().
  Future<List<_Frame>> openPage(WidgetTester tester) async {
    tester.view.physicalSize = const Size(914, 411);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    int now() => tester.binding.clock.now().millisecondsSinceEpoch;
    ControlClock.debugNowMs = now;
    final frames = <_Frame>[];
    await tester.pumpWidget(
      MaterialApp(
        home: JoystickPage(
          acquireControl: () async => BleManager.instance.claimTrafficMode(
            BleTrafficMode.controlBinary,
          ),
          sendControlPacket: (packet, buttons, force) =>
              frames.add((now(), packet, buttons)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return frames;
  }

  Future<void> closePage(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  }

  bool isZero(_Frame frame) {
    final (_, p, buttons) = frame;
    return p.lx == 0 && p.ly == 0 && p.rx == 0 && p.ry == 0 && buttons.isEmpty;
  }

  Future<void> wait(WidgetTester tester, int ms) async {
    for (var t = 0; t < ms; t += 25) {
      await tester.pump(const Duration(milliseconds: 25));
    }
  }

  testWidgets('after Start, an untouched Joystick keeps sending the zero '
      'frame every 150 ms', (tester) async {
    final frames = await openPage(tester);

    await wait(tester, 1000);
    expect(frames, isEmpty, reason: 'nothing before Start');

    await tester.tap(find.byType(GamepadStartStopControlButton));
    await tester.pump();
    final startedAt = tester.binding.clock.now().millisecondsSinceEpoch;
    await wait(tester, 1000);
    final end = tester.binding.clock.now().millisecondsSinceEpoch;

    expect(frames, isNotEmpty);
    expect(frames.every(isZero), isTrue);
    // About one every 150 ms over 1 s.
    expect(frames.length, greaterThanOrEqualTo(6));
    var previous = startedAt;
    for (final (ms, _, _) in frames) {
      // One 25 ms tick of slack on top of the 150 ms interval.
      expect(ms - previous, lessThanOrEqualTo(kMinIdleMs + 25));
      previous = ms;
    }
    expect(end - previous, lessThan(kControlWatchdogMs));
    await closePage(tester);
  });

  testWidgets('no keepalive in the layout editor', (tester) async {
    final frames = await openPage(tester);
    await tester.tap(find.byType(GamepadStartStopControlButton));
    await tester.pump();
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit layout'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Done'), findsOneWidget);

    final before = frames.length;
    await wait(tester, 1000);
    expect(frames.length, before);
    await closePage(tester);
  });
}
