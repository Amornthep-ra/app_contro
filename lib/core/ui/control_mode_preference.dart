import 'package:shared_preferences/shared_preferences.dart';

import 'control_mode.dart';

/// The last control mode the user opened. This deliberately does not keep
/// live control state such as pressed buttons or active BLE commands.
class ControlModePreference {
  ControlModePreference._();

  static const _key = 'last_control_mode';

  static Future<ControlMode> load() async {
    final prefs = await SharedPreferences.getInstance();
    return switch (prefs.getString(_key)) {
      'eight_button' => ControlMode.eightButton,
      'joystick' => ControlMode.joystick,
      _ => ControlMode.fourButton,
    };
  }

  /// The Gamepad layout ("4 buttons" / "8 buttons") used last, kept while
  /// Joystick is open so Settings can offer it again.
  static const _gamepadKey = 'last_gamepad_mode';

  static Future<ControlMode> loadLastGamepad() async {
    final prefs = await SharedPreferences.getInstance();
    final value = prefs.getString(_gamepadKey) ?? prefs.getString(_key);
    return value == 'eight_button'
        ? ControlMode.eightButton
        : ControlMode.fourButton;
  }

  static Future<void> save(ControlMode mode) async {
    final prefs = await SharedPreferences.getInstance();
    final value = switch (mode) {
      ControlMode.fourButton => 'four_button',
      ControlMode.eightButton => 'eight_button',
      ControlMode.joystick => 'joystick',
    };
    await prefs.setString(_key, value);
    if (mode != ControlMode.joystick) {
      await prefs.setString(_gamepadKey, value);
    }
  }
}
