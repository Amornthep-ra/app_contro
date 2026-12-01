// Switching between the Gamepad layouts ("4 buttons" / "8 buttons") in
// Settings (docs/GAMEPAD_MERGE_PLAN.md, P3, decision D4): driving stops and
// Start is needed again, BLE control is handed over, the old page sends
// nothing more, and each layout comes back with its own arrangement.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pb_controller/core/ble/ble_manager.dart';
import 'package:pb_controller/core/ble/joystick_packet.dart';
import 'package:pb_controller/core/routes/app_routes.dart';
import 'package:pb_controller/core/ui/control_mode.dart';
import 'package:pb_controller/core/ui/control_mode_preference.dart';
import 'package:pb_controller/core/ui/gamepad_components.dart';
import 'package:pb_controller/core/utils/orientation_utils.dart';
import 'package:pb_controller/core/widgets/gamepad_appbar_controls.dart';
import 'package:pb_controller/features/gamepad/gamepad_4_button_page.dart';
import 'package:pb_controller/features/gamepad/gamepad_mode_edit.dart';
import 'package:shared_preferences/shared_preferences.dart';

typedef _Sink = void Function(JoystickPacket, Set<int>, bool);

/// Pad buttons by the letter they send.
Finder _pad(String value) => find.byWidgetPredicate(
  (w) => w is GamepadImageHoldButton && w.sendValue == value,
);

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

  Future<void> open(WidgetTester tester, Widget home) async {
    tester.view.physicalSize = const Size(914, 411);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(onGenerateRoute: AppRoutes.onGenerateRoute, home: home),
    );
    await tester.pumpAndSettle();
    // Pad buttons size themselves from their images; decode them first.
    for (final element in find.byType(Image).evaluate().toList()) {
      final image = (element.widget as Image).image;
      await tester.runAsync(() => precacheImage(image, element));
    }
    await tester.pumpAndSettle();
  }

  /// Settings → [layout] ("4 buttons" / "8 buttons") → Back.
  Future<void> switchTo(WidgetTester tester, String layout) async {
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(layout));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Back'));
    await tester.pumpAndSettle();
    for (final element in find.byType(Image).evaluate().toList()) {
      final image = (element.widget as Image).image;
      await tester.runAsync(() => precacheImage(image, element));
    }
    await tester.pumpAndSettle();
  }

  Future<void> close(WidgetTester tester) async {
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 4));
  }

  for (final (from, to, fromType, toType, page) in [
    (
      '4 buttons',
      '8 buttons',
      Gamepad4ButtonPage,
      GamepadModeEdit,
      (Future<int?> Function() acquire, _Sink sink) =>
          Gamepad4ButtonPage(acquireControl: acquire, sendControlPacket: sink),
    ),
    (
      '8 buttons',
      '4 buttons',
      GamepadModeEdit,
      Gamepad4ButtonPage,
      (Future<int?> Function() acquire, _Sink sink) =>
          GamepadModeEdit(acquireControl: acquire, sendControlPacket: sink),
    ),
  ]) {
    testWidgets('$from → $to while driving: stops, hands BLE over, the old '
        'page goes quiet', (tester) async {
      int? owner;
      Future<int?> acquire() async => owner = BleManager.instance
          .claimTrafficMode(BleTrafficMode.controlBinary);
      var sent = 0;
      await open(tester, page(acquire, (_, _, _) => sent++));

      await tester.tap(find.byType(GamepadStartStopControlButton));
      await tester.pumpAndSettle();
      expect(owner, isNotNull);
      expect(find.bySemanticsLabel('Emergency Stop'), findsOneWidget);
      // Holding ↑ while Settings opens.
      final finger = await tester.startGesture(tester.getCenter(_pad('F')));
      await tester.pump(const Duration(milliseconds: 200));
      expect(sent, greaterThan(0));

      await switchTo(tester, to);
      await finger.up();
      expect(find.byType(fromType), findsNothing);
      expect(find.byType(toType), findsOneWidget);

      // D4: driving stopped; Start is needed again.
      expect(find.bySemanticsLabel('Start control'), findsOneWidget);
      expect(find.bySemanticsLabel('Emergency Stop'), findsNothing);
      // The old owner was handed over: another page can claim BLE.
      final next = BleManager.instance.claimTrafficMode(
        BleTrafficMode.textCommand,
      );
      expect(next, isNotNull);
      expect(next, isNot(owner));
      BleManager.instance.releaseTrafficMode(next!);
      // Nothing more from the old page (its ↑ is not sent any more).
      final before = sent;
      await tester.pump(const Duration(seconds: 1));
      expect(sent, before);
      expect(
        await ControlModePreference.load(),
        to == '8 buttons' ? ControlMode.eightButton : ControlMode.fourButton,
      );
      await close(tester);
    });
  }

  testWidgets('each layout comes back with its own arrangement', (
    tester,
  ) async {
    // ↑ moved in both layouts, to different spots.
    SharedPreferences.setMockInitialValues({
      'gp4_layout_all': jsonEncode({
        'F:forward': {'cx': 0.5, 'cy': 0.3, 'size': 0.3},
      }),
      'gp4_active_all': jsonEncode(['F:forward', 'F:backward']),
      'gp8_layout_all': jsonEncode({
        'L:up': {'cx': 0.15, 'cy': 0.7, 'size': 0.3},
      }),
      'gp8_active_left': jsonEncode(['L:up', 'L:down', 'L:left', 'L:right']),
      'gp8_active_right': jsonEncode(['R:circle']),
    });
    await open(tester, const Gamepad4ButtonPage());
    final fourUp = tester.getCenter(_pad('F'));
    expect(_pad('L'), findsNothing);
    expect(_pad('C'), findsNothing);

    await switchTo(tester, '8 buttons');
    expect(find.byType(GamepadModeEdit), findsOneWidget);
    final eightUp = tester.getCenter(_pad('F'));
    expect(_pad('L'), findsOneWidget);
    expect(_pad('C'), findsOneWidget);
    expect(_pad('T'), findsNothing);
    expect((eightUp - fourUp).distance, greaterThan(100));

    await switchTo(tester, '4 buttons');
    expect(find.byType(Gamepad4ButtonPage), findsOneWidget);
    expect(tester.getCenter(_pad('F')), fourUp);
    expect(_pad('L'), findsNothing);

    // Neither layout overwrote the other's saved data.
    final prefs = await SharedPreferences.getInstance();
    expect((jsonDecode(prefs.getString('gp4_active_all')!) as List).toSet(), {
      'F:forward',
      'F:backward',
    });
    expect((jsonDecode(prefs.getString('gp8_active_right')!) as List).toSet(), {
      'R:circle',
    });
    expect((jsonDecode(prefs.getString('gp8_layout_all')!) as Map)['L:up'], {
      'cx': 0.15,
      'cy': 0.7,
      'size': 0.3,
    });
    await close(tester);
  });
}
