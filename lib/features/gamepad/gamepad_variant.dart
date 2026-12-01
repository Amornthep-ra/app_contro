import 'package:flutter/widgets.dart';

import '../../core/ble/joystick_packet.dart';
import '../../core/ui/control_mode.dart';
import '../../core/ui/control_preset_store.dart';
import '../../core/ui/control_speed.dart';
import '../../core/ui/gamepad_assets.dart';
import '../../core/ui/gamepad_edit_metrics.dart';
import '../../core/widgets/gamepad_edit_shared.dart';

/// Command letters shown in CMD and sent as each pad button's value.
/// Unchanged from the 4 BTN / 8 BTN pages (the Arduino examples read them).
const String kIdle = '0';
const String kCmdUp = 'F';
const String kCmdDown = 'B';
const String kCmdLeft = 'L';
const String kCmdRight = 'R';
const String kCmdTriangle = 'T';
const String kCmdCross = 'X';
const String kCmdSquare = 'S';
const String kCmdCircle = 'C';

/// BLE button of each command letter (`joystick_packet.dart`).
const Map<String, int> kGamepadBleButtons = {
  kCmdUp: kBleBtnUp,
  kCmdDown: kBleBtnDown,
  kCmdLeft: kBleBtnLeft,
  kCmdRight: kBleBtnRight,
  kCmdTriangle: kBleBtnTriangle,
  kCmdCross: kBleBtnCross,
  kCmdSquare: kBleBtnSquare,
  kCmdCircle: kBleBtnCircle,
};

/// The two layouts of the Gamepad mode: "4 buttons" (arrows only) and
/// "8 buttons" (arrows plus △ ✕ □ ○). Each keeps its own saved layout and
/// Saved layouts; the robot gets the same packet format from both.
enum GamepadVariant { four, eight }

/// One pad button: its layout id, the name in the Buttons sheet, the
/// command letter it sends and its artwork.
@immutable
class GamepadButtonSpec {
  const GamepadButtonSpec(this.id, this.label, this.sendValue, this.asset);

  final String id;
  final String label;
  final String sendValue;
  final String asset;
}

/// Buttons that are added and removed together in one saved list (one
/// group of the Buttons sheet).
@immutable
class GamepadButtonGroup {
  const GamepadButtonGroup({
    required this.title,
    required this.prefsKey,
    required this.presetKey,
    required this.buttons,
  });

  /// Title in the Buttons sheet.
  final String title;

  /// SharedPreferences key of the group's active ids.
  final String prefsKey;

  /// Key of the group's active ids in a Saved layout.
  final String presetKey;

  final List<GamepadButtonSpec> buttons;

  Set<String> get ids => {for (final b in buttons) b.id};
}

/// Everything that differs between the Gamepad variants. The page itself
/// ([GamepadPage]) is shared.
@immutable
class GamepadVariantSpec {
  const GamepadVariantSpec({
    required this.variant,
    required this.controlMode,
    required this.ownerName,
    required this.groups,
    required this.layoutKey,
    required this.presets,
    required this.telemetrySample,
    required this.telemetry,
    required this.defaultLayout,
    this.legacyHalfLayoutKeys,
    this.maxPresses,
  });

  final GamepadVariant variant;
  final ControlMode controlMode;

  /// BLE traffic owner name (logs).
  final String ownerName;
  final List<GamepadButtonGroup> groups;

  /// SharedPreferences key of the saved layout.
  final String layoutKey;

  /// Left / right half layouts saved before [layoutKey] existed; read once
  /// when [layoutKey] is missing.
  final (String left, String right)? legacyHalfLayoutKeys;
  final ControlPresetStore presets;

  /// Widest CMD value, so the toolbar slot never changes size.
  final String telemetrySample;

  /// CMD value for the buttons byte (1-8) and the current speed.
  final String Function(int buttonsByte, ControlSpeed speed) telemetry;
  final Map<String, GamepadButtonLayout> Function(Size panel, List<String> ids)
  defaultLayout;

  /// Most pad buttons held at once; null for no limit.
  final int? maxPresses;

  Iterable<GamepadButtonSpec> get buttons => groups.expand((g) => g.buttons);

  GamepadButtonSpec? buttonFor(String id) {
    for (final b in buttons) {
      if (b.id == id) return b;
    }
    return null;
  }

  GamepadButtonGroup? groupOf(String id) {
    for (final g in groups) {
      if (g.ids.contains(id)) return g;
    }
    return null;
  }

  static GamepadVariantSpec of(GamepadVariant variant) => switch (variant) {
    GamepadVariant.four => throw UnimplementedError('4 buttons: P1b'),
    GamepadVariant.eight => eight,
  };

  static final eight = GamepadVariantSpec(
    variant: GamepadVariant.eight,
    controlMode: ControlMode.eightButton,
    ownerName: 'gamepad_8',
    groups: const [
      GamepadButtonGroup(
        title: 'Left pad',
        prefsKey: 'gp8_active_left',
        presetKey: 'leftActive',
        buttons: [
          GamepadButtonSpec('L:up', 'Up', kCmdUp, kGamepad8AssetUp),
          GamepadButtonSpec('L:down', 'Down', kCmdDown, kGamepad8AssetDown),
          GamepadButtonSpec('L:left', 'Left', kCmdLeft, kGamepad8AssetLeft),
          GamepadButtonSpec('L:right', 'Right', kCmdRight, kGamepad8AssetRight),
        ],
      ),
      GamepadButtonGroup(
        title: 'Right pad',
        prefsKey: 'gp8_active_right',
        presetKey: 'rightActive',
        buttons: [
          GamepadButtonSpec(
            'R:triangle',
            'Triangle',
            kCmdTriangle,
            kGamepad8AssetTriangle,
          ),
          GamepadButtonSpec('R:cross', 'Cross', kCmdCross, kGamepad8AssetCross),
          GamepadButtonSpec(
            'R:square',
            'Square',
            kCmdSquare,
            kGamepad8AssetSquare,
          ),
          GamepadButtonSpec(
            'R:circle',
            'Circle',
            kCmdCircle,
            kGamepad8AssetCircle,
          ),
        ],
      ),
    ],
    layoutKey: 'gp8_layout_all',
    legacyHalfLayoutKeys: ('gp8_layout_left', 'gp8_layout_right'),
    presets: const ControlPresetStore('gp8'),
    telemetrySample: 'CMD = 255 | DRV = 100% | TRN = 100%',
    telemetry: (byte, speed) =>
        '= $byte | DRV = ${speed.drive}% | TRN = ${speed.turn}%',
    defaultLayout: _eightDefaultLayout,
    maxPresses: 2,
  );
}

/// 8 buttons: a D-pad at 20 % of the pad's width and △ ✕ □ ○ at 80 %.
Map<String, GamepadButtonLayout> _eightDefaultLayout(
  Size size,
  List<String> ids,
) {
  final w = size.width;
  final h = size.height;
  final s = GamepadEditMetrics.panelUnit(size);
  final btn = s * 0.30;
  final gap = s * 0.08;
  final frame = GamepadEditMetrics.defaultLayoutFrame(size);
  final cy = frame.center.dy;
  GamepadButtonLayout make(double x, double y) {
    return GamepadButtonLayout(x / w, y / h, btn / s);
  }

  final suffixMap = <String, String>{};
  for (final id in ids) {
    final parts = id.split(':');
    final key = parts.length > 1 ? parts[1] : id;
    suffixMap[key] = id;
  }
  final out = <String, GamepadButtonLayout>{};
  final hasMove =
      suffixMap.containsKey('up') ||
      suffixMap.containsKey('down') ||
      suffixMap.containsKey('left') ||
      suffixMap.containsKey('right');
  final hasAction =
      suffixMap.containsKey('triangle') ||
      suffixMap.containsKey('cross') ||
      suffixMap.containsKey('square') ||
      suffixMap.containsKey('circle');
  if (hasMove) {
    final cxLeft = frame.left + frame.width * 0.20;
    if (suffixMap.containsKey('up')) {
      out[suffixMap['up']!] = make(cxLeft, cy - gap - btn / 2);
    }
    if (suffixMap.containsKey('down')) {
      out[suffixMap['down']!] = make(cxLeft, cy + gap + btn / 2);
    }
    if (suffixMap.containsKey('left')) {
      out[suffixMap['left']!] = make(cxLeft - gap - btn / 2, cy);
    }
    if (suffixMap.containsKey('right')) {
      out[suffixMap['right']!] = make(cxLeft + gap + btn / 2, cy);
    }
  }
  if (hasAction) {
    final cxRight = frame.left + frame.width * 0.80;
    if (suffixMap.containsKey('triangle')) {
      out[suffixMap['triangle']!] = make(cxRight, cy - gap - btn / 2);
    }
    if (suffixMap.containsKey('cross')) {
      out[suffixMap['cross']!] = make(cxRight, cy + gap + btn / 2);
    }
    if (suffixMap.containsKey('square')) {
      out[suffixMap['square']!] = make(cxRight - gap - btn / 2, cy);
    }
    if (suffixMap.containsKey('circle')) {
      out[suffixMap['circle']!] = make(cxRight + gap + btn / 2, cy);
    }
  }
  return out;
}
