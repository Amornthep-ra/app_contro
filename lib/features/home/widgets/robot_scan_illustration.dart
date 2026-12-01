// lib/features/home/widgets/robot_scan_illustration.dart
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/ui/clean_palette.dart';

/// What the robot on Home is doing.
enum RobotScanMood {
  /// Nothing going on: the robot waits, its rings still.
  idle,

  /// Looking for a robot or connecting: rings travel outwards, the eyes
  /// look around and the antenna pings.
  searching,

  /// Linked: eyes lit, rings still.
  connected,

  /// Bluetooth off or the last attempt failed: eyes dimmed.
  unavailable,
}

/// The little robot in Home's connection card, drawn as vectors on a dotted
/// panel. It moves only while [mood] is [RobotScanMood.searching] and
/// [animate] is true; otherwise it paints one still frame.
class RobotScanIllustration extends StatefulWidget {
  const RobotScanIllustration({
    super.key,
    required this.mood,
    required this.animate,
    this.height = 148,
  });

  final RobotScanMood mood;
  final bool animate;
  final double height;

  @override
  State<RobotScanIllustration> createState() => _RobotScanIllustrationState();
}

class _RobotScanIllustrationState extends State<RobotScanIllustration>
    with SingleTickerProviderStateMixin {
  late final AnimationController _loop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );

  bool get _moving => widget.animate && widget.mood == RobotScanMood.searching;

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(RobotScanIllustration oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    if (_moving) {
      if (!_loop.isAnimating) _loop.repeat();
    } else if (_loop.isAnimating || _loop.value != 0) {
      _loop
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    _loop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: SizedBox(
        height: widget.height,
        width: double.infinity,
        child: AnimatedBuilder(
          animation: _loop,
          builder: (context, _) => CustomPaint(
            painter: RobotScanPainter(
              mood: widget.mood,
              // A still frame shows the rings spread out, not collapsed.
              phase: _moving ? _loop.value : null,
            ),
          ),
        ),
      ),
    );
  }
}

/// Paints the robot for [mood]. [phase] (0 to 1, looping) drives the
/// searching motion; null paints the still frame.
class RobotScanPainter extends CustomPainter {
  const RobotScanPainter({required this.mood, this.phase});

  final RobotScanMood mood;
  final double? phase;

  static const _ink = CleanPalette.ink;

  Color get _signal => switch (mood) {
    RobotScanMood.searching => CleanPalette.accent,
    RobotScanMood.connected => CleanPalette.success,
    RobotScanMood.idle => CleanPalette.inkMuted,
    RobotScanMood.unavailable => CleanPalette.inkMuted,
  };

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = CleanPalette.well);
    _paintDots(canvas, size);

    // The robot is drawn in a 260 x 150 space, centred and scaled to fit.
    final u = math.min(size.width / 260, size.height / 150);
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(u);
    _paintRings(canvas);
    _paintRobot(canvas);
    canvas.restore();
  }

  void _paintDots(Canvas canvas, Size size) {
    const step = 14.0;
    final paint = Paint()..color = _ink.withValues(alpha: .07);
    final startX = (size.width % step) / 2;
    final startY = (size.height % step) / 2;
    for (var y = startY; y < size.height; y += step) {
      for (var x = startX; x < size.width; x += step) {
        canvas.drawCircle(Offset(x, y), .9, paint);
      }
    }
  }

  /// Flat rings on the floor around the robot, like a signal spreading.
  void _paintRings(Canvas canvas) {
    const centre = Offset(0, 34);
    const maxRx = 118.0;
    const squash = .30;
    const count = 3;
    final t = phase;
    for (var i = 0; i < count; i++) {
      // Still: three evenly spaced rings. Moving: each travels outwards
      // and fades as it reaches the edge.
      final f = t == null ? (i + 1) / count : ((i + t) / count) % 1.0;
      final rx = maxRx * (.28 + .72 * f);
      final alpha = t == null
          ? (mood == RobotScanMood.unavailable ? .10 : .16)
          : .55 * (1 - f) * math.min(1, f * 6);
      if (alpha <= 0) continue;
      canvas.drawOval(
        Rect.fromCenter(center: centre, width: rx * 2, height: rx * 2 * squash),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = t == null ? 1.2 : 1.6
          ..color = (t == null ? _ink : _signal).withValues(alpha: alpha),
      );
    }
  }

  void _paintRobot(Canvas canvas) {
    final t = phase;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = _ink;
    final fill = Paint()..color = CleanPalette.surface;
    final solid = Paint()..color = _ink;

    // A gentle bob while searching.
    final bob = t == null ? 0.0 : math.sin(t * 2 * math.pi) * 1.6;
    canvas.save();
    canvas.translate(0, bob);

    // Soft contact shadow.
    canvas.drawOval(
      Rect.fromCenter(center: Offset(0, 40 - bob), width: 120, height: 14),
      Paint()..color = _ink.withValues(alpha: .08),
    );

    // Wheels, behind the body.
    for (final x in [-58.0, 58.0]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(x, 18), width: 18, height: 40),
          const Radius.circular(8),
        ),
        solid,
      );
    }

    // Antenna with its tip.
    const antennaTop = Offset(26, -52);
    canvas.drawLine(const Offset(26, -30), antennaTop, stroke);
    if (t != null) {
      final ping = (t * 2) % 1.0;
      canvas.drawCircle(
        antennaTop,
        4 + 10 * ping,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = _signal.withValues(alpha: .6 * (1 - ping)),
      );
    }
    canvas.drawCircle(antennaTop, 4, Paint()..color = _signal);

    // Body.
    final body = RRect.fromRectAndRadius(
      Rect.fromCenter(center: const Offset(0, 4), width: 104, height: 66),
      const Radius.circular(18),
    );
    canvas.drawRRect(body, fill);
    canvas.drawRRect(body, stroke);

    // Eyes: the two round sensors on the front.
    final look = t == null ? 0.0 : math.sin(t * 2 * math.pi * 2) * 3.4;
    for (final x in [-22.0, 22.0]) {
      final eye = Offset(x, -2);
      canvas.drawCircle(eye, 13, fill);
      canvas.drawCircle(eye, 13, stroke);
      canvas.drawCircle(
        eye + Offset(look, 0),
        mood == RobotScanMood.unavailable ? 3.2 : 5.2,
        Paint()
          ..color = switch (mood) {
            RobotScanMood.idle => _ink,
            RobotScanMood.unavailable => CleanPalette.inkMuted,
            _ => _signal,
          },
      );
    }

    // A small grille under the eyes.
    final grille = Paint()
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..color = _ink.withValues(alpha: .35);
    for (final x in [-8.0, 0.0, 8.0]) {
      canvas.drawLine(Offset(x, 22), Offset(x, 28), grille);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(RobotScanPainter oldDelegate) =>
      oldDelegate.mood != mood || oldDelegate.phase != phase;
}
