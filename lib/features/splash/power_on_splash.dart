// lib/features/splash/power_on_splash.dart
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'pb_lockup.dart';

/// The startup brand moment (PB_Controller_Splash.html, "Motion study 01"):
/// the "PB" monogram rises in, "Controller" follows, the D-pad gives one
/// small press, and a faint light passes over the monogram. Calm, about two
/// seconds, then still. A visual sequence only; it says nothing about the
/// Bluetooth link.
///
/// Plays once, then replaces itself with [nextRoute]. A tap skips it, and
/// with reduced motion it moves on at once.
class PowerOnSplash extends StatefulWidget {
  const PowerOnSplash({super.key, required this.nextRoute});

  /// Built when the sequence ends (or is skipped).
  final Route<void> Function() nextRoute;

  static const duration = Duration(milliseconds: 2000);

  /// After the last motion (1.65 s) the frame is still; it stays up this
  /// much longer before the next page fades in.
  static const hold = Duration(milliseconds: 150);

  @override
  State<PowerOnSplash> createState() => _PowerOnSplashState();
}

/// The first frame's base colour, so the native splash hands over without
/// a flash.
const powerOnBackground = Color(0xFF0B1626);

class _PowerOnSplashState extends State<PowerOnSplash>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: PowerOnSplash.duration,
  );
  Timer? _holdTimer;
  bool _left = false;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _holdTimer = Timer(PowerOnSplash.hold, _leave);
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.of(context).disableAnimations) {
      _controller.value = 1;
      // Never navigate during this build.
      WidgetsBinding.instance.addPostFrameCallback((_) => _leave());
      return;
    }
    unawaited(_controller.forward());
  }

  void _leave() {
    if (_left || !mounted) return;
    _left = true;
    _holdTimer?.cancel();
    Navigator.of(context).pushReplacement(widget.nextRoute());
  }

  @override
  void dispose() {
    _holdTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _leave,
        child: Semantics(
          label: 'PB Controller',
          image: true,
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) => CustomPaint(
              size: Size.infinite,
              painter: PowerOnPainter(
                t:
                    _controller.value *
                    PowerOnSplash.duration.inMilliseconds /
                    1000,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A fade into the page after the splash.
Route<void> fadeToPage(Widget page, {String? name}) => PageRouteBuilder<void>(
  settings: RouteSettings(name: name),
  transitionDuration: const Duration(milliseconds: 350),
  pageBuilder: (_, _, _) => page,
  transitionsBuilder: (_, animation, _, child) => FadeTransition(
    opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
    child: child,
  ),
);

/// The state of every animated property at [t] seconds: the HTML's
/// `sceneAt(t)`.
@immutable
class PowerOnScene {
  factory PowerOnScene.at(double t) {
    t = t.isFinite ? t.clamp(0.0, 2.0) : 2.0;
    double phase(double a, double b, Curve curve) =>
        curve.transform(((t - a) / (b - a)).clamp(0.0, 1.0));
    final p = phase(.08, .82, _ease);
    final q = phase(.24, 1.04, _ease);
    final press = t < .99
        ? phase(.84, .99, _press)
        : 1 - phase(.99, 1.17, _ease);
    final sweepAlpha = t < 1.29
        ? .36 * phase(1.19, 1.29, _ease)
        : t <= 1.54
        ? .36
        : .36 * (1 - phase(1.54, 1.65, _press));
    return PowerOnScene._(
      pbOpacity: p,
      pbY: _lerp(10, 0, p),
      pbScale: _lerp(.96, 1, p),
      wordOpacity: q,
      wordY: _lerp(9, 0, q),
      tracking: _lerp(-2.4, 0, q),
      padScale: _lerp(1, .975, press),
      padHighlight: .16 * press,
      sweepX: _lerp(260, 990, phase(1.19, 1.65, _sweep)),
      sweepAlpha: sweepAlpha,
    );
  }

  const PowerOnScene._({
    required this.pbOpacity,
    required this.pbY,
    required this.pbScale,
    required this.wordOpacity,
    required this.wordY,
    required this.tracking,
    required this.padScale,
    required this.padHighlight,
    required this.sweepX,
    required this.sweepAlpha,
  });

  static const _ease = Cubic(.22, 1, .36, 1);
  static const _press = Cubic(.4, 0, .6, 1);
  static const _sweep = Cubic(.45, 0, .55, 1);

  static double _lerp(double a, double b, double t) => a + (b - a) * t;

  final double pbOpacity;
  final double pbY;
  final double pbScale;
  final double wordOpacity;
  final double wordY;
  final double tracking;
  final double padScale;
  final double padHighlight;
  final double sweepX;
  final double sweepAlpha;
}

/// Draws one frame at [t] seconds (0 to 2): the HTML's `draw(t)`.
class PowerOnPainter extends CustomPainter {
  PowerOnPainter({required this.t});

  final double t;

  static const _monogramColor = Color(0xFFF4F7FB);
  static const _wordColor = Color(0xFFDCE5F1);
  static const _pressedEdge = Color(0xFFA9BBD0);

  @override
  void paint(Canvas canvas, Size size) {
    final scene = PowerOnScene.at(t);
    final w = size.width;
    final h = size.height;
    final k = math.min(w, h) / PbLockup.designSize;
    _paintBackground(canvas, size, k);

    canvas.save();
    canvas.translate(
      (w - PbLockup.designSize * k) / 2,
      (h - PbLockup.designSize * k) / 2,
    );
    canvas.scale(k);
    _paintMonogram(canvas, scene);
    _paintWord(canvas, scene);
    canvas.restore();
  }

  void _paintBackground(Canvas canvas, Size size, double k) {
    final w = size.width;
    final h = size.height;
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..color = powerOnBackground);
    void radial(Offset centre, double radius, Color color) {
      canvas.drawRect(
        rect,
        Paint()
          ..shader = ui.Gradient.radial(centre, radius, [
            color,
            const Color(0x00132238),
          ]),
      );
    }

    const d = PbLockup.designSize;
    radial(
      Offset(w / 2, h * .49),
      math.max(w, h) * .80,
      const Color(0xFF132238),
    );
    radial(
      Offset(w / 2, h * .005),
      math.max(w * .53, d * k * .64),
      const Color.fromRGBO(48, 68, 90, .64),
    );
    radial(
      Offset(w / 2, h * .99),
      math.max(w * .46, d * k * .49),
      const Color.fromRGBO(19, 34, 56, .65),
    );
  }

  void _paintMonogram(Canvas canvas, PowerOnScene s) {
    if (s.pbOpacity <= 0) return;
    const pivot = PbLockup.monogramPivot;
    canvas.save();
    canvas.translate(pivot.dx, pivot.dy + s.pbY);
    canvas.scale(s.pbScale);
    canvas.translate(-pivot.dx, -pivot.dy);

    final path = PbLockup.monogram(s.padScale);
    canvas.drawPath(
      path,
      Paint()..color = _monogramColor.withValues(alpha: s.pbOpacity),
    );

    // The pressed arm's inner edge catches a little light.
    if (s.padHighlight > 0) {
      final north = PbLockup.padArm(0, s.padScale);
      canvas.save();
      canvas.clipPath(north);
      canvas.drawPath(
        north,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = _pressedEdge.withValues(
            alpha: s.pbOpacity * s.padHighlight,
          ),
      );
      canvas.restore();
    }

    // One low-contrast band of light across the monogram, sloping left.
    if (s.sweepAlpha > 0) {
      canvas.save();
      canvas.clipPath(path);
      const slope = .18;
      final angle = math.atan(slope);
      final half = 80 / math.sqrt(1 + slope * slope);
      final dx = math.cos(angle) * half;
      final dy = math.sin(angle) * half;
      final alpha = s.sweepAlpha * s.pbOpacity;
      canvas.drawRect(
        const Rect.fromLTWH(300, 300, 650, 480),
        Paint()
          ..shader = ui.Gradient.linear(
            Offset(s.sweepX - dx, pivot.dy - dy),
            Offset(s.sweepX + dx, pivot.dy + dy),
            [
              const Color(0x00FFFFFF),
              Color.fromRGBO(255, 255, 255, alpha),
              const Color(0x00FFFFFF),
            ],
            const [0, .5, 1],
          ),
      );
      canvas.restore();
    }
    canvas.restore();
  }

  void _paintWord(Canvas canvas, PowerOnScene s) {
    if (s.wordOpacity <= 0) return;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = PbLockup.wordStroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = _wordColor.withValues(alpha: s.wordOpacity);
    final glyphs = PbLockup.wordGlyphs;
    final middle = (glyphs.length - 1) / 2;
    for (var i = 0; i < glyphs.length; i++) {
      // Letter-spacing opens from -2.4 to 0 units per gap.
      canvas.drawPath(
        glyphs[i].shift(Offset((i - middle) * s.tracking, s.wordY)),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(PowerOnPainter oldDelegate) => oldDelegate.t != t;
}
