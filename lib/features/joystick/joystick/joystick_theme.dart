// lib/features/joystick/joystick/joystick_theme.dart

/// Joystick geometry. The knob's share of the stick sets how far it can
/// travel (radius minus knob radius), which scales the X / Y values sent
/// to the robot: keep it. Colours are in PadControlColors.
class JoystickTheme {
  final double size;
  final double knobSize;

  const JoystickTheme({this.size = 200, this.knobSize = 80});
}

const joystickTheme = JoystickTheme(size: 200, knobSize: 60);
