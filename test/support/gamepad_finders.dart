import 'package:flutter_test/flutter_test.dart';
import 'package:pb_controller/features/gamepad/gamepad_page.dart';

/// The Gamepad page showing [variant] ("4 buttons" / "8 buttons").
Finder findGamepad(GamepadVariant variant) => find.byWidgetPredicate(
  (w) => w is GamepadPage && w.variant == variant,
  description: 'GamepadPage(${variant.name})',
);
