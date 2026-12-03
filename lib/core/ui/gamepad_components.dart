//lib/core/ui/gamepad_components.dart
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:vibration/vibration.dart';

import 'pad_button_face.dart';

DateTime? _lastHapticAt;
const _hapticCooldown = Duration(milliseconds: 15);

void _buzz() {
  final now = DateTime.now();
  if (_lastHapticAt != null &&
      now.difference(_lastHapticAt!) < _hapticCooldown) {
    return;
  }
  _lastHapticAt = now;
  try {
    Vibration.vibrate(duration: 40, amplitude: 255);
  } catch (_) {}
  try {
    HapticFeedback.heavyImpact();
  } catch (_) {}
  try {
    SystemSound.play(SystemSoundType.click);
  } catch (_) {}
}

void gamepadBuzz() => _buzz();

/// A round pad button held to drive: sends [sendValue] down while a finger
/// is on it. Drawn as a vector key ([PadButtonFace]).
class GamepadPadHoldButton extends StatefulWidget {
  final String label;
  final String sendValue;
  final PadGlyph glyph;
  final double diameter;
  final bool showLabel;
  final bool lightImpactBeforeBuzz;
  final void Function(String id, bool isDown)? onPressChanged;

  /// Input was cleared by the page: drop the pressed look without
  /// reporting a release. A finger still down stays ignored until every
  /// finger on the button lifts (CircularHoldDetector reports no new
  /// press while one is held).
  final Listenable? resetSignal;

  const GamepadPadHoldButton({
    super.key,
    required this.label,
    required this.sendValue,
    required this.glyph,
    this.diameter = 120,
    this.showLabel = true,
    this.lightImpactBeforeBuzz = false,
    this.onPressChanged,
    this.resetSignal,
  });

  @override
  State<GamepadPadHoldButton> createState() => _GamepadPadHoldButtonState();
}

class _GamepadPadHoldButtonState extends State<GamepadPadHoldButton> {
  bool _pressed = false;

  @override
  void initState() {
    super.initState();
    widget.resetSignal?.addListener(_onInputReset);
  }

  @override
  void didUpdateWidget(GamepadPadHoldButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.resetSignal != widget.resetSignal) {
      oldWidget.resetSignal?.removeListener(_onInputReset);
      widget.resetSignal?.addListener(_onInputReset);
    }
  }

  @override
  void dispose() {
    widget.resetSignal?.removeListener(_onInputReset);
    super.dispose();
  }

  void _onInputReset() {
    if (_pressed) setState(() => _pressed = false);
  }

  void _onDown() {
    if (_pressed) return;
    setState(() => _pressed = true);
    if (widget.lightImpactBeforeBuzz) {
      HapticFeedback.lightImpact();
    }
    _buzz();
    widget.onPressChanged?.call(widget.sendValue, true);
  }

  void _onUpOrCancel() {
    if (!_pressed) return;
    setState(() => _pressed = false);
    widget.onPressChanged?.call(widget.sendValue, false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final coreButton = SizedBox(
      width: widget.diameter,
      height: widget.diameter,
      child: AnimatedScale(
        scale: _pressed ? kPadButtonPressedScale : 1.0,
        duration: const Duration(milliseconds: 70),
        curve: Curves.easeOutCubic,
        child: PadButtonFace(glyph: widget.glyph, pressed: _pressed),
      ),
    );

    final holdArea = CircularHoldDetector(
      onHoldChanged: (held) => held ? _onDown() : _onUpOrCancel(),
      child: coreButton,
    );
    return widget.showLabel
        ? Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              holdArea,
              const SizedBox(height: 4),
              SizedBox(
                height: 18,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(widget.label, style: theme.textTheme.bodyMedium),
                ),
              ),
            ],
          )
        : holdArea;
  }
}

/// Reports a round control as held while at least one finger that went down
/// on it is still on it.
///
/// Only touches inside the circle (the largest one that fits [child]) hit
/// it, so the square corners of one round button never take a touch meant
/// for the neighbour under them. Each finger is tracked on its own: lifting
/// a second finger keeps the button held while the first stays down, and a
/// finger that slides more than [releaseTolerance] radii from the centre
/// lets go.
class CircularHoldDetector extends StatefulWidget {
  const CircularHoldDetector({
    super.key,
    required this.onHoldChanged,
    required this.child,
    this.releaseTolerance = 1.3,
  });

  final ValueChanged<bool> onHoldChanged;
  final Widget child;
  final double releaseTolerance;

  @override
  State<CircularHoldDetector> createState() => _CircularHoldDetectorState();
}

class _CircularHoldDetectorState extends State<CircularHoldDetector> {
  final Set<int> _pointers = <int>{};

  void _down(PointerDownEvent event) {
    final wasHeld = _pointers.isNotEmpty;
    _pointers.add(event.pointer);
    if (!wasHeld) widget.onHoldChanged(true);
  }

  void _release(int pointer) {
    if (!_pointers.remove(pointer)) return;
    if (_pointers.isEmpty) widget.onHoldChanged(false);
  }

  void _move(PointerMoveEvent event) {
    if (!_pointers.contains(event.pointer)) return;
    final size = context.size;
    if (size == null) return;
    final radius = size.shortestSide / 2;
    final fromCentre = event.localPosition - size.center(Offset.zero);
    if (fromCentre.distance > radius * widget.releaseTolerance) {
      _release(event.pointer);
    }
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: _down,
    onPointerMove: _move,
    onPointerUp: (event) => _release(event.pointer),
    onPointerCancel: (event) => _release(event.pointer),
    child: CircularHitArea(child: widget.child),
  );
}

/// Hit-tests [child] only inside the largest circle that fits it. Painting
/// is not clipped, so glows and shadows still show outside the circle.
class CircularHitArea extends SingleChildRenderObjectWidget {
  const CircularHitArea({super.key, super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderCircularHitArea();
}

class _RenderCircularHitArea extends RenderProxyBox {
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    final radius = size.shortestSide / 2;
    if ((position - size.center(Offset.zero)).distance > radius) return false;
    return super.hitTest(result, position: position);
  }
}
