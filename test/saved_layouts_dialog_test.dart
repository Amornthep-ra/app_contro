// Saved layouts dialog and the layout name dialog at real phone sizes.
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pb_controller/core/widgets/control_preset_dialog.dart';
import 'package:pb_controller/core/widgets/control_preset_slots.dart';
import 'package:pb_controller/core/widgets/layout_name_dialog.dart';

const _slots = <ControlPresetSlot>[
  ControlPresetSlot(slot: 1, name: 'Race day', hasData: true),
  ControlPresetSlot(slot: 2, name: 'Left hand long name test', hasData: true),
  ControlPresetSlot(slot: 3, name: 'Layout 3', hasData: false),
  ControlPresetSlot(slot: 4, name: 'Layout 4', hasData: false),
  ControlPresetSlot(slot: 5, name: 'Layout 5', hasData: false),
];

const _sizes = <Size>[
  Size(800, 360),
  Size(914, 411),
  Size(640, 360),
  Size(411, 914),
  Size(1280, 800),
];

Future<void> _pumpHost(
  WidgetTester tester,
  Size size, {
  double textScale = 1,
  double keyboard = 0,
  required void Function(BuildContext context) open,
}) async {
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  if (keyboard > 0) {
    tester.view.viewInsets = FakeViewPadding(bottom: keyboard * 2);
  }
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(fontFamily: 'Roboto'),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: Scaffold(
        resizeToAvoidBottomInset: false,
        body: Builder(
          builder: (context) => Center(
            child: TextButton(
              onPressed: () => open(context),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open'));
  // The name field's cursor blinks: step instead of settling.
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

void _openSlots(BuildContext context) => showControlPresetDialog(
  context: context,
  slots: _slots,
  onSave: (slot) => slot,
  onLoad: (_) {},
  onClear: (slot) => slot,
);

void main() {
  setUpAll(() async {
    // Real glyph widths: the default test font is far wider than Roboto.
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

  for (final size in _sizes) {
    for (final scale in const [1.0, 2.0]) {
      testWidgets('Saved layouts at ${size.width.toInt()}x'
          '${size.height.toInt()}, text x$scale: 48 px buttons, no overflow', (
        tester,
      ) async {
        await _pumpHost(tester, size, textScale: scale, open: _openSlots);
        expect(tester.takeException(), isNull);
        expect(find.text('Close').hitTestable(), findsOneWidget);
        final close = find.ancestor(
          of: find.text('Close'),
          matching: find.byType(TextButton),
        );
        expect(tester.getSize(close).height, greaterThanOrEqualTo(48));
        for (final label in ['Use', 'Save here', 'Delete', 'Save']) {
          final buttons = find.bySemanticsLabel(label);
          expect(buttons, findsWidgets, reason: label);
          for (final button in buttons.evaluate()) {
            final box = (button.renderObject! as RenderBox).size;
            expect(box.height, greaterThanOrEqualTo(48), reason: label);
            expect(box.width, greaterThanOrEqualTo(48), reason: label);
          }
        }
        // Every slot can be reached.
        await tester.scrollUntilVisible(
          find.text('5'),
          100,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('5').hitTestable(), findsOneWidget);
      });
    }
  }

  testWidgets('a phone held sideways shows at least four slots at once', (
    tester,
  ) async {
    await _pumpHost(tester, const Size(800, 360), open: _openSlots);
    final list = tester.getRect(find.byType(Scrollable).first);
    final visible = ['1', '2', '3', '4'].where((n) {
      final rect = tester.getRect(find.text(n));
      return rect.top >= list.top && rect.bottom <= list.bottom;
    });
    expect(visible, hasLength(4));
  });

  for (final (size, keyboard) in const [
    (Size(800, 360), 200.0),
    (Size(640, 360), 200.0),
    (Size(411, 914), 300.0),
  ]) {
    for (final scale in const [1.0, 2.0]) {
      testWidgets('name field, Cancel and Save stay above the keyboard at '
          '${size.width.toInt()}x${size.height.toInt()}, text x$scale', (
        tester,
      ) async {
        await _pumpHost(
          tester,
          size,
          textScale: scale,
          keyboard: keyboard,
          open: (context) => showLayoutNameDialog(
            context: context,
            validator: validateControlPresetName,
          ),
        );
        await tester.enterText(find.byType(TextField), 'a/b');
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull);
        final keyboardTop = size.height - keyboard;
        for (final (finder, isButton) in [
          (find.byType(TextField), false),
          (find.bySemanticsLabel('Cancel'), true),
          (find.bySemanticsLabel('Save').last, true),
        ]) {
          final rect = tester.getRect(finder);
          if (isButton) expect(rect.height, greaterThanOrEqualTo(48));
          expect(rect.top, greaterThanOrEqualTo(0));
          expect(rect.bottom, lessThanOrEqualTo(keyboardTop));
        }
        expect(
          find.text('Use only letters, numbers, spaces, - and _.'),
          findsOneWidget,
        );
      });
    }
  }

  testWidgets('the name field keeps focus when the keyboard opens', (
    tester,
  ) async {
    await _pumpHost(
      tester,
      const Size(800, 360),
      open: (context) => showLayoutNameDialog(
        context: context,
        validator: validateControlPresetName,
      ),
    );
    await tester.enterText(find.byType(TextField), 'Race');
    // The keyboard comes up: the dialog becomes one row.
    tester.view.viewInsets = const FakeViewPadding(
      bottom: 400,
    ); // 200 logical px
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.focusNode!.hasFocus, isTrue);
    expect(field.controller!.text, 'Race');
    expect(find.text('Name this layout'), findsOneWidget); // its hint
    expect(tester.takeException(), isNull);
    for (final label in ['Cancel', 'Save']) {
      final button = find.bySemanticsLabel(label).last;
      expect(button.hitTestable(), findsOneWidget, reason: label);
      expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
    }
  });

  testWidgets('two quick Use taps close only the dialog', (tester) async {
    final loading = Completer<void>();
    var loads = 0;
    await _pumpHost(
      tester,
      const Size(800, 360),
      open: (context) => showControlPresetDialog(
        context: context,
        slots: _slots,
        onSave: (slot) => slot,
        onLoad: (_) {
          loads++;
          return loading.future;
        },
        onClear: (slot) => slot,
      ),
    );
    await tester.tap(find.text('Use').first);
    await tester.pump();
    await tester.tap(find.text('Use').last);
    await tester.pump();
    loading.complete();
    await tester.pumpAndSettle();
    expect(loads, 1);
    expect(find.text('Saved layouts'), findsNothing);
    expect(find.text('Open'), findsOneWidget);
  });
}
