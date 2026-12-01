// lib/core/ui/control_speed.dart
import 'package:shared_preferences/shared_preferences.dart';

import '../ble/joystick_packet.dart';

/// The three quick speeds. Their values match the Arduino library's
/// `PB_SpeedFromLevel()` (25 / 50 / 100), so a sketch reading the level and
/// one reading `PB_GetDriveSpeed()` drive the robot at the same speed.
enum ControlSpeedLevel {
  lo('Lo', 25, kBleBtnSpeedLow),
  med('Med', 50, kBleBtnSpeedMid),
  hi('Hi', 100, kBleBtnSpeedHigh);

  const ControlSpeedLevel(this.label, this.value, this.bleButton);

  final String label;

  /// Drive and Turn, 0–100, when this level is picked.
  final int value;

  /// Speed button sent with every control packet (Lo 9, Med 10, Hi 11):
  /// `PB_GetSpeedLevel()` reads it as 1 / 2 / 4.
  final int bleButton;

  /// `PB_GetSpeedLevel()` bit value (Lo 1, Med 2, Hi 4).
  int get levelBit => 1 << (bleButton - kBleBtnSpeedLow);

  static ControlSpeedLevel? fromLabel(Object? label) {
    for (final level in values) {
      if (level.label == label) return level;
    }
    return null;
  }
}

/// Drive and Turn speed, 0–100, shared by 4 BTN and 8 BTN: they are sent
/// as LX and RX (0–1), which the library reads with `PB_GetDriveSpeed()` /
/// `PB_GetTurnSpeed()` in both modes.
class ControlSpeed {
  const ControlSpeed(int drive, int turn)
    : drive = drive < 0 ? 0 : (drive > 100 ? 100 : drive),
      turn = turn < 0 ? 0 : (turn > 100 ? 100 : turn);

  ControlSpeed.forLevel(ControlSpeedLevel level)
    : this(level.value, level.value);

  /// First start: Med, as both pages used before.
  static const initial = ControlSpeed(50, 50);

  final int drive;
  final int turn;

  /// Level sent with the packet: the one nearest Drive (up to 37 Lo, up to
  /// 75 Med, above Hi), so a sketch that only reads the level still drives
  /// close to the speed set here.
  ControlSpeedLevel get level => drive <= 37
      ? ControlSpeedLevel.lo
      : (drive <= 75 ? ControlSpeedLevel.med : ControlSpeedLevel.hi);

  /// The quick level these values were set by, or null for a custom speed
  /// (Drive and Turn not both 25, 50 or 100).
  ControlSpeedLevel? get exactLevel {
    if (drive != turn) return null;
    for (final level in ControlSpeedLevel.values) {
      if (level.value == drive) return level;
    }
    return null;
  }

  /// Toolbar wording: "Med" for a quick level, else the Drive value.
  String get shortLabel => exactLevel?.label ?? '$drive';

  ControlSpeed copyWith({int? drive, int? turn}) =>
      ControlSpeed(drive ?? this.drive, turn ?? this.turn);

  @override
  bool operator ==(Object other) =>
      other is ControlSpeed && other.drive == drive && other.turn == turn;

  @override
  int get hashCode => Object.hash(drive, turn);

  @override
  String toString() => 'ControlSpeed($drive, $turn)';
}

/// Saves the one speed both pages use, so switching between 4 BTN and
/// 8 BTN keeps the robot at the same speed.
abstract final class ControlSpeedStore {
  static const driveKey = 'control_drive_speed';
  static const turnKey = 'control_turn_speed';

  /// 8 BTN's keys before the speed was shared; read once as a fallback.
  static const _legacyDriveKey = 'gp8_drive_speed';
  static const _legacyTurnKey = 'gp8_turn_speed';

  static Future<ControlSpeed> load() async {
    final prefs = await SharedPreferences.getInstance();
    final drive = prefs.getInt(driveKey) ?? prefs.getInt(_legacyDriveKey);
    final turn = prefs.getInt(turnKey) ?? prefs.getInt(_legacyTurnKey);
    if (drive == null && turn == null) return ControlSpeed.initial;
    return ControlSpeed(drive ?? turn!, turn ?? drive!);
  }

  static Future<void> save(ControlSpeed speed) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(driveKey, speed.drive);
    await prefs.setInt(turnKey, speed.turn);
  }
}
