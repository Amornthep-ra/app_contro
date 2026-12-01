// Control pages when the pad gets little or no room: no NaN sizes or
// positions, the buttons come back when there is room again, a dialog's
// keyboard does not squeeze the pad, and the layout editor neither throws
// nor saves NaN on a very short pad.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pb_controller/core/ui/gamepad_components.dart';
import 'package:pb_controller/core/ui/gamepad_edit_metrics.dart';
import 'package:pb_controller/core/widgets/control_input_gate.dart';
import 'package:pb_controller/core/widgets/control_page_mixin.dart';
import 'package:pb_controller/core/widgets/gamepad_edit_shared.dart';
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

Finder _byTypeName(String name) =>
    find.byWidgetPredicate((w) => w.runtimeType.toString() == name);

/// Joystick with both sticks and all four face buttons on the pad.
const _joyAllActive = [
  'joy_left',
  'joy_right',
  'btn_triangle',
  'btn_cross',
  'btn_square',
  'btn_circle',
];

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

  test('clampCentre: the middle when the range is upside down', () {
    expect(GamepadEditMetrics.clampCentre(5, 10, 4), 7);
    expect(GamepadEditMetrics.clampCentre(50, 10, 40), 40);
    expect(GamepadEditMetrics.clampCentre(20, 10, 40), 20);
  });

  test('Joystick face buttons: default layout with no room is finite', () {
    for (final size in const [Size(640, 0), Size(0, 360), Size.zero]) {
      final layout = buildDualClusterDefaultLayout(size, const [
        'R:triangle',
        'R:cross',
        'R:square',
        'R:circle',
      ]);
      expect(layout, hasLength(4));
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

  // Text x2 on a 640 px wide window: the editor's pad is 0, 14, 30 and 86 px
  // tall at these heights (the editor needs 32 px for a control; 86 px is
  // just above the 80 px from which Edit stores the fitted spots).
  for (final height in const [120.0, 148.0, 164.0, 220.0]) {
    testWidgets('Joystick: Edit on a ${height.toInt()} px window, then room '
        'again, saves a finite layout', (tester) async {
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({
        'joy_dual_active': jsonEncode(_joyAllActive),
      });
      const page = JoystickPage();
      await _pump(tester, page, Size(640, height));
      final state = tester.state(find.byType(JoystickPage)) as ControlPageMixin;
      state.toggleEdit();
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);
      expect(_nonFiniteBoxes(tester), isEmpty);

      // Room again: the face buttons do not overlap one another.
      tester.view.physicalSize = const Size(640, 360);
      await tester.pump(const Duration(milliseconds: 300));
      final items = _byTypeName('_EditableButtonItem');
      final rects = [
        for (var i = 0; i < items.evaluate().length; i++)
          tester.getRect(items.at(i)),
      ];
      expect(rects, hasLength(4));
      for (var i = 0; i < rects.length; i++) {
        for (var j = i + 1; j < rects.length; j++) {
          final a = rects[i];
          final b = rects[j];
          expect(
            (a.center - b.center).distance,
            greaterThanOrEqualTo((a.width + b.width) / 2 - 1),
            reason: 'face buttons $i and $j overlap: $a, $b',
          );
        }
      }

      // Move a stick (select, then drag) and press Done: both save.
      final stick = tester.getCenter(_byTypeName('_EditableJoystick').first);
      await tester.tapAt(stick);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.dragFrom(stick, const Offset(24, 0));
      await tester.pump(const Duration(milliseconds: 300));
      state.toggleEdit();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString('joy_dual_layout');
      expect(saved, isNotNull);
      final decoded = jsonDecode(saved!) as Map<String, dynamic>;
      for (final entry in decoded.entries) {
        final values = (entry.value as Map<String, dynamic>).values;
        expect(
          values.every((v) => (v as num).isFinite),
          isTrue,
          reason: '${entry.key}: ${entry.value}',
        );
      }

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 4));
    });
  }

  for (final variant in GamepadVariant.values) {
    testWidgets('${variant.name}: a drag goes on when the pad shrinks under '
        'it', (tester) async {
      addTearDown(tester.view.reset);
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(
        const MethodChannel('vibration'),
        (_) async => null,
      );
      addTearDown(
        () => messenger.setMockMethodCallHandler(
          const MethodChannel('vibration'),
          null,
        ),
      );
      tester.view.physicalSize = const Size(800, 400);
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(fontFamily: 'Roboto'),
          home: GamepadPage(variant: variant),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      // Pad buttons are 0 x 0 (not touchable) until their images decode.
      await tester.runAsync(() async {
        for (final e in find.byType(Image).evaluate()) {
          await precacheImage((e.widget as Image).image, e);
        }
      });
      await tester.pump();
      final state = tester.state(find.byType(GamepadPage)) as ControlPageMixin;
      state.toggleEdit();
      await tester.pump(const Duration(milliseconds: 300));

      // Select a button, start dragging it, then the window gets so short
      // that the editor's pad is 10 px tall (under 16 px: no room for the
      // button inside the edge margin).
      final button = tester.getCenter(_byTypeName('_EditableButton').at(1));
      await tester.tapAt(button);
      await tester.pump(const Duration(milliseconds: 300));
      final gesture = await tester.startGesture(button);
      await gesture.moveBy(const Offset(30, 0));
      await tester.pump();
      tester.view.physicalSize = const Size(800, 78);
      await tester.pump();
      await gesture.moveBy(const Offset(10, 5));
      await tester.pump();
      await gesture.up();
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(_nonFiniteBoxes(tester), isEmpty);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 4));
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
