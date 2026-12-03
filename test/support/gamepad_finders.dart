import 'package:flutter_test/flutter_test.dart';
import 'package:pb_controller/core/widgets/editable_pad_control.dart';
import 'package:pb_controller/features/gamepad/gamepad_page.dart';
import 'package:pb_controller/features/joystick/joystick/presentation/joystick.dart';

/// The Gamepad page showing [variant] ("4 buttons" / "8 buttons").
Finder findGamepad(GamepadVariant variant) => find.byWidgetPredicate(
  (w) => w is GamepadPage && w.variant == variant,
  description: 'GamepadPage(${variant.name})',
);

/// Every control in the layout editor, on any pad.
final findEditControls = find.byType(EditablePadControl);

/// The Joystick editor's face buttons (△ ✕ □ ○).
final findEditJoyButtons = find.byWidgetPredicate(
  (w) => w is EditablePadControl && kJoyButtonIds.contains(w.id),
  description: 'face buttons in the editor',
);

/// The Joystick editor's sticks.
final findEditJoysticks = find.byWidgetPredicate(
  (w) => w is EditablePadControl && !kJoyButtonIds.contains(w.id),
  description: 'joysticks in the editor',
);
