// The vector pad button face (ink key): every symbol paints, idle and
// pressed differ, and odd sizes do not throw.
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pb_controller/core/ui/clean_palette.dart';
import 'package:pb_controller/core/ui/pad_button_face.dart';

Future<ui.Image> _paint(PadGlyph glyph, bool pressed, double d) {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  PadButtonPainter(glyph: glyph, pressed: pressed).paint(canvas, Size(d, d));
  return recorder.endRecording().toImage(d.ceil(), d.ceil());
}

Future<Color> _pixel(ui.Image image, int x, int y) async {
  final bytes = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
  final i = (y * image.width + x) * 4;
  return Color.fromARGB(
    bytes.getUint8(i + 3),
    bytes.getUint8(i),
    bytes.getUint8(i + 1),
    bytes.getUint8(i + 2),
  );
}

void main() {
  test('idle disc is ink, pressed disc is the accent', () async {
    // A point on the disc away from every symbol's strokes.
    for (final glyph in PadGlyph.values) {
      final idle = await _pixel(await _paint(glyph, false, 100), 50, 88);
      final held = await _pixel(await _paint(glyph, true, 100), 50, 88);
      expect(idle.a, 1.0, reason: '$glyph idle');
      expect(idle.computeLuminance(), lessThan(0.05), reason: '$glyph idle');
      expect(held, CleanPalette.accent, reason: '$glyph pressed');
    }
  });

  test('the disc is 86 % of the box; outside it stays clear', () async {
    final image = await _paint(PadGlyph.up, true, 100);
    expect((await _pixel(image, 50, 8)).a, 1.0); // inside r = 43
    expect((await _pixel(image, 50, 5)).a, 0.0); // outside
    expect((await _pixel(image, 2, 2)).a, 0.0);
  });

  test('each symbol draws white strokes at the centre area', () async {
    // Sample a line through the middle: some pixels must be the glyph.
    for (final glyph in PadGlyph.values) {
      final image = await _paint(glyph, false, 100);
      var white = 0;
      for (var x = 20; x < 80; x++) {
        for (final y in const [30, 50, 66]) {
          final c = await _pixel(image, x, y);
          if (c.computeLuminance() > 0.9) white++;
        }
      }
      expect(white, greaterThan(5), reason: '$glyph');
    }
  });

  testWidgets('PadButtonFace lays out at 48 dp and at 0 without errors', (
    tester,
  ) async {
    for (final d in const [48.0, 0.0]) {
      await tester.pumpWidget(
        Center(
          child: SizedBox.square(
            dimension: d,
            child: const PadButtonFace(glyph: PadGlyph.square, pressed: true),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      final box = tester.renderObject<RenderBox>(find.byType(PadButtonFace));
      expect(box.size, Size(d, d));
    }
  });
}
