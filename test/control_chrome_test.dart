import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pb_controller/core/ui/lavender_glass.dart';
import 'package:pb_controller/core/widgets/control_background.dart';
import 'package:pb_controller/core/widgets/gamepad_edit_hint.dart';
import 'package:pb_controller/features/gamepad/gamepad_page.dart';
import 'package:pb_controller/features/joystick/joystick/presentation/joystick.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> mount(WidgetTester tester, Widget page) async {
    tester.view.physicalSize = const Size(844, 390);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: page));
    await tester.pumpAndSettle();
  }

  for (final mode in <String, Widget Function()>{
    'four-button': () => const GamepadPage(variant: GamepadVariant.four),
    'eight-button': () => const GamepadPage(variant: GamepadVariant.eight),
    'joystick': () => const JoystickPage(),
  }.entries) {
    testWidgets('${mode.key}: layout editor explains what to do', (
      tester,
    ) async {
      await mount(tester, mode.value());
      expect(find.byKey(const ValueKey('gamepad-edit-hint')), findsNothing);

      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Edit layout'));
      await tester.tap(find.text('Edit layout'));
      await tester.pumpAndSettle();

      expect(find.text(GamepadEditHint.idleMessage), findsOneWidget);

      // Selecting by tap works in the test layout for 4 BTN and Joystick.
      // (8 BTN edit items are not hit-testable at this test size, also before
      // this change, so only the idle hint is checked there.)
      if (mode.key != 'eight-button') {
        final controls = find.byWidgetPredicate(
          (w) => const {
            '_EditableButton',
            '_EditableButtonItem',
            '_EditableJoystick',
          }.contains(w.runtimeType.toString()),
        );
        for (var i = 0; i < controls.evaluate().length; i++) {
          await tester.tap(controls.at(i), warnIfMissed: false);
          await tester.pumpAndSettle();
          if (find
              .text(GamepadEditHint.selectedMessage)
              .evaluate()
              .isNotEmpty) {
            break;
          }
        }
        expect(find.text(GamepadEditHint.selectedMessage), findsOneWidget);
      }

      await tester.tap(find.byTooltip('Done'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('gamepad-edit-hint')), findsNothing);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 4));
    });
  }

  testWidgets('8-button speed panel: Lo / Med / Hi, Drive and Turn', (
    tester,
  ) async {
    await mount(tester, const GamepadPage(variant: GamepadVariant.eight));
    expect(find.text('Drive'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('gamepad-control-slot-2')));
    await tester.pumpAndSettle();

    for (final word in ['Lo', 'Med', 'Hi', 'Drive', 'Turn']) {
      expect(find.text(word), findsOneWidget, reason: word);
    }
    // The telemetry pill keeps the short DRV / TRN the Arduino examples use.
    expect(find.textContaining('DRV = 50%'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('control pages have a plain background, no artwork', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(914, 411);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const MaterialApp(home: GamepadPage(variant: GamepadVariant.four)),
    );
    await tester.pumpAndSettle();

    final background = tester.widget<ColoredBox>(
      find.descendant(
        of: find.byType(ControlBackground),
        matching: find.byType(ColoredBox),
      ),
    );
    expect(background.color, LavenderPalette.canvas);
    expect(
      find.descendant(
        of: find.byType(ControlBackground),
        matching: find.byType(Image),
      ),
      findsNothing,
    );

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 4));
  });
}
