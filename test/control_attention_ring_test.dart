// The ring that points at Start or Bluetooth after a tap on the locked
// pad: shows for about a second, never takes touches, never moves the
// control, and rings the right control for the connection state.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pb_controller/core/ble/ble_manager.dart';
import 'package:pb_controller/core/utils/orientation_utils.dart';
import 'package:pb_controller/core/widgets/connection_status_badge.dart';
import 'package:pb_controller/core/widgets/control_attention_ring.dart';
import 'package:pb_controller/core/widgets/control_start_stop.dart';
import 'package:pb_controller/features/gamepad/gamepad_page.dart';
import 'package:pb_controller/features/joystick/joystick/presentation/joystick.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _ring = find.byKey(ControlAttentionRing.ringKey);

void main() {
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

    for (final page in pages.entries) {
      testWidgets('${page.key}: no robot, the Bluetooth badge rings', (
        tester,
      ) async {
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
