import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../core/ble/joystick_packet.dart';
import '../../core/ui/control_mode.dart';
import '../../core/ui/control_preset_store.dart';
import '../../core/ui/control_speed.dart';
import '../../core/ui/pad_button_face.dart';
import '../../core/ui/gamepad_edit_metrics.dart';
import '../../core/widgets/editable_pad_control.dart';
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

/// Smallest and largest size of a pad button, as a share of the pad.
const double kGamepadMinBtnSize = 0.18;
const double kGamepadMaxBtnSize = 0.8;

/// The two layouts of the Gamepad mode: "4 buttons" (arrows only) and
/// "8 buttons" (arrows plus △ ✕ □ ○). Each keeps its own saved layout and
/// Saved layouts; the robot gets the same packet format from both.
enum GamepadVariant { four, eight }

/// One pad button: its layout id, the name in the Buttons sheet, the
/// command letter it sends and the symbol drawn on it.
@immutable
class GamepadButtonSpec {
  const GamepadButtonSpec(this.id, this.label, this.sendValue, this.glyph);

  final String id;
  final String label;
  final String sendValue;
  final PadGlyph glyph;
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
  GamepadVariantSpec({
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
    this.presetSpeedLevel = false,
    this.sendAfterSpeedLoad = false,
    this.lightPressImpact = false,
    this.editToolbarBuzz = false,
    this.pinchResize = false,
    this.nearCollisionWarning = false,
    this.editorOpaqueHitTest = false,
    this.guidesUnderButtons = false,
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

  // Kept as the old 4 BTN / 8 BTN pages did them (Gamepad merge P1);
  // candidates to make the same later, with the owner's OK.

  /// Saved layouts also store the Lo / Med / Hi label as `speed`, read
  /// back when an old layout has no Drive / Turn (4 BTN).
  final bool presetSpeedLevel;

  /// Sends a packet once the saved speed has loaded (4 BTN).
  final bool sendAfterSpeedLoad;

  /// Pad buttons give a light tap before their buzz (8 BTN).
  final bool lightPressImpact;

  /// Edit toolbar buttons buzz when tapped (8 BTN).
  final bool editToolbarBuzz;

  /// Pinching a selected button in the editor resizes it (8 BTN).
  final bool pinchResize;

  /// The editor warns when a dragged button comes within 10 px of the
  /// minimum gap, not only when it touches it (4 BTN).
  final bool nearCollisionWarning;

  /// Editor buttons take taps over their whole square (4 BTN).
  final bool editorOpaqueHitTest;

  /// Centre snap guides are drawn under the buttons, not over them (4 BTN).
  final bool guidesUnderButtons;

  late final PadEditRules editRules = PadEditRules(
    edge: const EdgeInsets.fromLTRB(
      GamepadEditMetrics.safeEdgePad,
      GamepadEditMetrics.safeTopEdgePad,
      GamepadEditMetrics.safeEdgePad,
      GamepadEditMetrics.safeEdgePad,
    ),
    edgeWarnPx: GamepadEditMetrics.edgeWarnThresholdPx,
    diameter: (_, size, panel) => GamepadEditMetrics.sizePx(panel, size),
    minSize: (_, panel) => GamepadEditMetrics.minSizeFactor(
      kGamepadMinBtnSize,
      GamepadEditMetrics.panelUnit(panel),
    ),
    maxSize: (_) => kGamepadMaxBtnSize,
    pinchResize: pinchResize,
    nearCollisionWarning: nearCollisionWarning,
  );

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
    GamepadVariant.four => four,
    GamepadVariant.eight => eight,
  };

  static final four = GamepadVariantSpec(
    variant: GamepadVariant.four,
    controlMode: ControlMode.fourButton,
    ownerName: 'gamepad_4',
    groups: const [
      GamepadButtonGroup(
        title: 'Arrows',
        prefsKey: 'gp4_active_all',
        presetKey: 'active',
        buttons: [
          GamepadButtonSpec('F:forward', 'Forward', kCmdUp, PadGlyph.up),
          GamepadButtonSpec('F:backward', 'Backward', kCmdDown, PadGlyph.down),
          GamepadButtonSpec('F:left', 'Left', kCmdLeft, PadGlyph.left),
          GamepadButtonSpec('F:right', 'Right', kCmdRight, PadGlyph.right),
        ],
      ),
    ],
    layoutKey: 'gp4_layout_all',
    presets: const ControlPresetStore('gp4'),
    telemetrySample: 'CMD = 255 | Med = 2',
    // The level label and its PB_GetSpeedLevel() bit (Lo 1, Med 2, Hi 4).
    telemetry: (byte, speed) =>
        '= $byte | ${speed.level.label} = ${speed.level.levelBit}',
    defaultLayout: _fourDefaultLayout,
    presetSpeedLevel: true,
    sendAfterSpeedLoad: true,
    nearCollisionWarning: true,
    editorOpaqueHitTest: true,
    guidesUnderButtons: true,
  );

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
          GamepadButtonSpec('L:up', 'Up', kCmdUp, PadGlyph.up),
          GamepadButtonSpec('L:down', 'Down', kCmdDown, PadGlyph.down),
          GamepadButtonSpec('L:left', 'Left', kCmdLeft, PadGlyph.left),
          GamepadButtonSpec('L:right', 'Right', kCmdRight, PadGlyph.right),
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
            PadGlyph.triangle,
          ),
          GamepadButtonSpec('R:cross', 'Cross', kCmdCross, PadGlyph.cross),
          GamepadButtonSpec('R:square', 'Square', kCmdSquare, PadGlyph.square),
          GamepadButtonSpec('R:circle', 'Circle', kCmdCircle, PadGlyph.circle),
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
    lightPressImpact: true,
    editToolbarBuzz: true,
    pinchResize: true,
  );
}

/// [offset] as a fraction of a pad side [length]; the middle (0.5) when the
/// pad has no room, so a zero-size pad never gives NaN.
double _padFraction(double offset, double length) =>
    length > 0 ? offset / length : 0.5;

/// 4 buttons: ↑ ↓ in a column near the left edge and ← → in a row near the
/// right edge, spaced from the old 1280 x 720 design (each arrow's box
/// 210 x 280, 28 px from the edge, 32 px between ↑ and ↓, 28 between ← and
/// →), every arrow at the default size.
Map<String, GamepadButtonLayout> _fourDefaultLayout(
  Size size,
  List<String> ids,
) {
  const designW = 1280.0;
  const designH = 720.0;
  const edgeInset = 28.0;
  const rowGap = 28.0;
  const colGap = 32.0;
  const boxW = 210.0;
  const boxH = 280.0;
  const defaultSize = 0.30;
  final w = size.width;
  final h = size.height;
  final sx = w / designW;
  final sy = h / designH;
  // The design box scaled to the screen, then to the drawn arrow's size.
  final baseW = boxW * sx;
  final baseH = boxH * sy;
  final baseDiameter = math.min(baseW, baseH);
  final target = GamepadEditMetrics.sizePx(size, defaultSize);
  final scale = baseDiameter > 0 ? target / baseDiameter : 1.0;
  final cw = baseW * scale;
  final ch = baseH * scale;
  final frame = GamepadEditMetrics.defaultLayoutFrame(size);
  GamepadButtonLayout make(double x, double y) =>
      GamepadButtonLayout(_padFraction(x, w), _padFraction(y, h), defaultSize);

  final hasForward = ids.contains('F:forward');
  final hasBackward = ids.contains('F:backward');
  final hasLeft = ids.contains('F:left');
  final hasRight = ids.contains('F:right');
  final out = <String, GamepadButtonLayout>{};
  if (hasForward || hasBackward) {
    final count = (hasForward ? 1 : 0) + (hasBackward ? 1 : 0);
    final gapY = (hasForward && hasBackward) ? colGap * sy : 0.0;
    final colX = frame.left + edgeInset + cw / 2;
    var y = frame.top + (frame.height - (ch * count + gapY)) / 2.0;
    if (hasForward) {
      out['F:forward'] = make(colX, y + ch / 2);
      y += ch + gapY;
    }
    if (hasBackward) out['F:backward'] = make(colX, y + ch / 2);
  }
  if (hasLeft || hasRight) {
    final count = (hasLeft ? 1 : 0) + (hasRight ? 1 : 0);
    final gap = (hasLeft && hasRight) ? rowGap * sx : 0.0;
    var x = frame.right - (cw * count + gap) - edgeInset;
    final rowY = frame.top + (frame.height - ch) / 2.0 + ch / 2;
    if (hasLeft) {
      out['F:left'] = make(x + cw / 2, rowY);
      x += cw + gap;
    }
    if (hasRight) out['F:right'] = make(x + cw / 2, rowY);
  }
  return out;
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
    return GamepadButtonLayout(
      _padFraction(x, w),
      _padFraction(y, h),
      s > 0 ? btn / s : 0.30,
    );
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
