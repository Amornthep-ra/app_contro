// Locks what the layout editor does on every pad, step by step: where each
// control ends up, what is highlighted, the guides, and what is saved
// (docs/EDITOR_MERGE_PLAN.md, E0).
//
// The steps live in test/fixtures/pad_editor_trace.json. Regenerate only on
// purpose, and read the difference:
//   flutter test test/pad_editor_parity_test.dart \
//     --dart-define=UPDATE_PAD_EDITOR=true
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pb_controller/core/ble/ble_manager.dart';
import 'package:pb_controller/core/utils/orientation_utils.dart';
import 'package:pb_controller/core/widgets/editable_pad_control.dart';
import 'package:pb_controller/core/widgets/gamepad_controls_sheet.dart';
import 'package:pb_controller/core/widgets/gamepad_edit_hint.dart';
import 'package:pb_controller/core/widgets/gamepad_edit_shared.dart';
import 'package:pb_controller/core/widgets/gamepad_edit_toolbar.dart';
import 'package:pb_controller/features/gamepad/gamepad_page.dart';
import 'package:pb_controller/features/joystick/joystick/presentation/joystick.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/gamepad_finders.dart';

const _update = bool.fromEnvironment('UPDATE_PAD_EDITOR');
const _fixture = 'test/fixtures/pad_editor_trace.json';

/// Pad name → page, saved data to start from, and a choice of its Buttons
/// sheet to switch on and off.
final _pads = <String, (Widget Function(), Map<String, Object>, String)>{
  'four': (
    () => const GamepadPage(variant: GamepadVariant.four),
    const {},
    'Forward',
  ),
  'eight': (
    () => const GamepadPage(variant: GamepadVariant.eight),
    const {},
    'Triangle',
  ),
  'joystick': (
    () => const JoystickPage(),
    const {
      'joy_dual_active': '["joy_left","joy_right","btn_triangle","btn_cross"]',
    },
    'Circle',
  ),
};

const _sizes = <Size>[Size(914, 411), Size(640, 360)];

/// One per control, on every pad.
final _controls = find.byType(GamepadEditSelectionVisual);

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

/// Plays the editor and writes down what it shows after each step.
class _Recorder {
  _Recorder(this.tester);

  final WidgetTester tester;
  final List<String> steps = [];
  String _saved = '';

  /// Ids in drawing order while nothing is dragged (a dragged control is
  /// drawn last).
  List<String> _ids = [];
  List<String> get ids {
    final now = [
      for (final c in tester.widgetList<EditablePadControl>(findEditControls))
        c.id,
    ];
    final dragging = tester
        .widget<GamepadEditHint>(find.byType(GamepadEditHint))
        .dragging;
    if (dragging && setEquals(now.toSet(), _ids.toSet())) return _ids;
    return _ids = now;
  }

  Finder control(int i) => findEditVisual(ids[i]);
  Offset centre(int i) => tester.getCenter(control(i));
  int get count => _controls.evaluate().length;

  static String _n(double v) => v.toStringAsFixed(1);

  Future<void> note(String step) async {
    final controls = [
      for (var i = 0; i < count; i++)
        () {
          final rect = tester.getRect(control(i));
          final v = tester.widget<GamepadEditSelectionVisual>(control(i));
          return '${_n(rect.center.dx)},${_n(rect.center.dy)}'
              '/${_n(rect.width)}'
              '${v.selected ? ' sel' : ''}${v.dimmed ? ' dim' : ''}'
              '${v.warning ? ' WARN' : ''}';
        }(),
    ];
    final bar = tester.widget<GamepadEditToolbar>(
      find.byType(GamepadEditToolbar),
    );
    final hint = tester.widget<GamepadEditHint>(find.byType(GamepadEditHint));
    final guides = [
      for (final paint in tester.widgetList<CustomPaint>(
        find.byType(CustomPaint),
      ))
        if (paint.painter case final GamepadEditAlignmentGuidesPainter p)
          if (p.showVertical || p.showHorizontal)
            '${p.showVertical ? 'v${p.verticalX?.toStringAsFixed(3)}' : ''}'
                '${p.showHorizontal ? 'h${p.horizontalY?.toStringAsFixed(3)}' : ''}'
                '#${p.color.toARGB32().toRadixString(16)}',
    ];
    final flags = [
      if (bar.canUndo) 'undo',
      if (bar.canRedo) 'redo',
      if (bar.selectedLocked) 'locked',
      if (hint.dragging) 'dragging',
      if (guides.isNotEmpty) 'guides ${guides.join(' ')}',
    ];
    final prefs = await SharedPreferences.getInstance();
    final saved = [
      for (final key in prefs.getKeys().toList()..sort())
        if (key.contains('_layout') || key.contains('_active'))
          '$key=${_rounded(prefs.getString(key)!)}',
    ].join('; ');
    steps.add(
      '$step | ${controls.join('  ')} | ${flags.join(' ')}'
      '${saved == _saved ? '' : ' | saved $saved'}',
    );
    _saved = saved;
    expect(tester.takeException(), isNull, reason: step);
  }

  /// Saved positions to 4 decimals, so a different order of the same sum
  /// does not count as a change.
  static String _rounded(String json) => json.replaceAllMapped(
    RegExp(r'\d+\.\d+'),
    (m) => double.parse(m[0]!).toStringAsFixed(4),
  );

  Future<void> tool(String name, {bool record = true}) async {
    await tester.tap(find.byTooltip(name));
    await tester.pumpAndSettle();
    if (record) await note(name);
  }

  Future<void> select(int i) async {
    await tester.tapAt(centre(i));
    await tester.pumpAndSettle();
  }

  /// Drags control [i] through [targets] (where its centre should go) and
  /// notes every stop.
  Future<void> drag(int i, Map<String, Offset> targets, String name) async {
    final gesture = await tester.startGesture(centre(i));
    var finger = centre(i);
    Future<void> by(Offset delta) async {
      finger += delta;
      await gesture.moveTo(finger);
      await tester.pump(const Duration(milliseconds: 16));
    }

    // Past the touch slop, then back.
    await by(const Offset(40, 0));
    await by(const Offset(1, 0));
    final start = finger - centre(i);
    for (final target in targets.entries) {
      finger = target.value + start;
      await gesture.moveTo(finger);
      await tester.pump(const Duration(milliseconds: 16));
      await note('$name ${target.key}');
    }
    await gesture.up();
    await tester.pumpAndSettle();
    await note('$name end');
  }
}

void main() {
  setUpAll(_loadRoboto);

  final recorded = <String, List<String>>{};
  final expected = _update
      ? const <String, dynamic>{}
      : jsonDecode(File(_fixture).readAsStringSync()) as Map<String, dynamic>;

  tearDownAll(() {
    if (!_update) return;
    File(_fixture).writeAsStringSync(
      '${const JsonEncoder.withIndent(' ').convert(recorded)}\n',
    );
  });

  for (final pad in _pads.entries) {
    for (final size in _sizes) {
      final name = '${pad.key} ${size.width.toInt()}x${size.height.toInt()}';
      testWidgets('$name: the editor does what it did', (tester) async {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(
              const MethodChannel('vibration'),
              (call) async => call.method == 'hasVibrator' ? true : null,
            );
        final (build, saved, choice) = pad.value;
        SharedPreferences.setMockInitialValues(saved);
        OrientationUtils.resetForTesting();
        BleManager.instance.setTrafficMode(BleTrafficMode.textCommand);
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(MaterialApp(home: build()));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Settings'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Edit layout'));
        await tester.pumpAndSettle();
        await tester.pumpAndSettle();

        final r = _Recorder(tester);
        await r.note('open');

        // Grid on: the pad's box, and dragging snaps to it.
        await r.tool('Grid', record: false);
        final box = tester.getRect(
          find.byKey(const ValueKey('gamepad-edit-grid')),
        );
        final c = box.center;
        await r.select(0);
        await r.drag(0, {
          'free': Offset(c.dx - 70, c.dy + 37),
          'centre': c + const Offset(6, -52),
        }, 'grid drag');
        await r.tool('Undo');
        await r.tool('Grid', record: false);

        // Every control: centre guides, edges, lining up, a neighbour.
        for (var i = 0; i < r.count; i++) {
          await r.select(i);
          await r.note('select $i');
          final other = r.centre((i + 1) % r.count);
          await r.drag(i, {
            'centre x+4': c + const Offset(4, 44),
            'centre x+9': c + const Offset(9, -44),
            'centre x+14': c + const Offset(14, 44),
            'centre x+25': c + const Offset(25, -44),
            'centre y+4': c + const Offset(-60, 4),
            'centre y+9': c + const Offset(-60, 9),
            'in line x': Offset(other.dx + 3, c.dy + 61),
            'in line y': Offset(c.dx - 47, other.dy + 3),
            'left': Offset(box.left - 50, c.dy),
            'top': Offset(c.dx - 80, box.top - 50),
            'corner': box.bottomRight + const Offset(50, 50),
            'neighbour': other + const Offset(5, 5),
            'near': other - const Offset(90, 0),
          }, 'drag $i');
          await r.tool('Undo');
        }

        // Size: two fingers, then − and + to their limits.
        for (final i in [0, r.count - 1]) {
          await r.select(i);
          final at = r.centre(i);
          final a = await tester.startGesture(
            at - const Offset(10, 0),
            pointer: 11,
          );
          final b = await tester.startGesture(
            at + const Offset(10, 0),
            pointer: 12,
          );
          for (final spread in [30.0, 34.0, 60.0, 12.0, 4.0]) {
            await a.moveTo(at - Offset(spread, 0));
            await b.moveTo(at + Offset(spread, 0));
            await tester.pump(const Duration(milliseconds: 16));
            await r.note('pinch $i $spread');
          }
          await a.up();
          await b.up();
          await tester.pumpAndSettle();
          await r.note('pinch $i end');

          for (var n = 0; n < 25; n++) {
            await r.tool('Decrease size', record: n < 2 || n == 24);
          }
          for (var n = 0; n < 40; n++) {
            await r.tool('Increase size', record: n < 2 || n == 39);
          }
          // The warning glow ends by itself (or not).
          await tester.pump(const Duration(seconds: 2));
          await tester.pumpAndSettle();
          await r.note('size $i later');
        }
        for (var n = 0; n < 3; n++) {
          await r.tool('Undo');
        }
        await r.tool('Redo');

        // Lock.
        await r.select(0);
        await r.tool('Lock');
        await r.drag(0, {'locked': c}, 'drag locked');
        await r.tool('Undo');
        await r.tool('Redo');
        await r.select(1);
        await r.note('select next to locked');

        // Delete, and bring one back from the Buttons sheet.
        await r.tool('Delete');
        await r.tool('Undo');
        await r.tool('Redo');
        await tester.tap(find.byTooltip('Buttons'));
        await tester.pumpAndSettle();
        for (var n = 0; n < 2; n++) {
          await tester.ensureVisible(find.text(choice));
          await tester.tap(find.text(choice));
          await tester.pumpAndSettle();
          await r.note('$choice $n');
        }
        await tester.tap(
          find.descendant(
            of: find.byType(GamepadControlsSheet),
            matching: find.text('Done'),
          ),
        );
        await tester.pumpAndSettle();

        // A second finger on another control while the first one drags.
        await r.select(0);
        if (find.byTooltip('Unlock').evaluate().isNotEmpty) {
          await r.tool('Unlock');
        }
        final first = await tester.startGesture(r.centre(0), pointer: 21);
        await first.moveBy(const Offset(40, 0));
        await first.moveBy(const Offset(5, 0));
        await tester.pump();
        await r.note('two fingers: first');
        final second = await tester.startGesture(r.centre(1), pointer: 22);
        await second.moveBy(const Offset(0, 40));
        await second.moveBy(const Offset(0, 5));
        await tester.pump();
        await r.note('two fingers: second');
        await first.moveBy(const Offset(10, 0));
        await tester.pump();
        await r.note('two fingers: first again');
        await first.up();
        await tester.pump();
        await r.note('two fingers: first up');
        await second.up();
        await tester.pumpAndSettle();
        await r.note('two fingers: end');

        // Delete while a finger still drags the control.
        await r.select(0);
        final held = await tester.startGesture(r.centre(0), pointer: 31);
        await held.moveBy(const Offset(40, 0));
        await held.moveBy(const Offset(5, 0));
        await tester.pump();
        await r.tool('Delete');
        await held.up();
        await tester.pumpAndSettle();
        await r.note('deleted while dragged');

        // Reset, and back again.
        await tester.tap(find.byTooltip('Reset'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Reset'));
        await tester.pumpAndSettle();
        await r.note('reset');
        await r.tool('Undo');
        await r.tool('Redo');

        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 4));

        if (_update) {
          recorded[name] = r.steps;
          return;
        }
        final before = (expected[name] as List).cast<String>();
        for (var i = 0; i < before.length && i < r.steps.length; i++) {
          expect(r.steps[i], before[i], reason: '$name, step $i');
        }
        expect(r.steps.length, before.length);
      });
    }
  }
}
