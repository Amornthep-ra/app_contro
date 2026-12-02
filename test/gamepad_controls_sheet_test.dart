import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pb_controller/core/ui/pad_button_face.dart';
import 'package:pb_controller/core/widgets/clean_widgets.dart';
import 'package:pb_controller/core/widgets/gamepad_controls_sheet.dart';

const _groups = [
  GamepadControlGroup(
    title: 'Left pad',
    choices: [
      GamepadControlChoice(id: 'L:up', label: 'Up', glyph: PadGlyph.up),
      GamepadControlChoice(id: 'L:down', label: 'Down', glyph: PadGlyph.down),
      GamepadControlChoice(id: 'L:left', label: 'Left', glyph: PadGlyph.left),
      GamepadControlChoice(
        id: 'L:right',
        label: 'Right',
        glyph: PadGlyph.right,
      ),
    ],
  ),
  GamepadControlGroup(
    title: 'Right pad',
    choices: [
      GamepadControlChoice(
        id: 'R:triangle',
        label: 'Triangle',
        glyph: PadGlyph.triangle,
      ),
      GamepadControlChoice(
        id: 'R:cross',
        label: 'Cross',
        glyph: PadGlyph.cross,
      ),
      GamepadControlChoice(
        id: 'R:square',
        label: 'Square',
        icon: Icons.crop_square,
      ),
      GamepadControlChoice(
        id: 'R:circle',
        label: 'Circle',
        icon: Icons.circle_outlined,
      ),
    ],
  ),
];

void main() {
  late Set<String> active;
  late List<String> toggled;

  setUp(() {
    active = {'L:up', 'L:down', 'R:triangle'};
    toggled = [];
  });

  Future<void> open(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: TextButton(
                onPressed: () => showGamepadControlsSheet(
                  context: context,
                  groups: _groups,
                  isActive: active.contains,
                  onToggle: (id) {
                    toggled.add(id);
                    if (!active.remove(id)) active.add(id);
                  },
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.byType(GamepadControlsSheet), findsOneWidget);
  }

  Finder tile(String label) =>
      find.ancestor(of: find.text(label), matching: find.byType(InkWell));

  /// The tile's "On pad" / "Hidden" pill.
  Finder stateOf(String label, String state) =>
      find.descendant(of: tile(label), matching: find.text(state));

  testWidgets('shows each control with its state; a tap applies at once', (
    tester,
  ) async {
    await open(tester, const Size(914, 411));

    expect(find.text('LEFT PAD'), findsOneWidget);
    expect(find.text('RIGHT PAD'), findsOneWidget);
    expect(stateOf('Up', GamepadControlsText.onPad), findsOneWidget);
    expect(stateOf('Left', GamepadControlsText.hidden), findsOneWidget);

    await tester.tap(find.text('Left'));
    await tester.pump();
    expect(toggled, ['L:left']);
    expect(stateOf('Left', GamepadControlsText.onPad), findsOneWidget);

    await tester.tap(find.text('Up'));
    await tester.pump();
    expect(toggled, ['L:left', 'L:up']);
    expect(stateOf('Up', GamepadControlsText.hidden), findsOneWidget);
    // Still open: several controls can be changed in one go.
    expect(find.byType(GamepadControlsSheet), findsOneWidget);
  });

  testWidgets('Done and a tap outside both close the sheet', (tester) async {
    await open(tester, const Size(914, 411));
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.byType(GamepadControlsSheet), findsNothing);

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(8, 8));
    await tester.pumpAndSettle();
    expect(find.byType(GamepadControlsSheet), findsNothing);
  });

  testWidgets('Done stays on screen while the list scrolls at 640x360', (
    tester,
  ) async {
    await open(tester, const Size(640, 360));
    await tester.drag(find.text('Up'), const Offset(0, -400));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Circle'));
    await tester.pumpAndSettle();

    final done = tester.getRect(
      find.widgetWithText(CleanPrimaryButton, 'Done'),
    );
    expect(done.top, greaterThanOrEqualTo(0));
    expect(done.bottom, lessThanOrEqualTo(360));
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.byType(GamepadControlsSheet), findsNothing);
  });

  for (final (size, columns) in [
    (const Size(914, 411), 2),
    (const Size(411, 914), 1),
  ]) {
    testWidgets('tiles are at least 48 px tall, $columns column(s) at '
        '${size.width.toInt()}x${size.height.toInt()}', (tester) async {
      await open(tester, size);
      for (final label in ['Up', 'Down', 'Triangle', 'Circle']) {
        await tester.ensureVisible(find.text(label));
        await tester.pumpAndSettle();
        expect(tester.getSize(tile(label)).height, greaterThanOrEqualTo(48));
      }
      await tester.ensureVisible(find.text('Up'));
      await tester.pumpAndSettle();
      final up = tester.getRect(tile('Up'));
      final down = tester.getRect(tile('Down'));
      if (columns == 2) {
        expect(down.top, up.top);
        expect(down.left, greaterThan(up.right));
      } else {
        expect(down.top, greaterThan(up.bottom));
        expect(down.left, up.left);
      }
    });
  }

  for (final size in const [Size(640, 360), Size(411, 914)]) {
    testWidgets('no overflow at text x2, '
        '${size.width.toInt()}x${size.height.toInt()}', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showGamepadControlsSheet(
                  context: context,
                  groups: _groups,
                  isActive: active.contains,
                  onToggle: (_) {},
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(GamepadControlsSheet), findsOneWidget);
    });
  }

  testWidgets('the hint shows on a tall screen, not on a short one', (
    tester,
  ) async {
    await open(tester, const Size(411, 914));
    expect(find.text(GamepadControlsText.hint), findsOneWidget);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    await open(tester, const Size(914, 411));
    expect(find.text(GamepadControlsText.hint), findsNothing);
    expect(find.text(GamepadControlsText.title), findsOneWidget);
  });
}
