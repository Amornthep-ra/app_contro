// Locks what 4 BTN and 8 BTN do today, before they become one Gamepad page
// with "4 buttons" / "8 buttons" variants (docs/GAMEPAD_MERGE_PLAN.md, P0):
// the packets and CMD text for each press, the default layout at three
// screen sizes, the preference keys and the Saved layouts payload.
//
// The default layouts live in test/fixtures/gamepad_variant_layouts.json.
// Regenerate only on purpose:
//   flutter test test/gamepad_variant_parity_test.dart \
//     --dart-define=UPDATE_GAMEPAD_PARITY=true
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pb_controller/core/ble/ble_manager.dart';
import 'package:pb_controller/core/ble/control_timing.dart';
import 'package:pb_controller/core/ble/joystick_packet.dart';
import 'package:pb_controller/core/ui/gamepad_components.dart';
import 'package:pb_controller/core/utils/orientation_utils.dart';
import 'package:pb_controller/core/widgets/gamepad_appbar_controls.dart';
import 'package:pb_controller/core/widgets/gamepad_telemetry_chip.dart';
import 'package:pb_controller/features/gamepad/gamepad_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/gamepad_finders.dart';

typedef _Sent = (JoystickPacket packet, Set<int> buttons);
typedef _Sink = void Function(JoystickPacket, Set<int>, bool);

const _update = bool.fromEnvironment('UPDATE_GAMEPAD_PARITY');
const _fixture = 'test/fixtures/gamepad_variant_layouts.json';

final _variants = <String, Widget Function(_Sink sink)>{
  '4 BTN': (sink) => GamepadPage(
    variant: GamepadVariant.four,
    acquireControl: () async => 1,
    sendControlPacket: sink,
  ),
  '8 BTN': (sink) => GamepadPage(
    variant: GamepadVariant.eight,
    acquireControl: () async => 1,
    sendControlPacket: sink,
  ),
};

const _sizes = <Size>[Size(800, 360), Size(914, 411), Size(640, 360)];

/// Pad buttons by the letter they send (F B L R, T X S C).
Finder _pad(String value) => find.byWidgetPredicate(
  (w) => w is GamepadPadHoldButton && w.sendValue == value,
);

/// One press (letters held together) → the buttons sent, besides the speed
/// level, and the CMD chip's value.
typedef _Case = (List<String> press, Set<int> buttons, String cmd);

const _fourCases = <_Case>[
  ([], {}, '= 0 | Med = 2'),
  (['F'], {kBleBtnUp}, '= 1 | Med = 2'),
  (['B'], {kBleBtnDown}, '= 2 | Med = 2'),
  (['L'], {kBleBtnLeft}, '= 4 | Med = 2'),
  (['R'], {kBleBtnRight}, '= 8 | Med = 2'),
  (['F', 'L'], {kBleBtnUp, kBleBtnLeft}, '= 5 | Med = 2'),
  (['B', 'R'], {kBleBtnDown, kBleBtnRight}, '= 10 | Med = 2'),
  // Opposite arrows cancel.
  (['F', 'B'], {}, '= 0 | Med = 2'),
  (['L', 'R'], {}, '= 0 | Med = 2'),
  // No limit on fingers: the third press counts (F and B cancel).
  (['F', 'L', 'B'], {kBleBtnLeft}, '= 4 | Med = 2'),
];

const _eightCases = <_Case>[
  ([], {}, '= 0 | DRV = 50% | TRN = 50%'),
  (['F'], {kBleBtnUp}, '= 1 | DRV = 50% | TRN = 50%'),
  (['B'], {kBleBtnDown}, '= 2 | DRV = 50% | TRN = 50%'),
  (['L'], {kBleBtnLeft}, '= 4 | DRV = 50% | TRN = 50%'),
  (['R'], {kBleBtnRight}, '= 8 | DRV = 50% | TRN = 50%'),
  (['T'], {kBleBtnTriangle}, '= 16 | DRV = 50% | TRN = 50%'),
  (['X'], {kBleBtnCross}, '= 32 | DRV = 50% | TRN = 50%'),
  (['S'], {kBleBtnSquare}, '= 64 | DRV = 50% | TRN = 50%'),
  (['C'], {kBleBtnCircle}, '= 128 | DRV = 50% | TRN = 50%'),
  (['F', 'L'], {kBleBtnUp, kBleBtnLeft}, '= 5 | DRV = 50% | TRN = 50%'),
  (['F', 'T'], {kBleBtnUp, kBleBtnTriangle}, '= 17 | DRV = 50% | TRN = 50%'),
  (['F', 'B'], {}, '= 0 | DRV = 50% | TRN = 50%'),
  (['L', 'C'], {kBleBtnLeft, kBleBtnCircle}, '= 132 | DRV = 50% | TRN = 50%'),
  // At most two presses at once: a third finger is ignored.
  (['F', 'L', 'T'], {kBleBtnUp, kBleBtnLeft}, '= 5 | DRV = 50% | TRN = 50%'),
  (['L', 'R', 'C'], {}, '= 0 | DRV = 50% | TRN = 50%'),
];

Future<void> _loadRoboto() async {
  // Real glyph sizes, so dialogs fit like they do on a phone.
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
  tearDown(() => ControlClock.debugNowMs = null);

  Future<List<_Sent>> mount(
    WidgetTester tester,
    Widget Function(_Sink) page, {
    Size size = const Size(800, 360),
  }) async {
    // Send timing follows the test clock, so pumps move it.
    ControlClock.debugNowMs = () =>
        tester.binding.clock.now().millisecondsSinceEpoch;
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
    await tester.pumpAndSettle();
    return sent;
  }

  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 4));
  }

  String cmdValue(WidgetTester tester) => tester
      .widgetList<GamepadTelemetryChip>(find.byType(GamepadTelemetryChip))
      .singleWhere((chip) => chip.label == 'CMD')
      .value;

  for (final (name, cases) in [('4 BTN', _fourCases), ('8 BTN', _eightCases)]) {
    testWidgets('$name: each press sends its buttons and CMD text', (
      tester,
    ) async {
      final sent = await mount(tester, _variants[name]!);
      await tester.tap(find.byType(GamepadStartStopControlButton));
      await tester.pumpAndSettle();

      for (final (press, buttons, cmd) in cases) {
        final reason = '$name ${press.join('+')}';
        final fingers = <TestGesture>[];
        for (var i = 0; i < press.length; i++) {
          fingers.add(
            await tester.startGesture(
              tester.getCenter(_pad(press[i])),
              pointer: 10 + i,
            ),
          );
          await tester.pump(const Duration(milliseconds: 20));
        }
        await tester.pump(const Duration(milliseconds: 200));

        final (packet, sentButtons) = sent.last;
        expect(sentButtons, {...buttons, kBleBtnSpeedMid}, reason: reason);
        expect(packet.lx, closeTo(.5, .001), reason: reason);
        expect(packet.ly, 0, reason: reason);
        expect(packet.rx, closeTo(.5, .001), reason: reason);
        expect(packet.ry, 0, reason: reason);
        expect(cmdValue(tester), cmd, reason: reason);

        for (final finger in fingers) {
          await finger.up();
        }
        await tester.pump(const Duration(milliseconds: 200));
        // Letting go sends the idle packet: only the speed level.
        expect(sent.last.$2, {kBleBtnSpeedMid}, reason: '$reason released');
        expect(cmdValue(tester), cases.first.$3, reason: '$reason released');
      }

      await tester.tap(find.byType(GamepadStartStopControlButton));
      await tester.pumpAndSettle();
      await unmount(tester);
    });
  }

  testWidgets('default layouts match the fixture', (tester) async {
    final actual = <String, Object>{};
    for (final variant in _variants.entries) {
      for (final size in _sizes) {
        SharedPreferences.setMockInitialValues({});
        await mount(tester, variant.value, size: size);
        final buttons = <String, List<double>>{};
        for (final element
            in find.byType(GamepadPadHoldButton).evaluate().toList()) {
          final button = element.widget as GamepadPadHoldButton;
          final rect = tester.getRect(
            find.byElementPredicate((e) => e == element),
          );
          double r(double v) => (v * 10).roundToDouble() / 10;
          buttons[button.sendValue] = [
            r(rect.center.dx),
            r(rect.center.dy),
            r(rect.width),
            r(rect.height),
          ];
        }
        actual['${variant.key} ${size.width.toInt()}x${size.height.toInt()}'] =
            Map.fromEntries(
              buttons.entries.toList()..sort((a, b) => a.key.compareTo(b.key)),
            );
        await unmount(tester);
      }
    }

    final file = File(_fixture);
    if (_update) {
      file.parent.createSync(recursive: true);
      file.writeAsStringSync(
        '${const JsonEncoder.withIndent('  ').convert(actual)}\n',
      );
    }
    final expected = jsonDecode(file.readAsStringSync()) as Map;
    expect(actual.keys, unorderedEquals(expected.keys));
    for (final key in expected.keys) {
      final want = Map<String, Object?>.from(expected[key] as Map);
      final got = actual[key]! as Map<String, List<double>>;
      expect(got.keys, unorderedEquals(want.keys), reason: key);
      for (final id in want.keys) {
        final w = (want[id]! as List).cast<num>();
        for (var i = 0; i < 4; i++) {
          expect(got[id]![i], closeTo(w[i], .11), reason: '$key $id [$i]');
        }
      }
    }
  });

  group('saved preferences', () {
    /// Makes the first button bigger in the editor, so the pad is saved.
    Future<void> changeSize(WidgetTester tester) async {
      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit layout'));
      await tester.pumpAndSettle();
      await tester.pumpAndSettle();
      await tester.tap(findEditControls.first);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Decrease size'));
      await tester.pumpAndSettle();
    }

    Future<Map<String, Object?>> prefsAfterEdit(
      WidgetTester tester,
      String variant,
    ) async {
      await mount(tester, _variants[variant]!);
      expect(
        (await SharedPreferences.getInstance()).getKeys().where(
          (key) => key.startsWith('gp'),
        ),
        isEmpty,
        reason: 'opening the page saves nothing',
      );
      await changeSize(tester);
      final prefs = await SharedPreferences.getInstance();
      final values = {for (final k in prefs.getKeys()) k: prefs.get(k)};
      await unmount(tester);
      return values;
    }

    testWidgets('4 BTN writes gp4_ keys with its four arrows', (tester) async {
      final values = await prefsAfterEdit(tester, '4 BTN');
      expect(values.keys.where((k) => k.startsWith('gp')).toSet(), {
        'gp4_active_all',
        'gp4_layout_all',
      });
      expect(
        (jsonDecode(values['gp4_active_all']! as String) as List).toSet(),
        {'F:forward', 'F:backward', 'F:left', 'F:right'},
      );
      expect(values['last_control_mode'], 'four_button');
    });

    testWidgets('8 BTN writes gp8_ keys, arrows left and face buttons right', (
      tester,
    ) async {
      final values = await prefsAfterEdit(tester, '8 BTN');
      expect(values.keys.where((k) => k.startsWith('gp')).toSet(), {
        'gp8_active_left',
        'gp8_active_right',
        'gp8_layout_all',
      });
      expect(
        (jsonDecode(values['gp8_active_left']! as String) as List).toSet(),
        {'L:up', 'L:down', 'L:left', 'L:right'},
      );
      expect(
        (jsonDecode(values['gp8_active_right']! as String) as List).toSet(),
        {'R:triangle', 'R:cross', 'R:square', 'R:circle'},
      );
      expect(values['last_control_mode'], 'eight_button');
    });

    for (final (variant, prefix, payloadKeys) in [
      ('4 BTN', 'gp4', {'name', 'layout', 'active', 'speed', 'drive', 'turn'}),
      (
        '8 BTN',
        'gp8',
        {'name', 'layout', 'leftActive', 'rightActive', 'drive', 'turn'},
      ),
    ]) {
      testWidgets('$variant: Saved layouts writes ${prefix}_preset_1', (
        tester,
      ) async {
        await mount(tester, _variants[variant]!);
        await tester.tap(find.byTooltip('Settings'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Saved layouts'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Save').first);
        // The name field's cursor blinks: step instead of settling.
        await tester.pump(const Duration(seconds: 1));
        final field = find.byType(TextField);
        if (field.evaluate().isNotEmpty) {
          await tester.enterText(field.first, 'Parity');
          await tester.pump(const Duration(milliseconds: 300));
          await tester.tap(find.text('Save').last);
          await tester.pump(const Duration(seconds: 1));
        }
        final prefs = await SharedPreferences.getInstance();
        final raw = prefs.getString('${prefix}_preset_1');
        expect(raw, isNotNull, reason: '${prefix}_preset_1');
        final payload = jsonDecode(raw!) as Map<String, Object?>;
        expect(payload.keys.toSet(), payloadKeys);
        expect(
          prefs.getKeys().where((k) => k.contains('_preset_')),
          everyElement(startsWith('${prefix}_preset_')),
        );
        await unmount(tester);
      });
    }

    testWidgets('8 BTN reads the old left / right half layouts once', (
      tester,
    ) async {
      // Before gp8_layout_all, each half stored its own 0..1 positions.
      SharedPreferences.setMockInitialValues({
        'gp8_layout_left': jsonEncode({
          'L:up': {'cx': 0.5, 'cy': 0.3, 'size': 0.3},
        }),
        'gp8_layout_right': jsonEncode({
          'R:circle': {'cx': 0.5, 'cy': 0.7, 'size': 0.3},
        }),
        'gp8_active_left': jsonEncode(['L:up']),
        'gp8_active_right': jsonEncode(['R:circle']),
      });
      await mount(tester, _variants['8 BTN']!);
      expect(_pad('F'), findsOneWidget);
      expect(_pad('C'), findsOneWidget);
      expect(_pad('B'), findsNothing);
      final up = tester.getCenter(_pad('F'));
      final circle = tester.getCenter(_pad('C'));
      // The left half's centre lands in the left half, the right's right.
      expect(up.dx, lessThan(400));
      expect(circle.dx, greaterThan(400));
      expect(up.dy, lessThan(circle.dy));
      // Saved in the new form with the first change.
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('gp8_layout_all'), isNull);
      await changeSize(tester);
      final all = jsonDecode(prefs.getString('gp8_layout_all')!) as Map;
      expect(all.keys.toSet(), {'L:up', 'R:circle'});
      await unmount(tester);
    });
  });
}
