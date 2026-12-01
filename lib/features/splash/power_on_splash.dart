// lib/features/splash/power_on_splash.dart
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/ui/pb_lockup.dart';

/// The startup brand moment (PB_Controller_Splash_V3.html, "Motion study
/// 03 · Stroke to form"): a dot launches two strokes that draw the P and
/// the B and fill into the solid monogram, the D-pad cuts open one arm at a
/// time, "Controller" rises in, the D-pad gives one press, and a faint
/// light passes over the monogram. About two seconds, then still. A visual
/// sequence only; it says nothing about the Bluetooth link.
///
/// Plays once, then replaces itself with [nextRoute]. A tap skips it, and
/// with reduced motion it moves on at once.
class PowerOnSplash extends StatefulWidget {
  const PowerOnSplash({super.key, required this.nextRoute});

  /// Built when the sequence ends (or is skipped).
  final Route<void> Function() nextRoute;

  static const duration = Duration(milliseconds: 2200);

  /// The frame is still from 1.88 s; after the sequence it stays up this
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
/// `sceneAt(t)`, same times and curves.
@immutable
class PowerOnScene {
  factory PowerOnScene.at(double t) {
    t = t.isFinite ? t.clamp(0.0, 2.2) : 2.2;
    double phase(double a, double b, Curve curve) =>
        curve.transform(((t - a) / (b - a)).clamp(0.0, 1.0));
    final press = t < 1.27
        ? phase(1.15, 1.27, _press)
        : 1 - phase(1.27, 1.45, _ease);
    final q = phase(.94, 1.40, _ease);
    final sweepAlpha = t < 1.52
        ? .20 * phase(1.42, 1.52, _ease)
        : t <= 1.74
        ? .20
        : .20 * (1 - phase(1.74, 1.88, _press));
    return PowerOnScene._(
      seedRadius: t < .20
          ? 24 * phase(0, .20, _ease)
          : 24 * (1 - phase(.20, .32, _press)),
      seed: Offset.lerp(
        const Offset(624, 539),
        PbLockup.traceStart,
        phase(0, .20, _sweep),
      )!,
      pTrim: phase(.20, .85, _draw),
      bTrim: phase(.28, 1.02, _draw),
      pWidth: _lerp(12, 160, phase(.20, .89, _ease)),
      bWidth: _lerp(12, 160, phase(.30, 1.05, _ease)),
      pFill: phase(.66, .91, _ease),
      bFill: phase(.80, 1.08, _ease),
      cuts: [
        for (var i = 0; i < 4; i++) phase(.68 + .05 * i, .96 + .05 * i, _ease),
      ],
      wordOpacity: _lerp(.60, 1, q),
      wordEdge: _lerp(910, 720, q),
      wordY: _lerp(16, 0, q),
      tracking: _lerp(-4, 0, q),
      padScale: _lerp(1, .975, press),
      eastInset: 7 * press,
      padHighlight: .42 * press,
      sweepX: _lerp(245, 1005, phase(1.42, 1.88, _sweep)),
      sweepAlpha: sweepAlpha,
    );
  }

  const PowerOnScene._({
    required this.seedRadius,
    required this.seed,
    required this.pTrim,
    required this.bTrim,
    required this.pWidth,
    required this.bWidth,
    required this.pFill,
    required this.bFill,
    required this.cuts,
    required this.wordOpacity,
    required this.wordEdge,
    required this.wordY,
    required this.tracking,
    required this.padScale,
    required this.eastInset,
    required this.padHighlight,
    required this.sweepX,
    required this.sweepAlpha,
  });

  static const _ease = Cubic(.22, 1, .36, 1);
  static const _press = Cubic(.4, 0, .6, 1);
  static const _sweep = Cubic(.45, 0, .55, 1);
  static const _draw = Cubic(.33, 0, .2, 1);

  static double _lerp(double a, double b, double t) => a + (b - a) * t;

  /// The dot the two strokes start from.
  final double seedRadius;
  final Offset seed;

  /// How much of each letter's centre line is drawn (0 to 1), and the
  /// stroke width along it.
  final double pTrim;
  final double bTrim;
  final double pWidth;
  final double bWidth;

  /// Each letter's solid fill, which grows in under its stroke.
  final double pFill;
  final double bFill;

  /// Scale of each D-pad cut as it opens: north, east, south, west.
  final List<double> cuts;

  final double wordOpacity;

  /// Top edge of the mask the wordmark rises through.
  final double wordEdge;
  final double wordY;
  final double tracking;
  final double padScale;
  final double eastInset;
  final double padHighlight;
  final double sweepX;
  final double sweepAlpha;

  /// Every letter formed and nothing moving on the monogram.
  bool get settled =>
      pFill == 1 &&
      bFill == 1 &&
      cuts.every((c) => c == 1) &&
      padScale == 1 &&
      eastInset == 0 &&
      sweepAlpha == 0;
}

/// Draws one frame at [t] seconds (0 to 2.2): the HTML's `draw(t)`.
class PowerOnPainter extends CustomPainter {
  PowerOnPainter({required this.t});

  final double t;

  static const _monogramColor = Color(0xFFF4F7FB);
  static const _wordColor = Color(0xFFDCE5F1);
  static const _pressedEdge = Color(0xFFA9BBD0);

  /// The area the letters' fills cover; their clip shapes them.
  static const _formArea = Rect.fromLTWH(300, 300, 650, 480);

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
    _paintSeed(canvas, scene);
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

  void _paintSeed(Canvas canvas, PowerOnScene s) {
    if (s.seedRadius <= 0) return;
    canvas.drawCircle(s.seed, s.seedRadius, Paint()..color = _monogramColor);
  }

  void _paintMonogram(Canvas canvas, PowerOnScene s) {
    if (s.settled) {
      canvas.drawPath(PbLockup.monogram(1), Paint()..color = _monogramColor);
      return;
    }
    final cutScales = [for (final c in s.cuts) c * s.padScale];
    final p = PbLockup.letterP(cutScales, eastInset: s.eastInset);
    _form(canvas, p, PbLockup.traceP, s.pTrim, s.pWidth, s.pFill);
    _form(
      canvas,
      PbLockup.letterB(),
      PbLockup.traceB,
      s.bTrim,
      s.bWidth,
      s.bFill,
    );

    // The pressed (east) arm's edge catches a little light.
    if (s.padHighlight > 0) {
      final east = PbLockup.padArm(1, s.padScale, inset: s.eastInset);
      canvas.save();
      canvas.clipPath(east);
      canvas.drawPath(
        east,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..color = _pressedEdge.withValues(alpha: s.padHighlight),
      );
      canvas.restore();
    }

    // One cool, low-contrast band of light across the monogram.
    if (s.sweepAlpha > 0) {
      canvas.save();
      canvas.clipPath(PbLockup.monogram(s.padScale, eastInset: s.eastInset));
      const slope = .18;
      final angle = math.atan(slope);
      final half = 100 / math.sqrt(1 + slope * slope);
      final dx = math.cos(angle) * half;
      final dy = math.sin(angle) * half;
      const y = 539.0;
      canvas.drawRect(
        _formArea,
        Paint()
          ..shader = ui.Gradient.linear(
            Offset(s.sweepX - dx, y - dy),
            Offset(s.sweepX + dx, y + dy),
            [
              const Color.fromRGBO(169, 195, 225, 0),
              Color.fromRGBO(169, 195, 225, s.sweepAlpha),
              const Color.fromRGBO(169, 195, 225, 0),
            ],
            const [0, .5, 1],
          ),
      );
      canvas.restore();
    }
  }

  /// One letter forming: its solid fill grows in under a widening stroke
  /// drawn along [trace], both clipped to the letter's [shape].
  void _form(
    Canvas canvas,
    Path shape,
    Path trace,
    double trim,
    double width,
    double fill,
  ) {
    if (trim <= 0 && fill <= 0) return;
    canvas.save();
    canvas.clipPath(shape);
    if (fill >= 1) {
      canvas.drawRect(_formArea, Paint()..color = _monogramColor);
    } else {
      if (fill > 0) {
        canvas.drawRect(
          _formArea,
          Paint()..color = _monogramColor.withValues(alpha: fill),
        );
      }
      if (trim > 0) {
        canvas.drawPath(
          _trimmed(trace, trim),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = width
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..color = _monogramColor,
        );
      }
    }
    canvas.restore();
  }

  /// The first [fraction] of [path] by length.
  static Path _trimmed(Path path, double fraction) {
    final out = Path();
    for (final metric in path.computeMetrics()) {
      out.addPath(metric.extractPath(0, metric.length * fraction), Offset.zero);
    }
    return out;
  }

  void _paintWord(Canvas canvas, PowerOnScene s) {
    if (s.wordEdge >= 910) return;
    canvas.save();
    // The word rises through a mask whose top edge moves up.
    if (s.wordEdge > 720) {
      canvas.clipRect(Rect.fromLTWH(180, s.wordEdge, 900, 940 - s.wordEdge));
    }
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = PbLockup.wordStroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = _wordColor.withValues(alpha: s.wordOpacity);
    final glyphs = PbLockup.wordGlyphs;
    final middle = (glyphs.length - 1) / 2;
    for (var i = 0; i < glyphs.length; i++) {
      // Letter-spacing opens from -4 to 0 units per gap.
      canvas.drawPath(
        glyphs[i].shift(Offset((i - middle) * s.tracking, s.wordY)),
        paint,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(PowerOnPainter oldDelegate) => oldDelegate.t != t;
}
