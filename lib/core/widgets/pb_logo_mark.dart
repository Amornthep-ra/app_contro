// lib/core/widgets/pb_logo_mark.dart
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../ui/pb_lockup.dart';

/// The app's logo, the "PB / Controller" lockup of the app icon, drawn as
/// vectors on its deep navy ground: sharp at any size, no image asset.
/// Fills its box; clip or decorate it from outside (Home shows it in a
/// white-ringed circle).
class PbLogoMark extends StatelessWidget {
  const PbLogoMark({super.key});

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'PB Controller logo',
    image: true,
    child: const CustomPaint(painter: PbLogoPainter(), size: Size.infinite),
  );
}

class PbLogoPainter extends CustomPainter {
  const PbLogoPainter();

  static const _monogramColor = Color(0xFFF4F7FB);
  static const _wordColor = Color(0xFFDCE5F1);

  /// The lockup's ink box in design units (PB top to "Controller" baseline).
  static const _lockup = Rect.fromLTRB(272, 374, 976, 877);

  /// Share of the box's width the lockup takes, as on the app icon.
  static const _fill = .70;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = ui.Gradient.linear(
          rect.topCenter,
          rect.bottomCenter,
          const [Color(0xFF1E2E45), Color(0xFF0F1B2C), Color(0xFF13233A)],
          const [0, .55, 1],
        ),
    );

    final k = math.min(
      size.width * _fill / _lockup.width,
      size.height * .85 / _lockup.height,
    );
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(k);
    canvas.translate(-_lockup.center.dx, -_lockup.center.dy);
    canvas.drawPath(PbLockup.monogram(1), Paint()..color = _monogramColor);
    final word = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = PbLockup.wordStroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = _wordColor;
    for (final glyph in PbLockup.wordGlyphs) {
      canvas.drawPath(glyph, word);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(PbLogoPainter oldDelegate) => false;
}
