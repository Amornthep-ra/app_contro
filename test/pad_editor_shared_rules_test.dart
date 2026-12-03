// The layout editor works the same way on 4 buttons, 8 buttons and Joystick
// (docs/EDITOR_MERGE_PLAN.md, D2).
import 'dart:io';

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

  Future<void> openEditor(
    WidgetTester tester,
    Widget page, {
    Map<String, Object> saved = const {},
    Size size = const Size(914, 411),
  }) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('vibration'),
          (call) async => call.method == 'hasVibrator' ? true : null,
        );
    SharedPreferences.setMockInitialValues(saved);
    OrientationUtils.resetForTesting();
    BleManager.instance.setTrafficMode(BleTrafficMode.textCommand);
    tester.view.physicalSize = size;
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
        await tool(tester, 'Grid');
        final grid = tester.getRect(
          find.byKey(const ValueKey('gamepad-edit-grid')),
        );
        await tool(tester, 'Grid');

        // Control 1 to a row 3 px below a grid line, away from any other.
        final isStick = control(tester, 1).height > 120;
        final gridLine =
            grid.top + GamepadEditMetrics.gridStep * (isStick ? 8 : 11);
        final row = gridLine + 3;
        await tester.tapAt(control(tester, 1).center);
        await tester.pumpAndSettle();
        var gesture = await dragTo(
          tester,
          1,
          Offset(control(tester, 1).center.dx, row),
        );
        await gesture.up();
        await tester.pumpAndSettle();
        expect(control(tester, 1).center.dy, moreOrLessEquals(row));

        // Control 0 next to it, 2 px off that row.
        await tester.tapAt(control(tester, 0).center);
        await tester.pumpAndSettle();
        final target = Offset(grid.center.dx - 37, row + 2);
        gesture = await dragTo(tester, 0, target);
        expect(tester.getCenter(findSelectedVisual).dy, moreOrLessEquals(row));
        await gesture.up();
        await tester.pumpAndSettle();
        await tool(tester, 'Undo');

        await tool(tester, 'Grid');
        await tester.tapAt(control(tester, 0).center);
        await tester.pumpAndSettle();
        gesture = await dragTo(tester, 0, target);
        expect(
          tester.getCenter(findSelectedVisual).dy,
          moreOrLessEquals(gridLine),
        );
        await gesture.up();
        await tester.pumpAndSettle();
        await close(tester);
      });

      for (final size in const [
        Size(914, 411),
        Size(844, 390),
        Size(800, 360),
        Size(667, 375),
        Size(640, 360),
      ]) {
        testWidgets(
          '${size.width.toInt()} px wide with the Grid on: a nudge or a '
          'pinch never throws a control away',
          (tester) async {
            await openEditor(tester, pad.value(), size: size);
            await tool(tester, 'Grid');
            for (var i = 0; i < findEditControls.evaluate().length; i++) {
              await tester.tapAt(control(tester, i).center);
              await tester.pumpAndSettle();
              final before = control(tester, i);

              final at = before.center;
              final nudge = await tester.startGesture(at);
              await nudge.moveBy(const Offset(40, 0));
              await nudge.moveBy(const Offset(1, 0));
              await nudge.up();
              await tester.pumpAndSettle();
              expect(
                (control(tester, i).center - at).distance,
                lessThan(GamepadEditMetrics.gridStep),
                reason: 'nudge $i',
              );
              await tool(tester, 'Undo');
              await tester.tapAt(control(tester, i).center);
              await tester.pumpAndSettle();

              final a = await tester.startGesture(
                at - const Offset(10, 0),
                pointer: 21,
              );
              final b = await tester.startGesture(
                at + const Offset(10, 0),
                pointer: 22,
              );
              for (final spread in [25.0, 32.0, 40.0, 60.0]) {
                await a.moveTo(at - Offset(spread, 0));
                await b.moveTo(at + Offset(spread, 0));
                await tester.pump();
              }
              await a.up();
              await b.up();
              await tester.pumpAndSettle();
              expect(
                (control(tester, i).center - at).distance,
                lessThan(GamepadEditMetrics.gridStep),
                reason: 'pinch $i',
              );
              await tool(tester, 'Undo');
            }
            await close(tester);
          },
        );
      }

      for (final how in ['letting go', 'Lock', 'Done']) {
        testWidgets('dragged over another control: follows the finger, and '
            '$how puts it on the nearest free spot', (tester) async {
          await openEditor(tester, pad.value());
          await tester.tapAt(control(tester, 0).center);
          await tester.pumpAndSettle();
          final other = control(tester, 1);
          final finger = other.center + const Offset(8, -12);

          final gesture = await dragTo(tester, 0, finger);
          final held = tester.getRect(findSelectedVisual);
          expect((held.center - finger).distance, lessThan(12));
          expect(find.text("Buttons can't overlap."), findsNothing);

          if (how != 'letting go') {
            await tester.tap(find.byTooltip(how), pointer: 9);
            await tester.pump();
          }
          await gesture.up();
          await tester.pumpAndSettle();
          if (how == 'Done') {
            await tester.tap(find.byTooltip('Settings'));
            await tester.pumpAndSettle();
            await tester.tap(find.text('Edit layout'));
            await tester.pumpAndSettle();
            await tester.pumpAndSettle();
          }

          final rects = [
            for (var i = 0; i < findEditControls.evaluate().length; i++)
              control(tester, i),
          ];
          double gap(Rect a, Rect b) =>
              (a.center - b.center).distance - a.width / 2 - b.width / 2;
          for (final rect in rects.skip(1)) {
            expect(gap(rects.first, rect), greaterThan(5.9));
          }
          // Next to the control it was held over, which did not move.
          expect(rects[1], other);
          expect(
            (rects.first.center - finger).distance,
            lessThan(other.width + held.width),
          );
          await close(tester);
        });
      }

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

  testWidgets('buttons saved too close together cannot be left too close', (
    tester,
  ) async {
    await openEditor(
      tester,
      const GamepadPage(variant: GamepadVariant.eight),
      saved: {
        'gp8_active_left': '["L:up","L:down"]',
        'gp8_active_right': '[]',
        // 1 px apart: 103.9 px between the centres of 102.9 px buttons.
        'gp8_layout_all':
            '{"L:up":{"cx":0.4,"cy":0.5,"size":0.3},'
            '"L:down":{"cx":${0.4 + 103.9 / 898},"cy":0.5,"size":0.3}}',
      },
    );
    double gap() =>
        (control(tester, 0).center - control(tester, 1).center).distance -
        control(tester, 0).width;
    expect(gap(), inInclusiveRange(.5, 1.5));
    await tester.tapAt(control(tester, 0).center);
    await tester.pumpAndSettle();
    final other = control(tester, 1);
    // To its other side, 2.5 px away.
    final gesture = await dragTo(
      tester,
      0,
      other.center + Offset(other.width + 2.5, 0),
    );
    await gesture.up();
    await tester.pumpAndSettle();
    expect(gap(), greaterThan(5.9));
    await close(tester);
  });
}
