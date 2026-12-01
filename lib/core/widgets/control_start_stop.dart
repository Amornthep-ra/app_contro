// lib/core/widgets/control_start_stop.dart
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../ui/clean_palette.dart';
import 'gamepad_appbar_controls.dart';
import 'gamepad_control_toolbar.dart';

/// Start / Emergency Stop in the control toolbar.
///
/// A 48 px tall capsule ("▶ Start" / "■ Stop") in the slot after Back, as
/// wide as the toolbar's '@start' slot. "Tap Start to drive" points at it
/// while control is off.
class ControlStartStopButton extends StatelessWidget {
  const ControlStartStopButton({
    super.key,
    required this.started,
    required this.busy,
    required this.onPressed,
  });

  /// Height of the tap target (the width comes from the toolbar slot).
  static const double size = 48;

  final bool started;
  final bool busy;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return GamepadStartStopControlButton(
      diameter: size,
      isStarted: started,
      isBusy: busy,
      onPressed: onPressed,
      // A narrow toolbar keeps only ▶ / ■ so it stays on one row.
      showLabel: GamepadControlScope.of(context)?.compactStart != true,
    );
  }
}

/// "Tap Start to drive" label just under the toolbar, pointing up at Start.
///
/// It shows for [showFor] each time control becomes [stopped] (the page
/// opens, Stop, or the app came back from the background) and then fades,
/// so it does not sit over the pad; tapping a locked control still says
/// the same. With animations turned off on the phone it stays until Start.
///
/// Place it as a child of the Stack that holds the controls (directly below
/// the app bar). It ignores touches.
class ControlStartHint extends StatefulWidget {
  const ControlStartHint({
    super.key,
    required this.visible,
    required this.anchorX,
    this.stopped = true,
    this.showFor = defaultShowFor,
    this.label = 'Tap Start to drive',
  });

  static const Duration defaultShowFor = Duration(seconds: 4);

  /// Room for it: a one-row toolbar and no panel open under it.
  final bool visible;

  /// Control is off and not starting: the reason to show it. Each time this
  /// turns true the hint shows again for [showFor].
  final bool stopped;

  final Duration showFor;

  /// Horizontal centre of the Start button, from the left of the body.
  final double anchorX;
  final String label;

  /// Centre of the Start slot in a toolbar measured with
  /// `leadingCount: 2` (Back, then Start/Stop), including its 12 px padding.
  static double anchorXFor(GamepadControlLayout layout) =>
      12 + layout.widths[0] + layout.gapBefore(1) + layout.widths[1] / 2;

  @override
  State<ControlStartHint> createState() => _ControlStartHintState();
}

class _ControlStartHintState extends State<ControlStartHint> {
  Timer? _timer;
  bool _expired = false;

  @override
  void initState() {
    super.initState();
    if (widget.stopped) _arm();
  }

  @override
  void didUpdateWidget(ControlStartHint oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.stopped && !oldWidget.stopped) _arm();
    if (!widget.stopped) _timer?.cancel();
  }

  void _arm() {
    _timer?.cancel();
    _expired = false;
    _timer = Timer(widget.showFor, () {
      if (mounted) setState(() => _expired = true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final show =
        widget.visible && widget.stopped && (!_expired || reduceMotion);
    // Arrow sits under Start: chip padding (12) + half the icon (8).
    return Positioned(
      left: math.max(4, widget.anchorX - 20),
      top: 6,
      child: IgnorePointer(
        child: AnimatedOpacity(
          opacity: show ? 1 : 0,
          duration: const Duration(milliseconds: 300),
          child: !show
              ? const SizedBox.shrink()
              : MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.3,
                  child: Semantics(
                    liveRegion: true,
                    label: widget.label,
                    child: Container(
                      key: const ValueKey('start-hint'),
                      height: 34,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: ShapeDecoration(
                        color: CleanPalette.surface,
                        shape: const StadiumBorder(
                          side: BorderSide(color: CleanPalette.border),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.arrow_upward_rounded,
                            size: 16,
                            color: CleanPalette.success,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            widget.label,
                            maxLines: 1,
                            style: const TextStyle(
                              color: CleanPalette.ink,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}
