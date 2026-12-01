// lib/core/widgets/control_start_stop.dart
import 'package:flutter/material.dart';

import 'gamepad_appbar_controls.dart';
import 'gamepad_control_toolbar.dart';

/// Start / Emergency Stop in the control toolbar.
///
/// A 48 px tall capsule ("▶ Start" / "■ Stop") in the slot after Back, as
/// wide as the toolbar's '@start' slot. Before Start, tapping a locked
/// control says "Tap Start to drive" (`ControlPageMixin.showStartFirstNotice`).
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
