// lib/features/splash/power_on_splash.dart
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// The startup brand reveal ("Power On / Electric Signature", V5.1): the
/// D-pad chassis appears dark, a control signal sweeps across and lights
/// its LEDs, then the wordmark is written in with an electric arc.
/// A visual sequence only; it says nothing about the Bluetooth link.
///
/// Plays once, then replaces itself with [nextRoute]. A tap skips it, and
/// with reduced motion it shows the last frame and moves on at once.
class PowerOnSplash extends StatefulWidget {
  const PowerOnSplash({
    super.key,
    required this.nextRoute,
    this.artwork = const AssetImage(powerOnArtworkAsset),
  });

  /// Built when the sequence ends (or is skipped).
  final Route<void> Function() nextRoute;

  final ImageProvider artwork;

  static const duration = Duration(milliseconds: 2600);

  /// The last frame stays up this long before the next page fades in.
  static const hold = Duration(milliseconds: 250);

  @override
  State<PowerOnSplash> createState() => _PowerOnSplashState();
}

const powerOnArtworkAsset = 'assets/Logo/Neon PB Controller Logo.png';

/// Matches the first frame, so the native splash hands over without a flash.
const powerOnBackground = Color(0xFF03080B);

class _PowerOnSplashState extends State<PowerOnSplash>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: PowerOnSplash.duration,
  );
  ui.Image? _image;
  ImageStream? _stream;
  ImageStreamListener? _listener;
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
    if (_stream != null) return;
    final stream = widget.artwork.resolve(
      createLocalImageConfiguration(context),
    );
    // A cached image arrives inside addListener, during this build: start
    // (or leave) only after the frame, never while building.
    final listener = ImageStreamListener((info, _) {
      if (!mounted) return;
      setState(() => _image = info.image);
      _afterFrame(_start);
    }, onError: (_, _) => _afterFrame(_leave));
    _stream = stream;
    _listener = listener;
    stream.addListener(listener);
  }

  void _afterFrame(VoidCallback action) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) action();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _start() {
    if (_started) return;
    _started = true;
    if (MediaQuery.of(context).disableAnimations) {
      _controller.value = 1;
      _leave();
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
    final listener = _listener;
    if (listener != null) _stream?.removeListener(listener);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final image = _image;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _leave,
        child: Semantics(
          label: 'PB Controller',
          image: true,
          child: ColoredBox(
            color: powerOnBackground,
            child: image == null
                ? const SizedBox.expand()
                : AnimatedBuilder(
                    animation: _controller,
                    builder: (context, _) => CustomPaint(
                      size: Size.infinite,
                      painter: PowerOnPainter(
                        image: image,
                        t:
                            _controller.value *
                            PowerOnSplash.duration.inMilliseconds /
                            1000,
                      ),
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

double _clamp(double t) => t.clamp(0.0, 1.0);
double _smooth(double t) {
  final c = _clamp(t);
  return c * c * (3 - 2 * c);
}

double _ease(double t) => 1 - math.pow(1 - _clamp(t), 3).toDouble();

/// The same linear congruential sequence as the HTML's `random(seed)`, so
/// the arcs have the same shape.
double Function() _random(int seed) {
  var s = seed & 0xFFFFFFFF;
  return () {
    s = (s * 1664525 + 1013904223) & 0xFFFFFFFF;
    return s / 4294967296;
  };
}

/// A fractal lightning path from [a] to [b] (midpoint displacement).
List<Offset> _bolt(
  Offset a,
  Offset b,
  double amp,
  int depth,
  double Function() r,
) {
  if (depth == 0) return [a, b];
  final d = b - a;
  final len = d.distance == 0 ? 1.0 : d.distance;
  final j = (r() - .5) * amp;
  final m = Offset(
    (a.dx + b.dx) / 2 - d.dy / len * j,
    (a.dy + b.dy) / 2 + d.dx / len * j,
  );
  final left = _bolt(a, m, amp * .53, depth - 1, r);
  final right = _bolt(m, b, amp * .53, depth - 1, r);
  return [...left.sublist(0, left.length - 1), ...right];
}

/// Draws one frame of the sequence at [t] seconds (0 to 2.6), a port of
/// the V5.1 canvas `draw(t)`.
class PowerOnPainter extends CustomPainter {
  PowerOnPainter({required this.image, required this.t});

  final ui.Image image;
  final double t;

  /// Regions of the artwork, in its own pixels (1254 x 1254).
  static const _chassis = Rect.fromLTWH(130, 145, 990, 825);
  static const _wordmark = Rect.fromLTWH(125, 970, 1000, 135);

  static ColorFilter _brightnessSaturate(double b, double s) {
    final m = <double>[
      0.213 + 0.787 * s, 0.715 - 0.715 * s, 0.072 - 0.072 * s, 0, 0, //
      0.213 - 0.213 * s, 0.715 + 0.285 * s, 0.072 - 0.072 * s, 0, 0, //
      0.213 - 0.213 * s, 0.715 - 0.715 * s, 0.072 + 0.928 * s, 0, 0, //
      0, 0, 0, 1, 0,
    ];
    for (var row = 0; row < 3; row++) {
      for (var col = 0; col < 3; col++) {
        m[row * 5 + col] *= b;
      }
    }
    return ColorFilter.matrix(m);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final p = _smooth(t / .65);
    final power = _smooth((t - .48) / .72);
    final settle = _ease((t - 1.05) / .65);
    final wordIn = _smooth((t - 1.32) / .48);

    // Background: a faint glow that warms as the power comes on.
    final centre = Offset(w * .5, h * .48);
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = ui.Gradient.radial(centre, math.max(w, h) * .64, [
          Color.fromARGB(
            255,
            (4 + power * 2).round(),
            (10 + power * 8).round(),
            (14 + power * 10).round(),
          ),
          const Color(0xFF030608),
        ]),
    );

    final scale = 1.035 - .035 * settle;
    final bw = math.min(w * .65, h * .72) * scale;
    final bh = bw * _chassis.height / _chassis.width;
    final ww = bw * .96;
    final wh = ww * _wordmark.height / _wordmark.width;
    final gap = bw * .025;
    final x = (w - bw) / 2;
    final y = (h - bh - wh - gap) / 2;
    final wy = y + bh + gap;
    final chassisRect = Rect.fromLTWH(x, y, bw, bh);

    // The chassis is visible before its LEDs energize.
    if (p > 0) {
      canvas.drawImageRect(
        image,
        _chassis,
        chassisRect,
        Paint()
          ..filterQuality = FilterQuality.medium
          ..colorFilter = _brightnessSaturate(.34, .34)
          ..color = Color.fromRGBO(0, 0, 0, p),
      );
    }

    // The lit artwork, revealed by a travelling control signal.
    if (power > 0) {
      final edge = (power * 1.30 - .15) * bw;
      final soft = bw * .13;
      void revealed(Paint layer) {
        canvas.saveLayer(chassisRect, layer);
        canvas.drawImageRect(
          image,
          _chassis,
          chassisRect,
          Paint()..filterQuality = FilterQuality.medium,
        );
        _wipe(canvas, chassisRect, edge, soft);
        canvas.restore();
      }

      revealed(Paint()..color = Color.fromRGBO(0, 0, 0, p));
      // One restrained, local flare as the pulse passes.
      if (t < 1.25) {
        final a = math.sin(math.pi * power) * .16;
        if (a > 0) {
          revealed(
            Paint()
              ..blendMode = BlendMode.screen
              ..colorFilter = _brightnessSaturate(1.65, 1)
              ..color = Color.fromRGBO(0, 0, 0, a),
          );
        }
      }
    }

    // The original wordmark, written in.
    if (wordIn > 0) {
      final wx = (w - ww) / 2;
      final wordRect = Rect.fromLTWH(wx, wy, ww, wh);
      canvas.saveLayer(wordRect, Paint());
      canvas.drawImageRect(
        image,
        _wordmark,
        wordRect,
        Paint()..filterQuality = FilterQuality.medium,
      );
      _wipe(canvas, wordRect, (wordIn * 1.10 - .05) * ww, ww * .045);
      canvas.restore();
      _electricText(canvas, wordRect, wordIn);
    }
  }

  /// Keeps the layer left of [edge] (inside [rect]), fading over [soft].
  void _wipe(Canvas canvas, Rect rect, double edge, double soft) {
    canvas.drawRect(
      rect,
      Paint()
        ..blendMode = BlendMode.dstIn
        ..shader = ui.Gradient.linear(
          Offset(rect.left + edge - soft, 0),
          Offset(rect.left + edge + soft, 0),
          const [Color(0xFFFFFFFF), Color(0x00FFFFFF)],
        ),
    );
  }

  void _electricText(Canvas canvas, Rect box, double progress) {
    final u = _clamp((t - 1.30) / .60);
    final fade = _smooth(u / .12) * (1 - _smooth((u - .73) / .27));
    if (fade <= 0) return;
    final x = box.left;
    final y = box.top;
    final w = box.width;
    final h = box.height;
    final s = w / 650;
    final head = x + w * progress;
    final cy = y + h * .51;
    final r = _random(7381 + (t * 19).floor());
    final tail = math.max(x - w * .015, head - w * .27);

    canvas.save();
    canvas.clipRect(
      Rect.fromLTWH(x - w * .035, y - h * .34, w * 1.07, h * 1.68),
    );
    final arc = _bolt(
      Offset(tail, cy + h * .12),
      Offset(head, cy - h * .07),
      h * .83,
      6,
      r,
    );
    final intensity = fade * (.74 + .26 * r());

    void stroke(
      List<Offset> points,
      double width,
      Color color,
      double alpha, {
      double blur = 0,
    }) {
      if (alpha <= 0) return;
      final path = Path()..moveTo(points.first.dx, points.first.dy);
      for (final point in points.skip(1)) {
        path.lineTo(point.dx, point.dy);
      }
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..blendMode = BlendMode.screen
        ..color = color.withValues(alpha: _clamp(alpha));
      if (blur > 0) paint.maskFilter = MaskFilter.blur(BlurStyle.normal, blur);
      canvas.drawPath(path, paint);
    }

    // Cyan bloom (the canvas shadowBlur), then a white-hot core.
    stroke(arc, 3.4 * s, const Color(0xFF00D9F5), intensity * .36, blur: 5 * s);
    stroke(arc, 3.4 * s, const Color(0xFF00B9EE), intensity * .36);
    stroke(arc, 1.8 * s, const Color(0xFF36E5FF), intensity * .78);
    stroke(arc, .72 * s, const Color(0xFFECFFFF), intensity);
    for (var j = 0; j < 5; j++) {
      final k = (7 + r() * (arc.length - 12)).floor();
      final o = arc[k];
      final sign = j.isOdd ? 1 : -1;
      final dx = (r() - .25) * h * .55;
      final dy = sign * h * (.25 + r() * .40);
      final branch = _bolt(o, Offset(o.dx + dx, o.dy + dy), h * .37, 4, r);
      stroke(branch, 1.2 * s, const Color(0xFF18CCF2), intensity * .40);
      stroke(branch, .48 * s, const Color(0xFFDBFFFF), intensity * .67);
    }

    // A small reflection on the letters being written; no full-screen flash.
    final glowCentre = Offset(head, cy);
    canvas.drawRect(
      Rect.fromCenter(center: glowCentre, width: h * 2, height: h * 2),
      Paint()
        ..blendMode = BlendMode.screen
        ..shader = ui.Gradient.radial(glowCentre, h * .75, [
          Color.fromRGBO(93, 238, 255, .18 * fade),
          const Color.fromRGBO(0, 185, 235, 0),
        ]),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(PowerOnPainter oldDelegate) =>
      oldDelegate.t != t || oldDelegate.image != image;
}
