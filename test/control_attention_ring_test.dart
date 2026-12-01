// The ring that points at Start or Bluetooth after a tap on the locked
// pad: shows for about a second, never takes touches, never moves the
// control, and rings the right control for the connection state.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pb_controller/core/ble/ble_connection_coordinator.dart';
import 'package:pb_controller/core/ble/ble_manager.dart';
import 'package:pb_controller/core/utils/orientation_utils.dart';
import 'package:pb_controller/core/widgets/connection_status_badge.dart';
import 'package:pb_controller/core/widgets/control_attention_ring.dart';
import 'package:pb_controller/core/widgets/control_start_stop.dart';
import 'package:pb_controller/features/gamepad/gamepad_page.dart';
import 'package:pb_controller/features/joystick/joystick/presentation/joystick.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _ring = find.byKey(ControlAttentionRing.ringKey);

/// Shows the coordinator in [state] until the test ends.
void _presentCoordinator(
  BleConnectionCoordinatorState Function(BleConnectionCoordinatorState) edit,
) {
  final coordinator = BleConnectionCoordinator.instance;
  final before = coordinator.state;
  coordinator.debugEmitForTesting(edit(before));
  addTearDown(() => coordinator.debugEmitForTesting(before));
}

void main() {
  test('which Start failures send the user to Bluetooth', () {
    const none = BleConnectionCoordinatorState();
    expect(controlStartFailureNeedsBluetooth(none), isTrue);
    expect(
      controlStartFailureNeedsBluetooth(
        none.copyWith(recoveryOutcome: BleRecoveryOutcome.credentialRejected),
      ),
      isTrue,
    );
    // Unknown or connect reasons get "Connect your robot first".
    expect(
      controlStartFailureNeedsBluetooth(
        none.copyWith(failureReason: 'last_device_not_found'),
      ),
      isTrue,
    );
    // A reason fixed elsewhere wins over a PIN outcome, as in the message.
    expect(
      controlStartFailureNeedsBluetooth(
        none.copyWith(
          failureReason: 'scan_unavailable:bluetoothOff',
          recoveryOutcome: BleRecoveryOutcome.credentialRejected,
        ),
      ),
      isFalse,
    );
    for (final reason in const [
      controlStartMtuTooSmall,
      'scan_unavailable:bluetoothOff',
      'scan_unavailable:permissionDenied',
      'scan_unavailable:locationServiceOff',
    ]) {
      expect(
        controlStartFailureNeedsBluetooth(none.copyWith(failureReason: reason)),
        isFalse,
        reason: reason,
      );
    }
  });

  group('ControlAttentionRing', () {
    late ControlAttentionSignal signal;
    setUp(() => signal = ControlAttentionSignal());
    tearDown(() => signal.dispose());

    Future<int Function()> pumpRing(
      WidgetTester tester, {
      bool noAnimations = false,
      Size screen = const Size(800, 600),
    }) async {
      var taps = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(size: screen, disableAnimations: noAnimations),
            child: Scaffold(
              body: Center(
                child: ControlAttentionRing(
                  signal: signal,
                  color: Colors.green,
                  child: SizedBox(
                    key: const ValueKey('target'),
                    width: 100,
                    height: 48,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => taps++,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      return () => taps;
    }

    testWidgets('shows for about a second after a ping, then nothing', (
      tester,
    ) async {
      await pumpRing(tester);
      final before = tester.getRect(find.byKey(const ValueKey('target')));
      expect(_ring, findsNothing);

      signal.ping();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(_ring, findsOneWidget);
      // Around the control, a little bigger, same centre.
      final ring = tester.getRect(_ring);
      expect(ring.center, before.center);
      expect(ring.width, greaterThan(before.width));
      // The control itself did not move or change size.
      expect(tester.getRect(find.byKey(const ValueKey('target'))), before);

      await tester.pump(const Duration(milliseconds: 800));
      expect(_ring, findsNothing);
    });

    testWidgets('touches go through to the control', (tester) async {
      final taps = await pumpRing(tester);
      signal.ping();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.byKey(const ValueKey('target')));
      expect(taps(), 1);
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('animations off: a still ring for the same time', (
      tester,
    ) async {
      await pumpRing(tester, noAnimations: true);
      signal.ping();
      await tester.pump();
      expect(_ring, findsOneWidget);
      await tester.pump(const Duration(milliseconds: 900));
      expect(_ring, findsOneWidget);
      expect(tester.hasRunningAnimations, isFalse);
      await tester.pump(const Duration(milliseconds: 200));
      expect(_ring, findsNothing);
    });

    testWidgets('a new screen size drops the ring', (tester) async {
      await pumpRing(tester);
      signal.ping();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(_ring, findsOneWidget);
      await pumpRing(tester, screen: const Size(600, 800));
      await tester.pump();
      expect(_ring, findsNothing);
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('leaving while the ring shows leaves nothing behind', (
      tester,
    ) async {
      await pumpRing(tester);
      signal.ping();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
      await tester.pump();
      expect(_ring, findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('a second ping starts it again', (tester) async {
      await pumpRing(tester);
      signal.ping();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      signal.ping();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      expect(_ring, findsOneWidget);
      await tester.pump(const Duration(milliseconds: 400));
      expect(_ring, findsNothing);
    });
  });

  group('locked tap on a control page', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      OrientationUtils.resetForTesting();
      BleManager.instance.setTrafficMode(BleTrafficMode.textCommand);
    });

    Future<void> mount(WidgetTester tester, Widget page) async {
      tester.view.physicalSize = const Size(914, 411);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('vibration'),
        (call) async => null,
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          const MethodChannel('vibration'),
          null,
        ),
      );
      await tester.pumpWidget(MaterialApp(home: page));
      await tester.pumpAndSettle();
    }

    Future<void> lockedTap(WidgetTester tester) async {
      await tester.tap(
        find.byKey(const ValueKey('control-locked-tap')),
        warnIfMissed: false,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    }

    Future<void> unmount(WidgetTester tester) async {
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    }

    final pages = <String, Widget Function()>{
      '8 BTN': () => const GamepadPage(variant: GamepadVariant.eight),
      'Joystick': () => const JoystickPage(),
    };

    testWidgets('while Start is on its way, a locked tap points at nothing', (
      tester,
    ) async {
      BleManager.instance.debugPresentConnectionForTesting(
        status: BleConnectionStatus.connected,
        connected: true,
        deviceName: 'PB-Robot',
      );
      addTearDown(
        () => BleManager.instance.debugPresentConnectionForTesting(
          status: BleConnectionStatus.disconnected,
          connected: null,
        ),
      );
      final pending = Completer<int?>();
      await mount(
        tester,
        GamepadPage(
          variant: GamepadVariant.eight,
          acquireControl: () => pending.future,
        ),
      );
      await tester.tap(find.byType(ControlStartStopButton));
      await tester.pump();
      await lockedTap(tester);
      expect(find.text('Tap Start to drive.'), findsNothing);
      expect(_ring, findsNothing);
      pending.complete(null);
      await tester.pump();
      await unmount(tester);
    });

    final failingPages = <String, Widget Function()>{
      '8 BTN': () => GamepadPage(
        variant: GamepadVariant.eight,
        acquireControl: () async => null,
      ),
      'Joystick': () => JoystickPage(acquireControl: () async => null),
    };

    for (final page in failingPages.entries) {
      testWidgets('${page.key}: Start with no robot points at Bluetooth', (
        tester,
      ) async {
        _presentCoordinator((s) => s.copyWith(clearFailure: true));
        await mount(tester, page.value());
        await tester.tap(find.byType(ControlStartStopButton));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(
          find.text('Connect your robot first. Tap Bluetooth at the top.'),
          findsOneWidget,
        );
        // A hint, not a red error.
        expect(find.byIcon(Icons.error_outline_rounded), findsNothing);
        expect(_ring, findsOneWidget);
        expect(
          tester
              .getRect(_ring)
              .contains(tester.getCenter(find.byType(ConnectionStatusBadge))),
          isTrue,
        );
        await tester.pump(const Duration(seconds: 6));
        await unmount(tester);
      });

      testWidgets('${page.key}: saved PIN rejected, Bluetooth look and ring', (
        tester,
      ) async {
        _presentCoordinator(
          (s) => s.copyWith(
            clearFailure: true,
            recoveryOutcome: BleRecoveryOutcome.credentialRejected,
          ),
        );
        await mount(tester, page.value());
        await tester.tap(find.byType(ControlStartStopButton));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.textContaining('Forget it in Bluetooth'), findsOneWidget);
        expect(find.byIcon(Icons.error_outline_rounded), findsNothing);
        expect(_ring, findsOneWidget);
        await tester.pump(const Duration(seconds: 6));
        await unmount(tester);
      });

      // Start already failed to reach the last robot: the pad must not send
      // the child back to Start for the same failure.
      testWidgets('${page.key}: after Start failed, a locked tap points at '
          'Bluetooth', (tester) async {
        _presentCoordinator(
          (s) => s.copyWith(clearFailure: true, lastDeviceId: 'AA:BB:CC'),
        );
        await mount(tester, page.value());
        await tester.tap(find.byType(ControlStartStopButton));
        await tester.pump();
        await tester.pump(const Duration(seconds: 6));
        await lockedTap(tester);
        expect(find.text('Tap Start to drive.'), findsNothing);
        expect(
          find.text('Connect your robot first. Tap Bluetooth at the top.'),
          findsOneWidget,
        );
        expect(
          tester
              .getRect(_ring)
              .contains(tester.getCenter(find.byType(ConnectionStatusBadge))),
          isTrue,
        );
        await unmount(tester);
      });

      testWidgets('${page.key}: Start with Bluetooth off stays red, no ring', (
        tester,
      ) async {
        _presentCoordinator(
          (s) => s.copyWith(failureReason: 'scan_unavailable:bluetoothOff'),
        );
        await mount(tester, page.value());
        await tester.tap(find.byType(ControlStartStopButton));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(
          find.text('Bluetooth is off. Turn it on, then tap Start.'),
          findsOneWidget,
        );
        expect(find.byIcon(Icons.error_outline_rounded), findsOneWidget);
        expect(_ring, findsNothing);
        await tester.pump(const Duration(seconds: 6));
        await unmount(tester);
      });
    }

    for (final page in pages.entries) {
      testWidgets('${page.key}: no robot but a last one known, Start rings', (
        tester,
      ) async {
        _presentCoordinator((s) => s.copyWith(lastDeviceId: 'AA:BB:CC'));
        await mount(tester, page.value());
        await lockedTap(tester);
        expect(find.text('Tap Start to drive.'), findsOneWidget);
        expect(
          tester
              .getRect(_ring)
              .contains(tester.getCenter(find.byType(ControlStartStopButton))),
          isTrue,
        );
        await unmount(tester);
      });

      testWidgets('${page.key}: no robot, the Bluetooth badge rings', (
        tester,
      ) async {
        // No last robot either: only Bluetooth can help.
        _presentCoordinator((s) => s.copyWith(lastDeviceId: ''));
        await mount(tester, page.value());
        await lockedTap(tester);
        expect(_ring, findsOneWidget);
        final ring = tester.getRect(_ring);
        expect(
          ring.contains(tester.getCenter(find.byType(ConnectionStatusBadge))),
          isTrue,
        );
        expect(
          ring.contains(tester.getCenter(find.byType(ControlStartStopButton))),
          isFalse,
        );
        await unmount(tester);
      });

      testWidgets('${page.key}: robot connected, Start rings', (tester) async {
        BleManager.instance.debugPresentConnectionForTesting(
          status: BleConnectionStatus.connected,
          connected: true,
          deviceName: 'PB-Robot',
        );
        addTearDown(
          () => BleManager.instance.debugPresentConnectionForTesting(
            status: BleConnectionStatus.disconnected,
            connected: null,
          ),
        );
        await mount(tester, page.value());
        await lockedTap(tester);
        expect(_ring, findsOneWidget);
        final ring = tester.getRect(_ring);
        expect(
          ring.contains(tester.getCenter(find.byType(ControlStartStopButton))),
          isTrue,
        );
        expect(
          ring.contains(tester.getCenter(find.byType(ConnectionStatusBadge))),
          isFalse,
        );
        await unmount(tester);
      });
    }
  });
}
