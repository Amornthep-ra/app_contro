import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pb_controller/core/ui/control_mode.dart';
import 'package:pb_controller/core/ui/control_mode_preference.dart';
import 'package:pb_controller/core/widgets/clean_widgets.dart';
import 'package:pb_controller/features/gamepad/control_mode_settings_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('control settings follows responsive section ordering', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    for (final size in <Size>[
      const Size(844, 390),
      const Size(640, 360),
      const Size(390, 844),
      const Size(360, 640),
      const Size(320, 568),
    ]) {
      for (final scale in <double>[1.0, 1.3, 2.0]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        await tester.pumpWidget(
          MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: ControlModeSettingsPage(
              mode: ControlMode.fourButton,
              onManageLayouts: () {},
            ),
          ),
        );
        await tester.pump();

        final modeRect = tester.getRect(
          find.byKey(const ValueKey('control-mode-section')),
        );
        final layoutRect = tester.getRect(
          find.byKey(const ValueKey('layout-section')),
        );
        final twoColumn = size.width - 24 >= 600 && scale <= 1.3;
        if (twoColumn) {
          expect(modeRect.top, layoutRect.top);
          expect(layoutRect.left - modeRect.right, closeTo(16, 0.1));
          expect(modeRect.width, closeTo(layoutRect.width, 0.1));
        } else if (scale > 1.3 || size.width > size.height) {
          expect(layoutRect.top, lessThan(modeRect.top));
        } else {
          expect(modeRect.top, lessThan(layoutRect.top));
        }

        expect(
          tester
              .widget<SingleChildScrollView>(find.byType(SingleChildScrollView))
              .scrollDirection,
          Axis.vertical,
        );
        if ((size == const Size(844, 390) || size == const Size(640, 360)) &&
            scale == 1.0) {
          expect(find.text('Edit layout').hitTestable(), findsOneWidget);
          expect(find.text('Saved layouts').hitTestable(), findsOneWidget);
        }
        // "4 buttons" / "8 buttons" under Gamepad: 48 px targets, one row.
        final four = tester.getRect(find.bySemanticsLabel('4 buttons'));
        final eight = tester.getRect(find.bySemanticsLabel('8 buttons'));
        expect(four.height, greaterThanOrEqualTo(48));
        expect(eight.height, greaterThanOrEqualTo(48));
        expect(four.top, eight.top);
        // Back, the mode rows and the layout rows are 48 px or more.
        expect(
          tester.getSize(find.bySemanticsLabel('Back')).height,
          greaterThanOrEqualTo(48),
        );
        for (final label in [
          RegExp(r'^Gamepad[.,]'),
          RegExp(r'^Joystick[.,]'),
          RegExp('^Edit layout'),
          RegExp('^Saved layouts'),
        ]) {
          expect(
            tester.getSize(find.bySemanticsLabel(label)).height,
            greaterThanOrEqualTo(48),
            reason: label.pattern,
          );
        }
        if (twoColumn) {
          // The two columns' first cards start level.
          final cards = find.byType(CleanCard);
          final modeCard = tester.getRect(
            find.descendant(
              of: find.byKey(const ValueKey('control-mode-section')),
              matching: cards,
            ),
          );
          final layoutCard = tester.getRect(
            find
                .descendant(
                  of: find.byKey(const ValueKey('layout-section')),
                  matching: cards,
                )
                .first,
          );
          expect(layoutCard.top, closeTo(modeCard.top, 0.5));
        }
        expect(tester.takeException(), isNull);
      }
    }
  });

  Future<ControlModeSettingsResult?> pickAndGoBack(
    WidgetTester tester, {
    required ControlMode from,
    required List<String> taps,
  }) async {
    tester.view.physicalSize = const Size(800, 360);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    ControlModeSettingsResult? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              result = await Navigator.of(context).push(
                controlModeSettingsRoute(mode: from, onManageLayouts: () {}),
              );
            },
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    for (final label in taps) {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.bySemanticsLabel('Back'));
    await tester.pumpAndSettle();
    return result;
  }

  testWidgets('a Gamepad layout picks Gamepad in that layout', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final result = await pickAndGoBack(
      tester,
      from: ControlMode.joystick,
      taps: ['8 buttons'],
    );
    expect(result?.mode, ControlMode.eightButton);
  });

  testWidgets('from Joystick, Gamepad offers the layout used last', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await ControlModePreference.save(ControlMode.eightButton);
    await ControlModePreference.save(ControlMode.joystick);
    expect(
      await ControlModePreference.loadLastGamepad(),
      ControlMode.eightButton,
    );
    final result = await pickAndGoBack(
      tester,
      from: ControlMode.joystick,
      taps: ['Gamepad'],
    );
    expect(result?.mode, ControlMode.eightButton);
  });

  testWidgets('Joystick, then Gamepad again, keeps the layout picked', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final result = await pickAndGoBack(
      tester,
      from: ControlMode.eightButton,
      taps: ['Joystick', 'Gamepad'],
    );
    expect(result?.mode, ControlMode.eightButton);
  });
}
