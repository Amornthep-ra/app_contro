// The Speed panel shared by 4 BTN and 8 BTN: one speed for both pages,
// Lo / Med / Hi = 25 / 50 / 100 (the library's PB_SpeedFromLevel), and every
// packet carries Drive / Turn in LX / RX plus the nearest level button.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pb_controller/core/ble/ble_manager.dart';
import 'package:pb_controller/core/ble/joystick_packet.dart';
import 'package:pb_controller/core/ui/control_speed.dart';
import 'package:pb_controller/core/utils/orientation_utils.dart';
import 'package:pb_controller/core/widgets/control_speed_panel.dart';
import 'package:pb_controller/core/widgets/gamepad_appbar_controls.dart';
import 'package:pb_controller/features/gamepad/gamepad_4_button_page.dart';
import 'package:pb_controller/features/gamepad/gamepad_mode_edit.dart';
import 'package:shared_preferences/shared_preferences.dart';

typedef _Sent = (JoystickPacket packet, Set<int> buttons);
typedef _Page =
    Widget Function(void Function(JoystickPacket, Set<int>, bool) sink);

final _pages = <String, _Page>{
  '4 BTN': (sink) => Gamepad4ButtonPage(
    acquireControl: () async => 1,
    sendControlPacket: sink,
  ),
  '8 BTN': (sink) =>
      GamepadModeEdit(acquireControl: () async => 1, sendControlPacket: sink),
};

Future<void> _loadRoboto() async {
  final loader = FontLoader('Roboto');
  for (final path in [
    'assets/fonts/Roboto/static/Roboto-Regular.ttf',
    'assets/fonts/Roboto/static/Roboto-Bold.ttf',
  ]) {
    loader.addFont(
      Future.value(ByteData.view(File(path).readAsBytesSync().buffer)),
    );
  }
  await loader.load();
}

void main() {
  setUpAll(_loadRoboto);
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

  group('ControlSpeed', () {
    test('Lo / Med / Hi are 25 / 50 / 100 and buttons 9 / 10 / 11', () {
      expect(ControlSpeedLevel.values.map((l) => l.value), [25, 50, 100]);
      expect(ControlSpeedLevel.values.map((l) => l.bleButton), [9, 10, 11]);
      // PB_GetSpeedLevel(): Lo 1, Med 2, Hi 4.
      expect(ControlSpeedLevel.values.map((l) => l.levelBit), [1, 2, 4]);
    });

    test('the level sent is the one nearest Drive', () {
      for (final (drive, level) in [
        (0, ControlSpeedLevel.lo),
        (37, ControlSpeedLevel.lo),
        (38, ControlSpeedLevel.med),
        (75, ControlSpeedLevel.med),
        (76, ControlSpeedLevel.hi),
        (100, ControlSpeedLevel.hi),
      ]) {
        expect(ControlSpeed(drive, 50).level, level, reason: '$drive');
      }
    });

    test('only a quick level shows as Lo / Med / Hi', () {
      expect(
        ControlSpeed.forLevel(ControlSpeedLevel.med).exactLevel,
        ControlSpeedLevel.med,
      );
      expect(const ControlSpeed(50, 45).exactLevel, isNull);
      expect(const ControlSpeed(60, 60).shortLabel, '60');
      expect(const ControlSpeed(100, 100).shortLabel, 'Hi');
      expect(const ControlSpeed(140, -3), const ControlSpeed(100, 0));
    });

    test(
      "one stored speed, Med at first, 8 BTN's old keys read once",
      () async {
        expect(await ControlSpeedStore.load(), ControlSpeed.initial);

        SharedPreferences.setMockInitialValues({
          'gp8_drive_speed': 70,
          'gp8_turn_speed': 40,
        });
        expect(await ControlSpeedStore.load(), const ControlSpeed(70, 40));

        await ControlSpeedStore.save(const ControlSpeed(30, 30));
        expect(await ControlSpeedStore.load(), const ControlSpeed(30, 30));
      },
    );
  });

  Future<List<_Sent>> mount(
    WidgetTester tester,
    _Page page, {
    Size size = const Size(800, 360),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final sent = <_Sent>[];
    await tester.pumpWidget(
      MaterialApp(
        home: page((packet, buttons, _) => sent.add((packet, buttons))),
      ),
    );
    await tester.pumpAndSettle();
    return sent;
  }

  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 4));
  }

  Finder speedButton() => find.byKey(const ValueKey('gamepad-control-slot-2'));

  Future<void> openPanel(WidgetTester tester) async {
    await tester.tap(speedButton());
    await tester.pumpAndSettle();
    expect(find.byType(ControlSpeedPanel), findsOneWidget);
  }

  String valueOf(WidgetTester tester, String axis) =>
      tester.widget<Text>(find.byKey(ValueKey('speed-value-$axis'))).data!;

  for (final page in _pages.entries) {
    testWidgets('${page.key}: packets carry Drive / Turn and the level', (
      tester,
    ) async {
      final sent = await mount(tester, page.value);
      await tester.tap(find.byType(GamepadStartStopControlButton));
      await tester.pumpAndSettle();
      expect(sent, isNotEmpty);
      // Med at first: LX = RX = 0.50, level button Med (10).
      var (packet, buttons) = sent.last;
      expect(packet.lx, closeTo(.5, .001));
      expect(packet.rx, closeTo(.5, .001));
      expect(buttons, contains(kBleBtnSpeedMid));

      await openPanel(tester);
      await tester.tap(find.byKey(const ValueKey('speed-level-Lo')));
      await tester.pumpAndSettle();
      (packet, buttons) = sent.last;
      expect(packet.lx, closeTo(.25, .001));
      expect(packet.rx, closeTo(.25, .001));
      expect(buttons, contains(kBleBtnSpeedLow));
      expect(buttons, isNot(contains(kBleBtnSpeedMid)));
      // Picking a level closes the panel; the button says it.
      expect(find.byType(ControlSpeedPanel), findsNothing);
      expect(
        find.descendant(of: speedButton(), matching: find.text('Speed · Lo')),
        findsOneWidget,
      );
      await unmount(tester);
    });

    testWidgets('${page.key}: − / + and the slider fine-tune, panel stays', (
      tester,
    ) async {
      final sent = await mount(tester, page.value);
      await tester.tap(find.byType(GamepadStartStopControlButton));
      await tester.pumpAndSettle();
      await openPanel(tester);

      await tester.tap(find.byTooltip('Drive +1'));
      await tester.pumpAndSettle();
      expect(find.byType(ControlSpeedPanel), findsOneWidget);
      expect(valueOf(tester, 'Drive'), '51');
      expect(sent.last.$1.lx, closeTo(.51, .001));
      expect(sent.last.$1.rx, closeTo(.5, .001));
      // Custom speed: the toolbar shows Drive.
      expect(
        find.descendant(of: speedButton(), matching: find.text('Speed · 51')),
        findsOneWidget,
      );

      // Drag Turn's slider to its right end.
      await tester.drag(
        find.byKey(const ValueKey('speed-slider-Turn')),
        const Offset(400, 0),
      );
      await tester.pumpAndSettle();
      expect(valueOf(tester, 'Turn'), '100');
      expect(sent.last.$1.rx, closeTo(1, .001));
      await unmount(tester);
    });
  }

  for (final page in _pages.entries) {
    testWidgets('${page.key}: "Speed · Med" stays on one line', (tester) async {
      await mount(tester, page.value);
      final label = tester.renderObject<RenderParagraph>(
        find.descendant(of: speedButton(), matching: find.text('Speed · Med')),
      );
      expect(label.size.height, lessThan(20));
      await unmount(tester);
    });
  }

  testWidgets('switching 4 BTN → 8 BTN keeps the speed', (tester) async {
    await mount(tester, _pages['4 BTN']!);
    await openPanel(tester);
    await tester.tap(find.byKey(const ValueKey('speed-level-Hi')));
    await tester.pumpAndSettle();
    await unmount(tester);

    await mount(tester, _pages['8 BTN']!);
    expect(
      find.descendant(of: speedButton(), matching: find.text('Speed · Hi')),
      findsOneWidget,
    );
    expect(find.textContaining('DRV = 100% | TRN = 100%'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('a 4 BTN layout saved with only Lo / Med / Hi still loads', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'gp4_preset_1': jsonEncode({
        'name': 'Old layout',
        'layout': <String, Object>{},
        'active': ['F:forward', 'F:backward', 'F:left', 'F:right'],
        'speed': 'Lo',
      }),
    });
    await mount(tester, _pages['4 BTN']!);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Saved layouts'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Load'));
    await tester.pumpAndSettle();
    expect(await ControlSpeedStore.load(), const ControlSpeed(25, 25));
    await unmount(tester);
  });

  for (final (size, steppers) in [
    (const Size(800, 360), true),
    (const Size(640, 360), false),
  ]) {
    testWidgets('panel at ${size.width.toInt()} px: one 64 px row, 48 px '
        'targets, − / + ${steppers ? 'shown' : 'hidden'}', (tester) async {
      await mount(tester, _pages['8 BTN']!, size: size);
      await openPanel(tester);
      final panel = tester.getRect(
        find.byKey(const ValueKey('control-speed-panel')),
      );
      expect(panel.height, 64);
      expect(panel.left, greaterThanOrEqualTo(0));
      expect(panel.right, lessThanOrEqualTo(size.width));
      expect(
        find.byTooltip('Drive +1'),
        steppers ? findsOneWidget : findsNothing,
      );
      for (final label in ['Lo', 'Med', 'Hi']) {
        final r = tester.getRect(find.byKey(ValueKey('speed-level-$label')));
        expect(r.width, greaterThanOrEqualTo(48));
        expect(r.height, greaterThanOrEqualTo(42));
      }
      for (final axis in ['Drive', 'Turn']) {
        expect(
          tester.getSize(find.byKey(ValueKey('speed-slider-$axis'))).height,
          greaterThanOrEqualTo(48),
        );
      }
      if (steppers) {
        expect(tester.getSize(find.byTooltip('Drive +1')), const Size(48, 48));
      }
      expect(tester.takeException(), isNull);
      await unmount(tester);
    });
  }
}
