// lib/features/joystick/joystick/joystick_view.dart
import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../../core/ui/gamepad_components.dart';
import '../../../core/ui/pad_button_face.dart';
import 'joystick_controller.dart';
import 'joystick_theme.dart';

class JoystickView extends StatefulWidget {
  /// The knob (tests find it to check where it is).
  static const knobKey = ValueKey<String>('joystick-knob');

  final JoystickController controller;
  final bool isLeft;
  final void Function(double x, double y)? onChanged;
  final JoystickAxisLock axisLock;

  /// Fires when the page cleared its input (Stop, reconnect, app paused).
  /// The knob springs back to the centre and a finger still on the stick
  /// is ignored until it lifts, so the screen matches what the robot got.
  final Listenable? resetSignal;

  const JoystickView({
    super.key,
    required this.controller,
    this.isLeft = true,
    this.onChanged,
    this.axisLock = JoystickAxisLock.none,
    this.resetSignal,
  });

  @override
  State<JoystickView> createState() => _JoystickViewState();
}

class _JoystickViewState extends State<JoystickView>
    with SingleTickerProviderStateMixin {
  Offset _knob = Offset.zero;
  Offset _resetStart = Offset.zero;
  late AnimationController _resetCtrl;

  /// A finger is on the stick.
  bool _dragging = false;

  /// Input was reset while a finger was on the stick: ignore that finger
  /// until it lifts.
  bool _ignoreUntilLift = false;

  Size _lastSize = Size.zero;

  /// The Y- / Y+ / X- / X+ chip (text and places unchanged: the Arduino
  /// library's axes, Y- up).
  Widget _axisBadge(String label) => DecoratedBox(
    decoration: BoxDecoration(
      color: PadControlColors.axisChip,
      borderRadius: BorderRadius.circular(999),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      child: Text(
        label,
        style: const TextStyle(
          color: PadControlColors.axisText,
          fontSize: 10,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.2,
        ),
      ),
    ),
  );

  @override
  void initState() {
    super.initState();

    _resetCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 100),
    );

    _resetCtrl.addListener(() {
      setState(() {
        _knob = Offset.lerp(
          _resetStart,
          Offset.zero,
          Curves.easeOutCubic.transform(_resetCtrl.value),
        )!;
      });
    });
    widget.resetSignal?.addListener(_onInputReset);
  }

  @override
  void didUpdateWidget(JoystickView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.resetSignal != widget.resetSignal) {
      oldWidget.resetSignal?.removeListener(_onInputReset);
      widget.resetSignal?.addListener(_onInputReset);
    }
  }

  @override
  void dispose() {
    widget.resetSignal?.removeListener(_onInputReset);
    _resetCtrl.dispose();
    super.dispose();
  }

  /// The page already zeroed the values; only the knob and the held finger
  /// need handling here (no onChanged, nothing is sent).
  void _onInputReset() {
    // Redraw too: the knob drops its "held" colour at once.
    if (_dragging) setState(() => _ignoreUntilLift = true);
    if (_knob == Offset.zero) return;
    _resetStart = _knob;
    _resetCtrl.forward(from: 0);
  }

  void _onPanStart(DragStartDetails d) => _onDrag(d.localPosition);
  void _onPanUpdate(DragUpdateDetails d) => _onDrag(d.localPosition);
  void _onPanEnd(DragEndDetails d) => _onRelease();

  void _onDrag(Offset localPos) {
    _dragging = true;
    if (_ignoreUntilLift) return;
    _resetCtrl.stop();
    if (_lastSize.width <= 0 || _lastSize.height <= 0) return;

    final side = _lastSize.shortestSide;
    final radius = side / 2;

    final knobSizePx = side * (joystickTheme.knobSize / joystickTheme.size);
    final knobRadius = knobSizePx / 2;

    final center = Offset(radius, radius);
    Offset delta = localPos - center;

    if (widget.axisLock == JoystickAxisLock.yOnly) {
      delta = Offset(0, delta.dy);
    } else if (widget.axisLock == JoystickAxisLock.xOnly) {
      delta = Offset(delta.dx, 0);
    }

    final maxDist = radius - knobRadius;
    if (maxDist <= 0) return;

    if (delta.distance > maxDist) {
      delta = Offset.fromDirection(delta.direction, maxDist);
    }

    setState(() => _knob = delta);
    _emitWith(maxDist);
  }

  void _onRelease() {
    _dragging = false;
    if (_ignoreUntilLift) {
      // The reset already zeroed the values and sent the knob home.
      _ignoreUntilLift = false;
      return;
    }
    _resetStart = _knob;
    // Control stops immediately; the return animation is visual only.
    if (widget.isLeft) {
      widget.controller.setLeftJoystick(0, 0);
    } else {
      widget.controller.setRightJoystick(0, 0);
    }
    widget.onChanged?.call(0, 0);
    _resetCtrl.forward(from: 0);
  }

  void _emitWith(double maxDist) {
    var nx = (_knob.dx / maxDist).clamp(-1.0, 1.0);
    var ny = (_knob.dy / maxDist).clamp(-1.0, 1.0);

    if (widget.axisLock == JoystickAxisLock.yOnly) {
      nx = 0.0;
    } else if (widget.axisLock == JoystickAxisLock.xOnly) {
      ny = 0.0;
    }

    if (widget.isLeft) {
      widget.controller.setLeftJoystick(nx, ny);
    } else {
      widget.controller.setRightJoystick(nx, ny);
    }
    widget.onChanged?.call(nx, ny);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final side = constraints.biggest.shortestSide;
        final size = side > 0 ? side : joystickTheme.size;

        _lastSize = Size(size, size);

        final radius = size / 2;
        final knobSizePx = size * (joystickTheme.knobSize / joystickTheme.size);
        final knobRadius = knobSizePx / 2;
        final held = _dragging && !_ignoreUntilLift;

        return SizedBox(
          width: size,
          height: size,
          // Only the round base takes touches: a touch in a corner of the
          // box would put the knob straight at the rim (full speed).
          child: CircularHitArea(
            child: GestureDetector(
              onPanDown: (details) => _onDrag(details.localPosition),
              onPanStart: _onPanStart,
              onPanUpdate: _onPanUpdate,
              onPanEnd: _onPanEnd,
              onPanCancel: _onRelease,
              behavior: HitTestBehavior.opaque,
              child: Stack(
                clipBehavior: Clip.none,
                fit: StackFit.expand,
                children: [
                  Positioned.fill(
                    child: RepaintBoundary(
                      child: CustomPaint(
                        painter: _StickBasePainter(
                          knobSize: knobSizePx,
                          axisLock: widget.axisLock,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: -8,
                    left: size / 2,
                    child: FractionalTranslation(
                      translation: const Offset(-0.5, -1),
                      child: _axisBadge('Y-'),
                    ),
                  ),
                  Positioned(
                    top: size + 8,
                    left: size / 2,
                    child: FractionalTranslation(
                      translation: const Offset(-0.5, 0),
                      child: _axisBadge('Y+'),
                    ),
                  ),
                  Positioned(
                    left: -8,
                    top: size / 2,
                    child: FractionalTranslation(
                      translation: const Offset(-1, -0.5),
                      child: _axisBadge('X-'),
                    ),
                  ),
                  Positioned(
                    left: size + 8,
                    top: size / 2,
                    child: FractionalTranslation(
                      translation: const Offset(0, -0.5),
                      child: _axisBadge('X+'),
                    ),
                  ),
                  Positioned(
                    left: radius + _knob.dx - knobRadius,
                    top: radius + _knob.dy - knobRadius,
                    child: SizedBox(
                      key: JoystickView.knobKey,
                      width: knobSizePx,
                      height: knobSizePx,
                      child: CustomPaint(
                        painter: _StickKnobPainter(held: held),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

enum JoystickAxisLock { none, xOnly, yOnly }

/// The joystick's base: grey well, hairline edge, a lighter travel area and
/// cross guides; an axis-locked stick shows its one axis line.
class _StickBasePainter extends CustomPainter {
  const _StickBasePainter({required this.knobSize, required this.axisLock});

  final double knobSize;
  final JoystickAxisLock axisLock;

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.shortestSide;
    if (!(side > 0) || !side.isFinite) return;
    final centre = size.center(Offset.zero);
    final r = side / 2;
    final travel = math.max(0.0, r - knobSize / 2);

    canvas.drawCircle(
      centre + Offset(0, side * 0.02),
      r * 0.985,
      Paint()
        ..color = PadControlColors.shadow
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, side * 0.03),
    );
    canvas.drawCircle(centre, r, Paint()..color = PadControlColors.stickBase);
    canvas.drawCircle(
      centre,
      r - 0.5,
      Paint()
        ..color = PadControlColors.stickBaseEdge
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
    canvas.drawCircle(
      centre,
      travel * 0.78,
      Paint()..color = PadControlColors.stickTravel,
    );

    final guide = Paint()
      ..color = PadControlColors.stickGuide
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;
    if (axisLock != JoystickAxisLock.yOnly) {
      canvas.drawLine(
        centre + Offset(-travel, 0),
        centre + Offset(travel, 0),
        guide,
      );
    }
    if (axisLock != JoystickAxisLock.xOnly) {
      canvas.drawLine(
        centre + Offset(0, -travel),
        centre + Offset(0, travel),
        guide,
      );
    }
    if (axisLock != JoystickAxisLock.none) {
      final lock = Paint()
        ..color = PadControlColors.axisText
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round;
      final along = axisLock == JoystickAxisLock.yOnly
          ? Offset(0, travel)
          : Offset(travel, 0);
      canvas.drawLine(centre - along, centre + along, lock);
    }
  }

  @override
  bool shouldRepaint(_StickBasePainter old) =>
      old.knobSize != knobSize || old.axisLock != axisLock;
}

/// The knob: ink with a faint ring, the accent while a finger drags it.
class _StickKnobPainter extends CustomPainter {
  const _StickKnobPainter({required this.held});

  final bool held;

  @override
  void paint(Canvas canvas, Size size) {
    final d = size.shortestSide;
    if (!(d > 0) || !d.isFinite) return;
    final centre = size.center(Offset.zero);
    final r = d / 2;
    if (held) {
      canvas.drawCircle(
        centre,
        r * 1.35,
        Paint()..color = PadControlColors.pressed.withValues(alpha: 0.14),
      );
    } else {
      canvas.drawCircle(
        centre + Offset(0, d * 0.07),
        r,
        Paint()
          ..color = PadControlColors.shadow.withValues(alpha: 0.22)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, d * 0.08),
      );
    }
    canvas.drawCircle(
      centre,
      r,
      Paint()
        ..color = held ? PadControlColors.pressed : PadControlColors.knob,
    );
    canvas.drawCircle(
      centre,
      r * 0.62,
      Paint()
        ..color = PadControlColors.knobRing
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.0, d * 0.04),
    );
  }

  @override
  bool shouldRepaint(_StickKnobPainter old) => old.held != held;
}
