// lib/core/ui/pad_button_face.dart
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'clean_palette.dart';

/// The symbol on a pad button. The face buttons keep the △ ○ ✕ □ shapes
/// the Arduino library names; only how they are drawn is ours.
enum PadGlyph { up, down, left, right, triangle, circle, cross, square }

/// Colours of the pad buttons and joysticks ("ink key" style). One place,
/// so a dark set can be added later without touching the painters.
abstract final class PadControlColors {
  /// Button disc while idle (the navy of the app icon).
  static const key = CleanPalette.ink;

  /// Top of the idle disc: a little light so it reads as a raised key.
  static final keyTop = Color.lerp(CleanPalette.ink, Colors.white, 0.10)!;

  /// Symbol on the disc.
  static const glyph = Colors.white;

  /// Disc while held, and the joystick knob while dragged.
  static const pressed = CleanPalette.accent;

  /// Soft shadow under an idle disc.
  static final shadow = CleanPalette.ink.withValues(alpha: 0.12);

  /// Joystick base, its travel area and guide lines.
  static const stickBase = CleanPalette.well;
  static const stickBaseEdge = CleanPalette.border;
  static final stickTravel = Colors.white.withValues(alpha: 0.7);
  static const stickGuide = CleanPalette.border;

  /// Joystick knob while still.
  static const knob = CleanPalette.ink;
  static final knobRing = Colors.white.withValues(alpha: 0.25);

  /// Y- / Y+ / X- / X+ chips around a joystick.
  static const axisChip = CleanPalette.well;
  static const axisText = CleanPalette.inkSoft;
}

/// Share of the control's touch box taken by the visible disc. The rest
/// leaves room for the idle shadow and the editor's selection ring.
const double kPadButtonDiscFraction = 0.86;

/// Scale of a held button.
const double kPadButtonPressedScale = 0.96;

/// A pad button's face: a round key with its symbol, drawn to fill its box.
class PadButtonFace extends StatelessWidget {
  const PadButtonFace({super.key, required this.glyph, this.pressed = false});

  final PadGlyph glyph;
  final bool pressed;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: PadButtonPainter(glyph: glyph, pressed: pressed),
    child: const SizedBox.expand(),
  );
}

class PadButtonPainter extends CustomPainter {
  const PadButtonPainter({required this.glyph, required this.pressed});

  final PadGlyph glyph;
  final bool pressed;

  @override
  void paint(Canvas canvas, Size size) {
    final d = size.shortestSide;
    if (!(d > 0) || !d.isFinite) return;
    final centre = size.center(Offset.zero);
    final r = d * kPadButtonDiscFraction / 2;
    if (!pressed) {
      canvas.drawCircle(
        centre + Offset(0, d * 0.035),
        r,
        Paint()
          ..color = PadControlColors.shadow
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, d * 0.04),
      );
    }
    final fill = Paint();
    if (pressed) {
      fill.color = PadControlColors.pressed;
    } else {
      fill.shader = ui.Gradient.linear(
        centre - Offset(0, r),
        centre + Offset(0, r),
        [PadControlColors.keyTop, PadControlColors.key],
      );
    }
    canvas.drawCircle(centre, r, fill);
    paintPadGlyph(canvas, glyph, centre, d, PadControlColors.glyph);
  }

  @override
  bool shouldRepaint(PadButtonPainter old) =>
      old.glyph != glyph || old.pressed != pressed;
}

/// Draws [glyph] centred on [centre] for a button whose box is [d] wide.
void paintPadGlyph(
  Canvas canvas,
  PadGlyph glyph,
  Offset centre,
  double d,
  Color color,
) {
  final stroke = d * 0.075;
  final paint = Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  final half = d * 0.2;
  switch (glyph) {
    case PadGlyph.up:
    case PadGlyph.down:
    case PadGlyph.left:
    case PadGlyph.right:
      final angle = switch (glyph) {
        PadGlyph.up => -math.pi / 2,
        PadGlyph.down => math.pi / 2,
        PadGlyph.left => math.pi,
        _ => 0.0,
      };
      canvas.save();
      canvas.translate(centre.dx, centre.dy);
      canvas.rotate(angle);
      canvas.drawPath(
        Path()
          ..moveTo(-half, 0)
          ..lineTo(half, 0)
          ..moveTo(half * 0.1, -half * 0.85)
          ..lineTo(half, 0)
          ..lineTo(half * 0.1, half * 0.85),
        paint,
      );
      canvas.restore();
    case PadGlyph.triangle:
      canvas.drawPath(
        Path()
          ..moveTo(centre.dx, centre.dy - half)
          ..lineTo(centre.dx + half, centre.dy + half * 0.72)
          ..lineTo(centre.dx - half, centre.dy + half * 0.72)
          ..close(),
        paint,
      );
    case PadGlyph.circle:
      canvas.drawCircle(centre, half * 0.92, paint);
    case PadGlyph.cross:
      final q = half * 0.8;
      canvas.drawLine(centre + Offset(-q, -q), centre + Offset(q, q), paint);
      canvas.drawLine(centre + Offset(q, -q), centre + Offset(-q, q), paint);
    case PadGlyph.square:
      final q = half * 0.78;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: centre, width: q * 2, height: q * 2),
          Radius.circular(stroke * 0.6),
        ),
        paint,
      );
  }
}
