// Control pages when the pad gets little or no room: no NaN sizes or
// positions, the buttons come back when there is room again, and a
// dialog's keyboard does not squeeze the pad.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pb_controller/core/ui/gamepad_components.dart';
import 'package:pb_controller/core/widgets/control_input_gate.dart';
import 'package:pb_controller/features/gamepad/gamepad_page.dart';
import 'package:pb_controller/features/gamepad/gamepad_variant.dart';
import 'package:pb_controller/features/joystick/joystick/presentation/joystick.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Every laid-out box with a size or offset that is not a finite number.
List<String> _nonFiniteBoxes(WidgetTester tester) {
  final bad = <String>[];
  void visit(RenderObject object) {
    if (object is RenderBox && object.hasSize) {
      final data = object.parentData;
      final offset = data is BoxParentData ? data.offset : Offset.zero;
      if (!object.size.width.isFinite ||
          !object.size.height.isFinite ||
          !offset.dx.isFinite ||
          !offset.dy.isFinite) {
        bad.add('${object.runtimeType} ${object.size} $offset');
      }
    }
    object.visitChildren(visit);
  }

  for (final view in tester.binding.renderViews) {
    visit(view);
  }
  return bad;
}

Future<void> _pump(WidgetTester tester, Widget page, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(fontFamily: 'Roboto'),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: const TextScaler.linear(2)),
        child: child!,
      ),
      home: page,
    ),
  );
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  setUpAll(() async {
    // Real glyph widths, so the toolbar takes its real height.
    final loader = FontLoader('Roboto');
    for (final path in const [
      'assets/fonts/Roboto/static/Roboto-Regular.ttf',
      'assets/fonts/Roboto/static/Roboto-Bold.ttf',
    ]) {
      loader.addFont(
        Future.value(ByteData.view(File(path).readAsBytesSync().buffer)),
      );
    }
    await loader.load();
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final variant in GamepadVariant.values) {
    test('${variant.name}: default layout on a pad with no room is finite', () {
      final spec = GamepadVariantSpec.of(variant);
      for (final size in const [Size(640, 0), Size(0, 360), Size.zero]) {
        final ids = [for (final g in spec.groups) ...g.ids];
        final layout = spec.defaultLayout(size, ids);
        expect(layout, isNotEmpty);
        for (final entry in layout.entries) {
          final l = entry.value;
          expect(
            [l.cx, l.cy, l.size].every((v) => v.isFinite),
            isTrue,
            reason: '${entry.key} at $size: ${l.cx}, ${l.cy}, ${l.size}',
          );
        }
      }
    });
  }

  for (final mode in <String, Widget Function()>{
    '4 BTN': () => const GamepadPage(variant: GamepadVariant.four),
    '8 BTN': () => const GamepadPage(variant: GamepadVariant.eight),
    'Joystick': () => const JoystickPage(),
  }.entries) {
    testWidgets('${mode.key}: a pad with no room has no NaN, and comes back', (
      tester,
    ) async {
      addTearDown(tester.view.reset);
      final page = mode.value();

      // Text x2 on a 640 x 120 window: the toolbar takes all the height.
      await _pump(tester, page, const Size(640, 120));
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byType(ControlInputGate)).height, 0);
      expect(_nonFiniteBoxes(tester), isEmpty);

      // Room again: every pad button is back inside the pad.
      await _pump(tester, page, const Size(640, 360));
      expect(tester.takeException(), isNull);
      expect(_nonFiniteBoxes(tester), isEmpty);
      final pad = tester.getRect(find.byType(ControlInputGate));
      expect(pad.height, greaterThan(100));
      if (mode.key != 'Joystick') {
        final buttons = find.byType(GamepadImageHoldButton);
        expect(buttons, findsWidgets);
        for (final button in buttons.evaluate()) {
          final box = button.renderObject! as RenderBox;
          final centre = box.localToGlobal(box.size.center(Offset.zero));
          expect(pad.contains(centre), isTrue, reason: '$centre in $pad');
        }
      }

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 4));
    });

    testWidgets('${mode.key}: a keyboard over the page leaves the pad alone', (
      tester,
    ) async {
      addTearDown(tester.view.reset);
      final page = mode.value();
      await _pump(tester, page, const Size(640, 360));
      final before = tester.getRect(find.byType(ControlInputGate));

      // A dialog's keyboard (e.g. the PIN dialog) covers the bottom 200 px.
      tester.view.viewInsets = const FakeViewPadding(bottom: 200);
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);
      expect(tester.getRect(find.byType(ControlInputGate)), before);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 4));
    });
  }
}
