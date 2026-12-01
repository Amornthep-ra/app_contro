import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pb_controller/core/ble/ble_manager.dart';
import 'package:pb_controller/core/ble/ble_presentation_state.dart';
import 'package:pb_controller/core/ui/ambient_motion.dart';
import 'package:pb_controller/core/ui/gamepad_components.dart';
import 'package:pb_controller/core/utils/orientation_utils.dart';
import 'package:pb_controller/core/widgets/connection_status_badge.dart';
import 'package:pb_controller/core/widgets/control_start_stop.dart';
import 'package:pb_controller/core/widgets/gamepad_appbar_controls.dart';
import 'package:pb_controller/core/widgets/gamepad_control_toolbar.dart';
import 'package:pb_controller/features/gamepad/gamepad_page.dart';
import 'package:pb_controller/features/joystick/joystick/presentation/joystick.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'support/gamepad_finders.dart';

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
    'four-button': () => const GamepadPage(variant: GamepadVariant.four),
    'eight-button': () => const GamepadPage(variant: GamepadVariant.eight),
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

      await unmount(tester);
    });
  }

  for (final mode in <String, Widget Function(Future<int?> Function())>{
    'four-button': (acquire) =>
        GamepadPage(variant: GamepadVariant.four, acquireControl: acquire),
    'eight-button': (acquire) =>
        GamepadPage(variant: GamepadVariant.eight, acquireControl: acquire),
    'joystick': (acquire) => JoystickPage(acquireControl: acquire),
  }.entries) {
    testWidgets('${mode.key}: Start turns into Emergency Stop', (tester) async {
      await mount(tester, mode.value(() async => 1));

      expect(find.bySemanticsLabel('Start control'), findsOneWidget);

      await tester.tap(find.byType(ControlStartStopButton));
      await tester.pumpAndSettle();

      expect(find.bySemanticsLabel('Emergency Stop'), findsOneWidget);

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
    await mount(tester, const GamepadPage(variant: GamepadVariant.four));
    expect(tester.getSize(find.byType(ControlStartStopButton)).height, 48);

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Saved layouts'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use'));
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

  /// Shows the page as if a robot were connected, until the test ends.
  void presentConnected() {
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
  }

  // No "Tap Start to drive" label under the toolbar any more: tapping a
  // pad control before Start says it in the notice instead.
  testWidgets('before Start, tapping the pad says "Tap Start to drive"', (
    tester,
  ) async {
    presentConnected();
    await mount(tester, const GamepadPage(variant: GamepadVariant.four));
    await tester.pumpAndSettle();
    expect(find.text('Tap Start to drive.'), findsNothing);

    await tester.tap(find.byType(GamepadPadHoldButton).first);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Tap Start to drive.'), findsOneWidget);
    // A hint, not a warning: ▶, not ⚠.
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('gamepad-notice')),
        matching: find.byIcon(Icons.play_arrow_rounded),
      ),
      findsOneWidget,
    );
    await tester.pump(const Duration(seconds: 4));
    await unmount(tester);
  });

  // With no robot, Start would only fail with "Connect your robot first",
  // so the hint says that at once and points at Bluetooth.
  for (final page in <String, Widget Function()>{
    '4 BTN': () => const GamepadPage(variant: GamepadVariant.four),
    'Joystick': () => const JoystickPage(),
  }.entries) {
    testWidgets('${page.key}: no robot, a locked tap points at Bluetooth', (
      tester,
    ) async {
      await mount(tester, page.value());
      await tester.tap(
        find.byKey(const ValueKey('control-locked-tap')),
        warnIfMissed: false,
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Tap Start to drive.'), findsNothing);
      expect(
        find.text('Connect your robot first. Tap Bluetooth at the top.'),
        findsOneWidget,
      );
      await unmount(tester);
    });
  }

  double noticeOpacity(WidgetTester tester) => tester
      .widget<FadeTransition>(
        find
            .ancestor(
              of: find.byKey(const ValueKey('gamepad-notice')),
              matching: find.byType(FadeTransition),
            )
            .first,
      )
      .opacity
      .value;

  // Tapping the locked pad again and again keeps one card up (no new
  // slide-in) and it leaves 2 s after the last tap.
  testWidgets('repeated locked taps: one card, 2 s after the last tap', (
    tester,
  ) async {
    presentConnected();
    await mount(tester, const GamepadPage(variant: GamepadVariant.four));
    final pad = find.byKey(const ValueKey('control-locked-tap'));
    await tester.tap(pad, warnIfMissed: false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(noticeOpacity(tester), 1);
    for (var i = 0; i < 2; i++) {
      await tester.pump(const Duration(milliseconds: 900));
      await tester.tap(pad, warnIfMissed: false);
      await tester.pump();
      // Still the same card, fully shown: not sliding in again.
      expect(find.byKey(const ValueKey('gamepad-notice')), findsOneWidget);
      expect(noticeOpacity(tester), 1);
    }
    await tester.pump(const Duration(milliseconds: 1900));
    expect(find.text('Tap Start to drive.'), findsOneWidget);
    // 2 s, then the 0.2 s slide out.
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Tap Start to drive.'), findsNothing);
    await unmount(tester);
  });

  // Shown again while sliding out: the card turns round and stays.
  testWidgets('the same notice again while it slides out stays up', (
    tester,
  ) async {
    await mount(tester, const GamepadPage(variant: GamepadVariant.four));
    final context = tester.element(find.byType(GamepadPage));
    void show() => showGamepadTopNotice(
      context,
      message: 'Hello robot.',
      duration: const Duration(seconds: 2),
      style: GamepadNoticeStyle.info,
    );
    show();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1000));
    await tester.pump(const Duration(milliseconds: 1000));
    await tester.pump(const Duration(milliseconds: 100)); // sliding out
    expect(noticeOpacity(tester), lessThan(1));
    show();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Hello robot.'), findsOneWidget);
    expect(noticeOpacity(tester), 1);
    await tester.pump(const Duration(milliseconds: 1500));
    expect(find.text('Hello robot.'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Hello robot.'), findsNothing);
    await unmount(tester);
  });

  testWidgets('Start takes the hint away at once', (tester) async {
    presentConnected();
    await mount(tester, const GamepadPage(variant: GamepadVariant.four));
    await tester.tap(
      find.byKey(const ValueKey('control-locked-tap')),
      warnIfMissed: false,
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Tap Start to drive.'), findsOneWidget);
    await tester.tap(find.byType(ControlStartStopButton));
    await tester.pump();
    expect(find.text('Tap Start to drive.'), findsNothing);
    await tester.pump(const Duration(seconds: 6));
    await unmount(tester);
  });

  testWidgets('Bluetooth takes the hint away at once', (tester) async {
    await mount(tester, const GamepadPage(variant: GamepadVariant.four));
    await tester.tap(
      find.byKey(const ValueKey('control-locked-tap')),
      warnIfMissed: false,
    );
    await tester.pump(const Duration(milliseconds: 300));
    const hint = 'Connect your robot first. Tap Bluetooth at the top.';
    expect(find.text(hint), findsOneWidget);
    await tester.tap(find.byType(ConnectionStatusBadge));
    await tester.pump();
    expect(find.text(hint), findsNothing);
    await tester.pump(const Duration(seconds: 1));
    await unmount(tester);
  });

  testWidgets('a locked tap gives one light haptic', (tester) async {
    await mount(tester, const GamepadPage(variant: GamepadVariant.four));
    final haptics = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          haptics.add(call.arguments);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await tester.tap(
      find.byKey(const ValueKey('control-locked-tap')),
      warnIfMissed: false,
    );
    await tester.pump();
    expect(haptics, ['HapticFeedbackType.lightImpact']);
    await tester.pump(const Duration(seconds: 1));
    await unmount(tester);
  });

  test('long notices stay 5 s, short ones 3 s', () {
    expect(
      gamepadNoticeDuration('Tap Start to drive.'),
      const Duration(seconds: 3),
    );
    expect(
      gamepadNoticeDuration(
        'The saved PIN does not work with this robot. '
        'Forget it in Bluetooth, then connect again.',
      ),
      const Duration(seconds: 5),
    );
  });

  // The notice sits 8 px under the toolbar, also when the toolbar wraps
  // to two rows (8 BTN at 640 px), so it never covers a toolbar control.
  for (final (name, size, rowCount) in [
    ('eight-button', const Size(800, 360), 1),
    ('eight-button', const Size(640, 360), 2),
  ]) {
    testWidgets('$name at ${size.width.toInt()} px: notice under the '
        '$rowCount-row toolbar', (tester) async {
      await mount(tester, modes[name]!(), size: size);
      final rows = tester.widget<GamepadControlRows>(
        find.byType(GamepadControlRows),
      );
      expect(rows.layout.rows, hasLength(rowCount));
      showGamepadTopNotice(
        tester.element(findGamepad(GamepadVariant.eight)),
        message: 'Tap Stop first, then open Bluetooth.',
        style: GamepadNoticeStyle.ble,
      );
      // Let the 200 ms slide-in finish.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      final notice = tester.getRect(
        find.byKey(const ValueKey('gamepad-notice')),
      );
      final bar = tester.getRect(find.byType(GamepadControlRows));
      expect(notice.top, greaterThanOrEqualTo(bar.bottom));
      expect(notice.top - bar.bottom, lessThan(24));
      await tester.pump(const Duration(seconds: 4));
      await unmount(tester);
    });
  }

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
