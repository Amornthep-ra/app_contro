// lib/features/gamepad/gamepad_4_button_page.dart
import 'gamepad_page.dart';

/// 4 BTN: the Gamepad page with its "4 buttons" layout. Kept while the
/// routes, Home and tests still name it (docs/GAMEPAD_MERGE_PLAN.md, P4).
class Gamepad4ButtonPage extends GamepadPage {
  const Gamepad4ButtonPage({
    super.key,
    super.acquireControl,
    super.openOnArrival,
    super.sendControlPacket,
  }) : super(variant: GamepadVariant.four);
}
