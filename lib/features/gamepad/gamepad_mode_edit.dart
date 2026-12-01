// lib/features/gamepad/gamepad_mode_edit.dart
import 'gamepad_page.dart';

/// 8 BTN: the Gamepad page with its "8 buttons" layout. Kept while the
/// routes, Home and tests still name it (docs/GAMEPAD_MERGE_PLAN.md, P4).
class GamepadModeEdit extends GamepadPage {
  const GamepadModeEdit({
    super.key,
    super.acquireControl,
    super.openOnArrival,
    super.sendControlPacket,
  }) : super(variant: GamepadVariant.eight);
}
