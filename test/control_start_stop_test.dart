import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pb_controller/core/ble/ble_manager.dart';
import 'package:pb_controller/core/ble/ble_presentation_state.dart';
import 'package:pb_controller/core/ui/ambient_motion.dart';
import 'package:pb_controller/core/utils/orientation_utils.dart';
import 'package:pb_controller/core/widgets/control_start_stop.dart';
import 'package:pb_controller/core/widgets/gamepad_appbar_controls.dart';
import 'package:pb_controller/core/widgets/gamepad_control_toolbar.dart';
import 'package:pb_controller/features/gamepad/gamepad_4_button_page.dart';
import 'package:pb_controller/features/gamepad/gamepad_mode_edit.dart';
import 'package:pb_controller/features/joystick/joystick/presentation/joystick.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _loadRoboto() async {
  // Real glyph widths, so toolbar fitting matches a phone (the default test
  // font is much wider than any real font).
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
    SharedPreferences.setMockInitialValues({});
    OrientationUtils.resetForTesting();
    BleManager.instance.setTrafficMode(BleTrafficMode.textCommand);
  });

  Future<void> mount(
    WidgetTester tester,
    Widget page, {
    Size size = const Size(844, 390),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: page));
    await tester.pumpAndSettle();
  }

  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 4));
  }

  final modes = <String, Widget Function()>{
    'four-button': () => const Gamepad4ButtonPage(),
    'eight-button': () => const GamepadModeEdit(),
    'joystick': () => const JoystickPage(),
  };

  for (final mode in modes.entries) {
    testWidgets('${mode.key}: Start/Stop sits in the toolbar after Back', (
      tester,
    ) async {
      await mount(tester, mode.value());

      final startStop = find.byType(ControlStartStopButton);
      expect(startStop, findsOneWidget);
      final start = tester.getRect(startStop);
      // A capsule with its word: 48 px tall, at least 88 px wide.
      expect(start.height, 48);
      expect(start.width, greaterThanOrEqualTo(88));

      final back = tester.getRect(find.byType(GamepadAppBarBackButton));
      final settings = tester.getRect(find.byTooltip('Settings'));
      // Back is a 48 px round button; Start sits 24 px from it (16 px
      // edge gap + 8 px so a thumb does not hit Back), on the same row.
      expect(back.size, const Size(48, 48));
      expect(start.left - back.right, 24);
      expect(start.center.dy, back.center.dy);
      expect(settings.left, greaterThan(start.right));
      expect(tester.takeException(), isNull);

      // No Hero: a Hero shared by the three control pages made Start/Stop
      // fly over the page transition when switching modes.
      expect(
        find.descendant(of: startStop, matching: find.byType(Hero)),
        findsNothing,
      );
      expect(
        find.ancestor(of: startStop, matching: find.byType(Hero)),
        findsNothing,
      );

      // Not part of the layout editor any more.
      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Edit layout'));
      await tester.tap(find.text('Edit layout'));
      await tester.pumpAndSettle();
      expect(startStop, findsNothing);
      expect(find.byKey(const ValueKey('start-hint')), findsNothing);

      await unmount(tester);
    });
  }

  for (final mode in <String, Widget Function(Future<int?> Function())>{
    'four-button': (acquire) => Gamepad4ButtonPage(acquireControl: acquire),
    'eight-button': (acquire) => GamepadModeEdit(acquireControl: acquire),
    'joystick': (acquire) => JoystickPage(acquireControl: acquire),
  }.entries) {
    testWidgets('${mode.key}: Start turns into Emergency Stop', (tester) async {
      await mount(tester, mode.value(() async => 1));

      expect(find.byKey(const ValueKey('start-hint')), findsOneWidget);
      expect(find.bySemanticsLabel('Start control'), findsOneWidget);

      await tester.tap(find.byType(ControlStartStopButton));
      await tester.pumpAndSettle();

      expect(find.bySemanticsLabel('Emergency Stop'), findsOneWidget);
      expect(find.byKey(const ValueKey('start-hint')), findsNothing);

      await unmount(tester);
    });
  }

  testWidgets('Start/Stop: a word and a shape, no animation', (tester) async {
    // Colour alone is not enough (colour blindness, bright sun): "▶ Start"
    // and "■ Stop". Nothing pulses, even with motion on.
    AmbientMotion.enabledByDefault = true;
    addTearDown(() => AmbientMotion.enabledByDefault = false);
    for (final (started, word, icon) in [
      (false, 'Start', Icons.play_arrow_rounded),
      (true, 'Stop', Icons.stop_rounded),
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: ControlStartStopButton(
                started: started,
                busy: false,
                onPressed: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
      final button = find.byType(ControlStartStopButton);
      expect(tester.getSize(button).height, 48);
      expect(
        find.descendant(of: button, matching: find.text(word)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: button, matching: find.byIcon(icon)),
        findsOneWidget,
      );
      expect(tester.hasRunningAnimations, isFalse);
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('while Start connects it shows a spinner in place of ▶', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: GamepadStartStopControlButton(
              isStarted: false,
              isBusy: true,
              onPressed: () {},
            ),
          ),
        ),
      ),
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byIcon(Icons.play_arrow_rounded), findsNothing);
    expect(find.text('Start'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('old saved Start/Stop placement is ignored safely', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'gp4_layout_all_start_stop': jsonEncode({
        'v': 2,
        'cx': .2,
        'cy': .3,
        'scale': 2,
      }),
      'gp4_preset_1': jsonEncode({
        'name': 'Old layout',
        'startStop': {'cx': .1, 'cy': .1, 'scale': 2},
        'layout': <String, Object>{},
        'active': ['F:forward', 'F:backward', 'F:left', 'F:right'],
        'speed': 'Med',
      }),
    });
    await mount(tester, const Gamepad4ButtonPage());
    expect(tester.getSize(find.byType(ControlStartStopButton)).height, 48);

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Saved layouts'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Load'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await unmount(tester);
  });

  testWidgets('joystick toolbar stays on one row on a 640 px screen', (
    tester,
  ) async {
    await mount(tester, const JoystickPage(), size: const Size(640, 360));

    final rows = tester.widget<GamepadControlRows>(
      find.byType(GamepadControlRows),
    );
    expect(rows.layout.rows, hasLength(1));
    // It fits by using the short Bluetooth wording.
    expect(rows.layout.compactBle, isTrue);
    expect(tester.takeException(), isNull);

    await unmount(tester);
  });

  for (final (size, word) in [
    (const Size(640, 360), false),
    (const Size(800, 360), true),
  ]) {
    testWidgets('joystick Start at ${size.width.toInt()} px: '
        '${word ? 'word and ▶' : 'only ▶, to stay on one row'}', (
      tester,
    ) async {
      await mount(tester, const JoystickPage(), size: size);
      final rows = tester.widget<GamepadControlRows>(
        find.byType(GamepadControlRows),
      );
      expect(rows.layout.rows, hasLength(1));
      expect(rows.layout.compactStart, !word);
      final start = find.byType(ControlStartStopButton);
      expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);
      expect(
        find.descendant(of: start, matching: find.text('Start')),
        word ? findsOneWidget : findsNothing,
      );
      expect(tester.getSize(start).height, 48);
      if (!word) expect(tester.getSize(start).width, 48);
      expect(tester.takeException(), isNull);
      await unmount(tester);
    });
  }

  // The owner's phone is about 800 x 360 in landscape: every page keeps
  // one toolbar row there with Start's word, and every control is 48 px.
  // At 640 px 4 BTN and Joystick still fit one row (Start keeps only ▶);
  // 8 BTN wraps there because of its long CMD text (Arduino rule).
  for (final (size, pages) in [
    (const Size(800, 360), modes.keys.toList()),
    (const Size(640, 360), ['four-button', 'joystick']),
  ]) {
    for (final name in pages) {
      testWidgets('$name at ${size.width.toInt()} px: one toolbar row, '
          '48 px controls', (tester) async {
        await mount(tester, modes[name]!(), size: size);
        final rows = tester.widget<GamepadControlRows>(
          find.byType(GamepadControlRows),
        );
        expect(rows.layout.rows, hasLength(1));
        for (final finder in [
          find.byType(GamepadAppBarBackButton),
          find.byType(ControlStartStopButton),
          find.byTooltip('Settings'),
        ]) {
          expect(tester.getSize(finder).height, greaterThanOrEqualTo(48));
        }
        for (var i = 0; i < rows.layout.widths.length; i++) {
          expect(
            tester
                .getSize(find.byKey(ValueKey('gamepad-control-slot-$i')))
                .height,
            greaterThanOrEqualTo(48),
          );
        }
        expect(tester.takeException(), isNull);
        await unmount(tester);
      });
    }
  }

  Finder hint() => find.byKey(const ValueKey('start-hint'));
  Future<void> wait(WidgetTester tester, Duration d) async {
    await tester.pump(d);
    await tester.pump(const Duration(milliseconds: 400)); // fade
  }

  testWidgets('"Tap Start to drive" shows for 4 s, and again after Stop', (
    tester,
  ) async {
    await mount(tester, Gamepad4ButtonPage(acquireControl: () async => 1));
    expect(hint(), findsOneWidget);

    await wait(tester, const Duration(seconds: 3));
    expect(hint(), findsOneWidget, reason: 'still within 4 s');
    await wait(tester, const Duration(seconds: 1));
    expect(hint(), findsNothing, reason: 'faded after 4 s');

    // Start hides it; Stop brings it back for another 4 s.
    await tester.tap(find.byType(ControlStartStopButton));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Emergency Stop'), findsOneWidget);
    expect(hint(), findsNothing);
    await tester.tap(find.byType(ControlStartStopButton));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Start control'), findsOneWidget);
    expect(hint(), findsOneWidget);
    await wait(tester, ControlStartHint.defaultShowFor);
    expect(hint(), findsNothing);

    await unmount(tester);
  });

  testWidgets('with animations off the hint stays until Start', (tester) async {
    await mount(
      tester,
      Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: Gamepad4ButtonPage(acquireControl: () async => 1),
        ),
      ),
    );
    await wait(tester, const Duration(seconds: 10));
    expect(hint(), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('wide screens keep the full Bluetooth wording', (tester) async {
    await mount(tester, const JoystickPage(), size: const Size(914, 411));

    final rows = tester.widget<GamepadControlRows>(
      find.byType(GamepadControlRows),
    );
    expect(rows.layout.rows, hasLength(1));
    expect(rows.layout.compactBle, isFalse);

    await unmount(tester);
  });

  test('short Bluetooth labels only shorten long wording', () {
    for (final kind in BlePresentationKind.values) {
      final state = BlePresentationState(kind);
      expect(state.shortLabel.length, lessThanOrEqualTo(state.label.length));
      expect(state.shortLabel.length, lessThanOrEqualTo(16));
    }
    expect(
      const BlePresentationState(BlePresentationKind.notConnected).shortLabel,
      'Not connected',
    );
  });
}
