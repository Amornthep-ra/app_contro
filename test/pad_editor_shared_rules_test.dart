// The layout editor works the same way on 4 buttons, 8 buttons and Joystick
// (docs/EDITOR_MERGE_PLAN.md, D2).
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pb_controller/core/ble/ble_manager.dart';
import 'package:pb_controller/core/ui/gamepad_edit_metrics.dart';
import 'package:pb_controller/core/utils/orientation_utils.dart';
import 'package:pb_controller/core/widgets/gamepad_edit_shared.dart';
import 'package:pb_controller/features/gamepad/gamepad_page.dart';
import 'package:pb_controller/features/joystick/joystick/presentation/joystick.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/gamepad_finders.dart';

final _pads = <String, Widget Function()>{
  '4 buttons': () => const GamepadPage(variant: GamepadVariant.four),
  '8 buttons': () => const GamepadPage(variant: GamepadVariant.eight),
  'Joystick': () => const JoystickPage(),
};

void main() {
  Future<void> openEditor(WidgetTester tester, Widget page) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('vibration'),
          (call) async => call.method == 'hasVibrator' ? true : null,
        );
    SharedPreferences.setMockInitialValues(const {});
    OrientationUtils.resetForTesting();
    BleManager.instance.setTrafficMode(BleTrafficMode.textCommand);
    tester.view.physicalSize = const Size(914, 411);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: page));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit layout'));
    await tester.pumpAndSettle();
    await tester.pumpAndSettle();
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 4));
  }

  Rect control(WidgetTester tester, int i) => tester.getRect(
    find.descendant(
      of: findEditControls.at(i),
      matching: find.byType(GamepadEditSelectionVisual),
    ),
  );

  Future<void> tool(WidgetTester tester, String name) async {
    await tester.tap(find.byTooltip(name));
    await tester.pumpAndSettle();
  }

  /// Starts dragging control [i] so that its centre would be at [target].
  Future<TestGesture> dragTo(WidgetTester tester, int i, Offset target) async {
    final at = control(tester, i).center;
    final gesture = await tester.startGesture(at);
    // The drag counts from where it is recognised.
    await gesture.moveTo(at + const Offset(40, 0));
    await gesture.moveTo(target + const Offset(40, 0));
    await tester.pump();
    return gesture;
  }

  for (final pad in _pads.entries) {
    group(pad.key, () {
      testWidgets('two fingers resize the selected control', (tester) async {
        await openEditor(tester, pad.value());
        await tester.tapAt(control(tester, 0).center);
        await tester.pumpAndSettle();
        final before = control(tester, 0);
        final at = before.center;
        final a = await tester.startGesture(
          at - const Offset(36, 0),
          pointer: 11,
        );
        final b = await tester.startGesture(
          at + const Offset(36, 0),
          pointer: 12,
        );
        // Two fingers count as a pinch after 18 px each.
        for (final spread in [28.0, 20.0, 16.0, 12.0]) {
          await a.moveTo(at - Offset(spread, 0));
          await b.moveTo(at + Offset(spread, 0));
          await tester.pump();
        }
        await a.up();
        await b.up();
        await tester.pumpAndSettle();
        expect(control(tester, 0).width, lessThan(before.width - 5));

        await tool(tester, 'Undo');
        expect(control(tester, 0).width, moreOrLessEquals(before.width));
        await close(tester);
      });

      testWidgets('a control lines up with another, not with the Grid on', (
        tester,
      ) async {
        await openEditor(tester, pad.value());
        await tester.tapAt(control(tester, 0).center);
        await tester.pumpAndSettle();
        // A free spot near the middle of the pad, 3 px off control 1's row.
        final row = control(tester, 1).center.dy;
        final target = Offset(914 / 2 - 37, row + 3);

        var gesture = await dragTo(tester, 0, target);
        expect(control(tester, 0).center.dy, moreOrLessEquals(row));
        await gesture.up();
        await tester.pumpAndSettle();
        await tool(tester, 'Undo');

        await tool(tester, 'Grid');
        final grid = tester.getRect(
          find.byKey(const ValueKey('gamepad-edit-grid')),
        );
        gesture = await dragTo(tester, 0, target);
        final y = control(tester, 0).center.dy - grid.top;
        final cell = y / GamepadEditMetrics.gridStep;
        expect(
          (cell - cell.round()).abs() < .01 ||
              (y - grid.height / 2).abs() < .01,
          isTrue,
          reason: 'on the grid or the middle, was $y',
        );
        await gesture.up();
        await tester.pumpAndSettle();
        await close(tester);
      });

      testWidgets('Undo also undoes Lock', (tester) async {
        await openEditor(tester, pad.value());
        await tester.tapAt(control(tester, 0).center);
        await tester.pumpAndSettle();
        await tool(tester, 'Lock');
        expect(find.byTooltip('Unlock'), findsOneWidget);
        await tool(tester, 'Undo');
        // Undo may clear the selection, so pick the control again.
        await tester.tapAt(control(tester, 0).center);
        await tester.pumpAndSettle();
        expect(find.byTooltip('Lock'), findsOneWidget);
        await close(tester);
      });
    });
  }
}
