// lib/core/widgets/pb_logo_mark.dart
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../ui/pb_lockup.dart';

/// The app's logo, the "PB / Controller" lockup of the app icon, drawn as
/// vectors on its deep navy ground: sharp at any size, no image asset.
/// Fills its box; clip or decorate it from outside. With [showWordmark]
/// false it draws the "PB" monogram alone, larger (for small sizes where
/// the word would be unreadable).
class PbLogoMark extends StatelessWidget {
  const PbLogoMark({super.key, this.showWordmark = true});

  final bool showWordmark;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'PB Controller logo',
    image: true,
    child: CustomPaint(
      painter: PbLogoPainter(showWordmark: showWordmark),
      size: Size.infinite,
    ),
  );
}

class PbLogoPainter extends CustomPainter {
  const PbLogoPainter({this.showWordmark = true});

  final bool showWordmark;

  static const _monogramColor = Color(0xFFF4F7FB);
  static const _wordColor = Color(0xFFDCE5F1);

  /// The lockup's ink box in design units (PB top to "Controller" baseline).
  static const _lockup = Rect.fromLTRB(272, 374, 976, 877);

  /// The monogram's ink box alone.
  static const _monogram = Rect.fromLTRB(374, 374, 878, 704);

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

    final box = showWordmark ? _lockup : _monogram;
    final fill = showWordmark ? _fill : .62;
    final k = math.min(
      size.width * fill / box.width,
      size.height * .85 / box.height,
    );
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(k);
    canvas.translate(-box.center.dx, -box.center.dy);
    canvas.drawPath(PbLockup.monogram(1), Paint()..color = _monogramColor);
    if (!showWordmark) {
      canvas.restore();
      return;
    }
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
  bool shouldRepaint(PbLogoPainter oldDelegate) =>
      oldDelegate.showWordmark != showWordmark;
}
