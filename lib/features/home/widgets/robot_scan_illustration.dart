// lib/features/home/widgets/robot_scan_illustration.dart
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/ui/clean_palette.dart';

/// What the robot on Home is doing.
enum RobotScanMood {
  /// Nothing going on: the robot waits, and plays a little now and then.
  idle,

  /// Looking for a robot or connecting: rings travel outwards, the eyes
  /// look around and the antenna pings.
  searching,

  /// Linked: eyes lit; it still plays now and then.
  connected,

  /// Bluetooth off or the last attempt failed: eyes dimmed, no play.
  unavailable,
}

/// A short bit of play the waiting robot does, one at a time.
enum RobotAntic {
  /// Both eyes close and open, twice.
  blink,

  /// The eyes glance left, then right.
  look,

  /// A small jump with a squash on landing.
  hop,

  /// The head tilts to one side and back, curious.
  tilt,

  /// The antenna wags.
  wiggle,

  /// One eye winks.
  wink,

  /// A quick shimmy from side to side on its wheels.
  shimmy,

  /// Bounces and leans left-right to a beat.
  dance,

  /// Drives off to one side and comes back.
  drive,

  /// Jumps a little, eyes wide.
  surprised,

  /// Eyes droop shut, the head nods, then it snaps awake.
  doze,
}

/// The little robot in Home's connection card, wearing a small gold crown,
/// drawn as vectors on a dotted panel.
///
/// With [animate] on it loops while [RobotScanMood.searching]. While idle
/// or connected it never quite stands still: it breathes, its antenna
/// sways, and every moment or two it plays a short [RobotAntic]. With
/// [animate] off, or when unavailable, it paints one still frame.
class RobotScanIllustration extends StatefulWidget {
  const RobotScanIllustration({
    super.key,
    required this.mood,
    required this.animate,
    this.height = 148,
    this.anticPause = const Duration(milliseconds: 1400),
  });

  final RobotScanMood mood;
  final bool animate;
  final double height;

  /// How long the robot stands still between two antics.
  final Duration anticPause;

  /// The order the antics play in: lively, never the same twice in a row.
  @visibleForTesting
  static const anticOrder = [
    RobotAntic.blink,
    RobotAntic.look,
    RobotAntic.hop,
    RobotAntic.dance,
    RobotAntic.wink,
    RobotAntic.drive,
    RobotAntic.blink,
    RobotAntic.wiggle,
    RobotAntic.surprised,
    RobotAntic.tilt,
    RobotAntic.shimmy,
    RobotAntic.doze,
  ];

  static Duration _durationOf(RobotAntic antic) => switch (antic) {
    RobotAntic.blink => const Duration(milliseconds: 700),
    RobotAntic.look => const Duration(milliseconds: 1500),
    RobotAntic.hop => const Duration(milliseconds: 900),
    RobotAntic.tilt => const Duration(milliseconds: 1300),
    RobotAntic.wiggle => const Duration(milliseconds: 1000),
    RobotAntic.wink => const Duration(milliseconds: 700),
    RobotAntic.shimmy => const Duration(milliseconds: 1000),
    RobotAntic.dance => const Duration(milliseconds: 2200),
    RobotAntic.drive => const Duration(milliseconds: 2000),
    RobotAntic.surprised => const Duration(milliseconds: 1100),
    RobotAntic.doze => const Duration(milliseconds: 2600),
  };

  @override
  State<RobotScanIllustration> createState() => _RobotScanIllustrationState();
}

class _RobotScanIllustrationState extends State<RobotScanIllustration>
    with TickerProviderStateMixin {
  /// The searching loop.
  late final AnimationController _loop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );

  /// The idle breathing and antenna sway, always on while playful.
  late final AnimationController _breath = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );

  /// One antic, start to finish.
  late final AnimationController _play = AnimationController(vsync: this)
    ..addStatusListener(_onPlayStatus);

  Timer? _pause;
  int _nextAntic = 0;
  RobotAntic? _antic;

  bool get _searching =>
      widget.animate && widget.mood == RobotScanMood.searching;

  bool get _playful =>
      widget.animate &&
      (widget.mood == RobotScanMood.idle ||
          widget.mood == RobotScanMood.connected);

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
    if (_searching) {
      if (!_loop.isAnimating) _loop.repeat();
    } else if (_loop.isAnimating || _loop.value != 0) {
      _loop
        ..stop()
        ..value = 0;
    }

    if (_playful) {
      if (!_breath.isAnimating) _breath.repeat();
      if (_antic == null && _pause == null) _schedule();
    } else {
      if (_breath.isAnimating || _breath.value != 0) {
        _breath
          ..stop()
          ..value = 0;
      }
      _pause?.cancel();
      _pause = null;
      if (_antic != null || _play.isAnimating) {
        _play.stop();
        _play.value = 0;
        _antic = null;
      }
    }
  }

  void _schedule() {
    _pause?.cancel();
    _pause = Timer(widget.anticPause, () {
      _pause = null;
      if (!mounted || !_playful) return;
      final antic = RobotScanIllustration
          .anticOrder[_nextAntic % RobotScanIllustration.anticOrder.length];
      _nextAntic++;
      setState(() => _antic = antic);
      _play
        ..duration = RobotScanIllustration._durationOf(antic)
        ..forward(from: 0);
    });
  }

  void _onPlayStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed || !mounted) return;
    setState(() => _antic = null);
    _play.value = 0;
    // The next one is planned only once this one has finished, so a
    // muted ticker (Home covered by another page) pauses the play too.
    if (_playful) _schedule();
  }

  @override
  void dispose() {
    _pause?.cancel();
    _loop.dispose();
    _breath.dispose();
    _play.dispose();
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
          animation: Listenable.merge([_loop, _breath, _play]),
          builder: (context, _) => CustomPaint(
            painter: RobotScanPainter(
              mood: widget.mood,
              // A still frame shows the rings spread out, not collapsed.
              phase: _searching ? _loop.value : null,
              antic: _antic,
              anticT: _antic == null ? 0 : _play.value,
              breath: _playful ? _breath.value : null,
            ),
          ),
        ),
      ),
    );
  }
}

/// Paints the robot for [mood]. [phase] (0 to 1, looping) drives the
/// searching motion; null paints the still frame. [antic] at [anticT]
/// (0 to 1) poses the robot mid-play; every antic starts and ends on the
/// still pose.
class RobotScanPainter extends CustomPainter {
  const RobotScanPainter({
    required this.mood,
    this.phase,
    this.antic,
    this.anticT = 0,
    this.breath,
  });

  final RobotScanMood mood;
  final double? phase;
  final RobotAntic? antic;
  final double anticT;

  /// The idle breathing loop (0 to 1); null when not breathing.
  final double? breath;

  static const _ink = CleanPalette.ink;

  Color get _signal => switch (mood) {
    RobotScanMood.searching => CleanPalette.accent,
    RobotScanMood.connected => CleanPalette.success,
    RobotScanMood.idle => CleanPalette.inkMuted,
    RobotScanMood.unavailable => CleanPalette.inkMuted,
  };

  /// 0 → 1 → 0 over the antic, smooth at both ends.
  double get _bump => math.sin(anticT.clamp(0.0, 1.0) * math.pi);

  /// A full left-right swing that dies away: 0 at both ends.
  double _swing(double turns) =>
      math.sin(anticT * 2 * math.pi * turns) * (1 - anticT);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = CleanPalette.well);
    _paintDots(canvas, size);

    // The robot is drawn in a 260 x 150 space, centred and scaled to fit.
    final u = math.min(size.width / 260, size.height / 150);
    canvas.save();
    // A little below centre, so the crown has room when it jumps.
    canvas.translate(size.width / 2, size.height / 2 + 6 * u);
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

    // --- Pose ---------------------------------------------------------
    // Searching: a gentle bob. Antics move the whole robot or parts.
    var lift = t == null ? 0.0 : -math.sin(t * 2 * math.pi) * 1.6;
    var slide = 0.0;
    var lean = 0.0; // radians, about the wheels' contact line
    var squashY = 1.0;
    var antennaLean = 0.0;
    var look = t == null ? 0.0 : math.sin(t * 2 * math.pi * 2) * 3.4;
    var leftLid = 1.0; // 1 open, 0 closed
    var rightLid = 1.0;
    var eyeScale = 1.0;
    // The crown sits a little askew and lags behind jumps.
    var crownLift = 0.0;
    var crownTilt = -.14;

    // Idle: it breathes (a slight rise and stretch) and the antenna sways.
    final b = breath;
    if (b != null) {
      final wave = math.sin(b * 2 * math.pi);
      lift += -1.6 * (wave + 1) / 2;
      squashY = 1 + .015 * wave;
      antennaLean = .07 * math.sin(b * 2 * math.pi + .9);
    }

    switch (antic) {
      case RobotAntic.blink:
        // Two quick closes.
        final lid = 1 - math.pow(math.sin(anticT * 2 * math.pi), 2).toDouble();
        leftLid = lid;
        rightLid = lid;
      case RobotAntic.wink:
        rightLid = 1 - math.pow(_bump, 3).toDouble();
        lean = -.04 * _bump;
      case RobotAntic.look:
        // Left, then right, then back to the middle.
        look = -5.2 * math.sin(anticT * 2 * math.pi);
        antennaLean = -.10 * math.sin(anticT * 2 * math.pi);
      case RobotAntic.hop:
        // Up and down, then a squash as it lands.
        final air = anticT < .7 ? math.sin(anticT / .7 * math.pi) : 0.0;
        lift = -13 * air;
        final land = anticT < .7 ? 0.0 : math.sin((anticT - .7) / .3 * math.pi);
        squashY = 1 - .10 * land;
        antennaLean = .18 * land;
        // The crown floats off the head at the top and drops back on.
        crownLift = -5 * math.sin(anticT.clamp(0.0, .85) / .85 * math.pi);
        crownTilt += .10 * land;
      case RobotAntic.tilt:
        lean = .16 * _bump;
        look = 2.6 * _bump;
        antennaLean = .10 * _bump;
      case RobotAntic.wiggle:
        antennaLean = .55 * _swing(3);
      case RobotAntic.shimmy:
        slide = 7 * _swing(3);
        lean = .05 * _swing(3);
      case RobotAntic.dance:
        // Four beats: bounce on each, lean the other way each time.
        final beat = (anticT * 4) % 1.0;
        final side = (anticT * 4).floor().isEven ? 1.0 : -1.0;
        final hop = math.sin(beat * math.pi);
        lift = -9 * hop * (1 - anticT * .3);
        crownLift = -3 * hop;
        crownTilt += side * .10 * hop;
        lean = side * .13 * hop;
        antennaLean = -side * .35 * hop;
        look = side * 3 * hop;
      case RobotAntic.drive:
        // Off to the right and back; it leans into the start and the stop.
        final out = math.sin(anticT * math.pi);
        slide = 62 * out;
        final speed = math.cos(anticT * math.pi);
        lean = -.08 * speed * out * 2;
        antennaLean = .30 * speed * out * 2;
        look = 4 * speed;
      case RobotAntic.surprised:
        final pop = anticT < .35 ? math.sin(anticT / .35 * math.pi) : 0.0;
        lift = -11 * pop;
        eyeScale = 1 + .28 * _bump;
        crownLift = -6 * math.sin(anticT.clamp(0.0, .6) / .6 * math.pi);
      case RobotAntic.doze:
        // Lids droop and the head nods, then a quick wake-up.
        if (anticT < .8) {
          final sleepy = math.sin(anticT / .8 * math.pi);
          leftLid = 1 - .85 * sleepy;
          rightLid = leftLid;
          lean = .07 * sleepy * math.sin(anticT * 2 * math.pi * 2.5);
          antennaLean = .25 * sleepy;
          lift = 2 * sleepy;
        } else {
          final wake = math.sin((anticT - .8) / .2 * math.pi);
          lift = -8 * wake;
          eyeScale = 1 + .18 * wake;
          crownLift = -6 * wake;
        }
      case null:
        break;
    }

    const floor = 42.0; // where the wheels touch

    // Soft contact shadow: smaller while the robot is in the air.
    final air = (-lift / 13).clamp(0.0, 1.0);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(slide, floor - 2),
        width: 120 * (1 - .35 * air),
        height: 14 * (1 - .35 * air),
      ),
      Paint()..color = _ink.withValues(alpha: .08 * (1 - .5 * air)),
    );

    canvas.save();
    canvas.translate(slide, floor + lift);
    canvas.rotate(lean);
    canvas.scale(2 - squashY, squashY);
    canvas.translate(0, -floor);

    // Wheels, behind the body.
    for (final x in [-58.0, 58.0]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(x, 22), width: 18, height: 38),
          const Radius.circular(8),
        ),
        solid,
      );
    }

    // Antenna with its tip, hinged where it meets the body.
    const antennaBase = Offset(26, -29);
    canvas.save();
    canvas.translate(antennaBase.dx, antennaBase.dy);
    canvas.rotate(antennaLean);
    const antennaTip = Offset(0, -23);
    canvas.drawLine(Offset.zero, antennaTip, stroke);
    if (t != null) {
      final ping = (t * 2) % 1.0;
      canvas.drawCircle(
        antennaTip,
        4 + 10 * ping,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = _signal.withValues(alpha: .6 * (1 - ping)),
      );
    }
    canvas.drawCircle(antennaTip, 4, Paint()..color = _signal);
    canvas.restore();

    // Body.
    final body = RRect.fromRectAndRadius(
      Rect.fromCenter(center: const Offset(0, 4), width: 104, height: 66),
      const Radius.circular(18),
    );
    canvas.drawRRect(body, fill);
    canvas.drawRRect(body, stroke);

    _paintCrown(canvas, crownLift, crownTilt, stroke);

    // Eyes: the two round sensors on the front.
    final pupilColor = switch (mood) {
      RobotScanMood.idle => _ink,
      RobotScanMood.unavailable => CleanPalette.inkMuted,
      _ => _signal,
    };
    final pupilRadius = mood == RobotScanMood.unavailable ? 3.2 : 5.2;
    void eye(double x, double lid) {
      final centre = Offset(x, -2);
      canvas.save();
      canvas.translate(centre.dx, centre.dy);
      // A closing lid squeezes the eye to a line.
      canvas.scale(eyeScale, (.12 + .88 * lid) * eyeScale);
      canvas.drawCircle(Offset.zero, 13, fill);
      canvas.drawCircle(Offset.zero, 13, stroke);
      if (lid > .25) {
        canvas.drawCircle(
          Offset(look.clamp(-6.0, 6.0), 0),
          pupilRadius,
          Paint()..color = pupilColor,
        );
      }
      canvas.restore();
    }

    eye(-22, leftLid);
    eye(22, rightLid);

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

  /// A small gold crown on the head, left of the antenna.
  void _paintCrown(Canvas canvas, double lift, double tilt, Paint stroke) {
    const gold = Color(0xFFF5B83D);
    const jewel = Color(0xFFE5484D);
    canvas.save();
    // Pivot on the middle of its band, which rests on the head (y = -29).
    canvas.translate(-10, -30 + lift);
    canvas.rotate(tilt);
    final crown = Path()
      ..moveTo(-18, 0)
      ..lineTo(-18, -8)
      ..lineTo(-21, -21)
      ..lineTo(-9, -12)
      ..lineTo(0, -24)
      ..lineTo(9, -12)
      ..lineTo(21, -21)
      ..lineTo(18, -8)
      ..lineTo(18, 0)
      ..close();
    canvas.drawPath(crown, Paint()..color = gold);
    canvas.drawPath(crown, stroke..strokeWidth = 2.2);
    // The band.
    canvas.drawLine(const Offset(-18, -7), const Offset(18, -7), stroke);
    // Balls on the points and a jewel on the band.
    final ball = Paint()..color = gold;
    for (final tip in const [
      Offset(-21, -21),
      Offset(0, -24),
      Offset(21, -21),
    ]) {
      canvas.drawCircle(tip, 3, ball);
      canvas.drawCircle(tip, 3, stroke..strokeWidth = 1.8);
    }
    canvas.drawCircle(const Offset(0, -3.5), 2.6, Paint()..color = jewel);
    stroke.strokeWidth = 2.6;
    canvas.restore();
  }

  @override
  bool shouldRepaint(RobotScanPainter oldDelegate) =>
      oldDelegate.mood != mood ||
      oldDelegate.phase != phase ||
      oldDelegate.antic != antic ||
      oldDelegate.anticT != anticT ||
      oldDelegate.breath != breath;
}
