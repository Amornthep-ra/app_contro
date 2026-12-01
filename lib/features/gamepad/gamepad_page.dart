// lib/features/gamepad/gamepad_page.dart
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import '../../core/ui/clean_palette.dart';
import '../../core/widgets/control_speed_panel.dart';
import '../../core/ui/control_speed.dart';
import '../../core/widgets/control_input_gate.dart';
import '../../core/widgets/control_page_mixin.dart';
import '../../core/widgets/control_background.dart';
import '../../core/widgets/gamepad_edit_hint.dart';
import '../../core/widgets/gamepad_control_toolbar.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/ble/ble_manager.dart';
import '../../core/ble/joystick_packet.dart';
import '../../core/ble/control_timing.dart';
import '../../core/ui/control_mode.dart';
import '../../core/ui/control_mode_preference.dart';
import '../../core/ui/gamepad_components.dart';
import '../../core/ui/gamepad_edit_metrics.dart';
import '../../core/widgets/gamepad_edit_grid.dart';
import '../../core/ui/app_assets.dart';
import '../../core/widgets/gamepad_appbar_controls.dart';
import '../../core/widgets/control_preset_slots.dart';
import '../../core/widgets/connection_status_badge.dart';
import '../../core/widgets/gamepad_app_bar.dart';
import '../../core/utils/orientation_utils.dart';
import '../../core/widgets/gamepad_controls_sheet.dart';
import '../../core/widgets/gamepad_edit_notices.dart';
import '../../core/widgets/gamepad_edit_shared.dart';
import '../../core/widgets/gamepad_edit_toolbar.dart';
import '../../core/widgets/gamepad_telemetry_chip.dart';
import 'control_mode_settings_page.dart';
import 'gamepad_variant.dart';

export 'gamepad_variant.dart' show GamepadVariant;

const double _minBtnSize = 0.18;
const double _maxBtnSize = 0.8;
const double _defaultBtnSize = 0.30;
Color _opacity(Color color, double opacity) =>
    color.withAlpha((opacity * 255).round());

/// The Gamepad control mode: a pad of hold buttons in one of the
/// [GamepadVariant] layouts ("4 buttons" / "8 buttons"), the Speed panel,
/// Start / Stop and the layout editor.
class GamepadPage extends StatefulWidget {
  const GamepadPage({
    super.key,
    required this.variant,
    this.acquireControl,
    this.openOnArrival,
    this.sendControlPacket,
  });

  final GamepadVariant variant;

  // Optional transport seam for exercising Start without a robot in tests.
  final Future<int?> Function()? acquireControl;

  /// Called with every control packet instead of BleManager (tests).
  @visibleForTesting
  final void Function(JoystickPacket packet, Set<int> buttons, bool force)?
  sendControlPacket;

  /// Set when Settings switched to this mode to edit it or open its saved
  /// layouts (see [ControlPageArguments]).
  final ControlModeOpen? openOnArrival;
  @override
  State<GamepadPage> createState() => _GamepadPageState();
}

class _GamepadPageState extends State<GamepadPage>
    with ControlPageMixin<GamepadPage> {
  late final GamepadVariantSpec _spec = GamepadVariantSpec.of(widget.variant);
  late final Map<String, GamepadButtonSpec> _buttonSpecs = {
    for (final b in _spec.buttons) b.id: b,
  };

  /// Command letters of the pad buttons held now (those the press limit
  /// let through).
  final Set<String> _held = {};
  String _command = kIdle;
  ControlSpeed _speed = ControlSpeed.initial;
  bool _speedPanelOpen = false;

  /// Position of the Speed button in the control toolbar items.
  static const int _speedSlotIndex = 2;
  @override
  bool editMode = false;
  bool _showGrid = false;
  final Set<String> _lockedIds = {};
  bool _menuOpen = false;
  Map<String, GamepadButtonLayout> _layoutAll = {};

  /// Active ids of each of [GamepadVariantSpec.groups], in order.
  late List<Set<String>> _active = _defaultActive();
  DateTime _lastRejectHapticAt = DateTime.fromMillisecondsSinceEpoch(0);
  String? _selectedId;

  /// A button is being moved or sized by touch (the editor tip hides).
  bool _editDragging = false;
  String? _editWarningId;
  final _editNotices = GamepadEditNotices();
  Size? _panelSize;
  Timer? _editWarningTimer;
  final _history = GamepadEditHistory<_EditSnapshot>();
  Timer? _tick;
  String _lastPacketKey = '';
  int _lastSendMs = 0;

  /// Tells the hold buttons that input was cleared, so they stop showing
  /// a press and ignore fingers still down (as on the Joystick page).
  final _inputResetSignal = ValueNotifier<int>(0);

  List<Set<String>> _defaultActive() => [
    for (final group in _spec.groups) group.ids,
  ];

  @override
  void resetInputState() {
    if (mounted) _inputResetSignal.value++;
    void apply() {
      _held.clear();
      _command = kIdle;
      _lastPacketKey = '';
      _lastSendMs = 0;
    }

    if (mounted) {
      setState(apply);
    } else {
      apply();
    }
  }

  bool _isHeld(String letter) => _held.contains(letter);

  Set<int> _buildPressedButtons() {
    final btns = <int>{};
    // Opposite arrows cancel each other.
    if (_isHeld(kCmdUp) && !_isHeld(kCmdDown)) btns.add(kBleBtnUp);
    if (_isHeld(kCmdDown) && !_isHeld(kCmdUp)) btns.add(kBleBtnDown);
    if (_isHeld(kCmdLeft) && !_isHeld(kCmdRight)) btns.add(kBleBtnLeft);
    if (_isHeld(kCmdRight) && !_isHeld(kCmdLeft)) btns.add(kBleBtnRight);
    for (final letter in const [
      kCmdTriangle,
      kCmdCross,
      kCmdSquare,
      kCmdCircle,
    ]) {
      if (_isHeld(letter)) btns.add(kGamepadBleButtons[letter]!);
    }
    // The level nearest Drive, for sketches that read PB_GetSpeedLevel().
    btns.add(_speed.level.bleButton);
    return btns;
  }

  String _packetKey() => '$_command|${_speed.drive}|${_speed.turn}';
  int _buttonsByte() {
    final btns = _buildPressedButtons();
    int v = 0;
    for (final b in btns) {
      if (b < 1 || b > 8) continue;
      v |= (1 << (b - 1));
    }
    return v & 0xFF;
  }

  void _sendBinary({bool force = false}) {
    final testSink = widget.sendControlPacket;
    if (!canSendControl ||
        (testSink == null && !BleManager.instance.isConnected)) {
      return;
    }
    final owner = controlOwner!;
    final now = ControlClock.nowMs();
    final key = _packetKey();
    if (!force) {
      if ((now - _lastSendMs) < kMaxSendMs) return;
      final changed = key != _lastPacketKey;
      final active = _command != kIdle;
      final minInterval = active ? kMinActiveMs : kMinIdleMs;
      if (!changed && (now - _lastSendMs) < minInterval) {
        return;
      }
    }
    _lastPacketKey = key;
    _lastSendMs = now;
    // Drive in LX and Turn in RX: the library reads them with
    // PB_GetDriveSpeed() / PB_GetTurnSpeed().
    final packet = JoystickPacket(
      lx: _speed.drive / 100.0,
      ly: 0,
      rx: _speed.turn / 100.0,
      ry: 0,
    );
    final buttons = _buildPressedButtons();
    if (testSink != null) {
      testSink(packet, buttons, force);
      return;
    }
    unawaited(
      BleManager.instance.sendJoystickBinary(
        packet: packet,
        pressedButtons: buttons,
        owner: owner,
        force: force,
      ),
    );
  }

  @override
  void startControlLoop() {
    if (_tick != null) return;
    _tick = Timer.periodic(
      const Duration(milliseconds: kLoopMs),
      (_) => _sendLoop(),
    );
  }

  @override
  void stopControlLoop() {
    _tick?.cancel();
    _tick = null;
  }

  @override
  String get controlOwnerName => _spec.ownerName;

  @override
  Future<int?> Function()? get acquireControlOverride => widget.acquireControl;

  @override
  void sendStartPacket() => _sendBinary(force: true);

  @override
  void initState() {
    super.initState();
    unawaited(ControlModePreference.save(controlMode));
    initControlSession();
    unawaited(OrientationUtils.request(AppOrientation.landscape));
    unawaited(_loadSpeed());
    final layoutsLoaded = trackLayoutLoad(_loadLayouts());
    final open = widget.openOnArrival;
    if (open != null) unawaited(openAfterLoad(layoutsLoaded, open));
  }

  @override
  ControlMode get controlMode => _spec.controlMode;

  @override
  void onModeSwitchStarted() => _speedPanelOpen = false;

  Future<void> _openSettings() => openControlSettings(
    () => controlModeSettingsRoute(
      mode: controlMode,
      onManageLayouts: showPresetSheet,
    ),
  );

  @override
  void dispose() {
    _editWarningTimer?.cancel();
    disposeControlSession();
    _inputResetSignal.dispose();
    super.dispose();
  }

  /// The speed shared by both variants (ControlSpeedStore).
  Future<void> _loadSpeed() async {
    final speed = await ControlSpeedStore.load();
    if (!mounted) return;
    setState(() => _speed = speed);
    if (_spec.sendAfterSpeedLoad) _sendBinary(force: true);
  }

  void _setSpeed(ControlSpeed speed) {
    if (_speed == speed) return;
    setState(() => _speed = speed);
    unawaited(ControlSpeedStore.save(speed));
    _sendBinary(force: true);
  }

  Future<void> _savePreset(int slot, {String? name}) async {
    final data = <String, Object>{
      'layout': encodeGamepadLayout(_layoutAll),
      for (var i = 0; i < _spec.groups.length; i++)
        _spec.groups[i].presetKey: _active[i].toList(),
      if (_spec.presetSpeedLevel) 'speed': _speed.level.label,
      'drive': _speed.drive,
      'turn': _speed.turn,
    };
    await _spec.presets.save(slot, data, name: name);
  }

  Future<void> _loadPreset(int slot) async {
    final obj = await _spec.presets.load(slot);
    if (obj == null || !mounted) return;
    try {
      final layoutRaw = obj['layout'];
      final drive = obj['drive'];
      final turn = obj['turn'];
      // Undo in the editor brings back what was on the pad before.
      _pushHistory();
      resetInputState();
      if (layoutRaw is Map) {
        _layoutAll = _decodeLayout(jsonEncode(layoutRaw));
      }
      for (var i = 0; i < _spec.groups.length; i++) {
        final raw = obj[_spec.groups[i].presetKey];
        if (raw is List) _active[i] = raw.map((e) => e.toString()).toSet();
      }
      _sanitizeActive();
      _lockedIds.clear();
      _selectedId = null;
      _editWarningId = null;
      _speed = _presetSpeed(drive, turn, obj['speed']);
      setState(() {});
      _persistEditState();
      unawaited(ControlSpeedStore.save(_speed));
      _sendBinary(force: true);
    } catch (_) {}
  }

  /// The speed a Saved layout asks for: its Drive / Turn, or (4 buttons,
  /// layouts saved before the Speed panel) its Lo / Med / Hi.
  ControlSpeed _presetSpeed(Object? drive, Object? turn, Object? level) {
    if (!_spec.presetSpeedLevel) {
      return ControlSpeed(
        drive is num ? drive.round() : _speed.drive,
        turn is num ? turn.round() : _speed.turn,
      );
    }
    if (drive is num && turn is num) {
      return ControlSpeed(drive.round(), turn.round());
    }
    final quick = ControlSpeedLevel.fromLabel(level);
    return quick != null ? ControlSpeed.forLevel(quick) : _speed;
  }

  @override
  Future<void> showPresetSheet() => showControlPresetSheet(
    context: context,
    presetKey: _spec.presets.keyFor,
    onSave: (slot, name) => _savePreset(slot, name: name),
    onLoad: _loadPreset,
  );

  /// CMD letters: arrows first (F / B, then L / R; opposites cancel), then
  /// the held face buttons, or [kIdle].
  String _computeCommand() {
    final up = _isHeld(kCmdUp) && !_isHeld(kCmdDown);
    final down = _isHeld(kCmdDown) && !_isHeld(kCmdUp);
    final left = _isHeld(kCmdLeft) && !_isHeld(kCmdRight);
    final right = _isHeld(kCmdRight) && !_isHeld(kCmdLeft);
    final buf = StringBuffer()
      ..write(up ? kCmdUp : (down ? kCmdDown : ''))
      ..write(left ? kCmdLeft : (right ? kCmdRight : ''));
    for (final letter in const [
      kCmdTriangle,
      kCmdCross,
      kCmdSquare,
      kCmdCircle,
    ]) {
      if (_isHeld(letter)) buf.write(letter);
    }
    return buf.isEmpty ? kIdle : buf.toString();
  }

  void _updateCommand() {
    final combined = _computeCommand();
    setState(() {
      _command = combined;
    });
    if (combined == kIdle && BleManager.instance.isConnected) {
      _sendBinary(force: true);
    }
  }

  Future<void> _loadLayouts() async {
    final prefs = await SharedPreferences.getInstance();
    final allRaw = prefs.getString(_spec.layoutKey);
    if (allRaw != null && allRaw.isNotEmpty) {
      _layoutAll = _decodeLayout(allRaw);
    } else if (_spec.legacyHalfLayoutKeys case (final left, final right)) {
      final leftRaw = prefs.getString(left);
      final rightRaw = prefs.getString(right);
      if (leftRaw != null && leftRaw.isNotEmpty) {
        final leftLayout = _decodeLayout(leftRaw);
        _layoutAll.addAll(_remapLayout(leftLayout, 0.0, 0.5));
      }
      if (rightRaw != null && rightRaw.isNotEmpty) {
        final rightLayout = _decodeLayout(rightRaw);
        _layoutAll.addAll(_remapLayout(rightLayout, 0.5, 0.5));
      }
    }
    for (var i = 0; i < _spec.groups.length; i++) {
      final raw = prefs.getString(_spec.groups[i].prefsKey);
      _active[i] = raw != null && raw.isNotEmpty
          ? decodeGamepadIdList(raw)
          : _spec.groups[i].ids;
    }
    _sanitizeActive();
    _lockedIds.removeWhere((id) => !_layoutAll.containsKey(id));
    for (var i = 0; i < _spec.groups.length; i++) {
      await _saveActive(_spec.groups[i].prefsKey, _active[i]);
    }
    await _saveLayout(_spec.layoutKey, _layoutAll);
    if (mounted) {
      setState(() {});
    }
  }

  /// Keeps each group to its own buttons, falls back to the default pad
  /// when nothing is left, and drops layouts of buttons that are not on the
  /// pad.
  void _sanitizeActive() {
    _active = [
      for (var i = 0; i < _spec.groups.length; i++)
        _active[i].intersection(_spec.groups[i].ids),
    ];
    if (_active.every((ids) => ids.isEmpty)) {
      _active = _defaultActive();
    }
    _layoutAll.removeWhere((k, _) => !_isActive(k));
  }

  bool _isActive(String id) => _active.any((ids) => ids.contains(id));

  Future<void> _saveLayout(
    String key,
    Map<String, GamepadButtonLayout> layout,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, jsonEncode(encodeGamepadLayout(layout)));
  }

  Future<void> _saveActive(String key, Set<String> ids) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, jsonEncode(ids.toList()));
  }

  Map<String, GamepadButtonLayout> _remapLayout(
    Map<String, GamepadButtonLayout> layout,
    double offsetX,
    double scaleX,
  ) {
    final out = <String, GamepadButtonLayout>{};
    layout.forEach((k, v) {
      out[k] = GamepadButtonLayout(offsetX + v.cx * scaleX, v.cy, v.size);
    });
    return out;
  }

  Map<String, GamepadButtonLayout> _decodeLayout(String raw) =>
      decodeGamepadLayout(
        raw,
        minSize: (_) => _minBtnSize,
        maxSize: (_) => _maxBtnSize,
        defaultSize: _defaultBtnSize,
      );

  @override
  void toggleEdit() {
    if (!editMode && !layoutLoaded) return;
    stopControlForEditor();
    setState(() {
      editMode = !editMode;
      _editWarningId = null;
      // A drag cut off by Done never ends; the tip must show next time.
      _editDragging = false;
    });
  }

  void _selectButton(String id) {
    setState(() {
      _selectedId = id;
      _editWarningId = null;
      _editDragging = false;
    });
  }

  _EditSnapshot _captureSnapshot() {
    return _EditSnapshot(
      layoutAll: cloneGamepadLayout(_layoutAll),
      active: [for (final ids in _active) Set<String>.from(ids)],
      lockedIds: Set<String>.from(_lockedIds),
      selectedId: _selectedId,
    );
  }

  void _applySnapshot(_EditSnapshot snap) {
    _layoutAll = cloneGamepadLayout(snap.layoutAll);
    _active = [for (final ids in snap.active) Set<String>.from(ids)];
    _lockedIds
      ..clear()
      ..addAll(snap.lockedIds);
    _selectedId = snap.selectedId;
    _layoutAll.removeWhere((k, _) => !_isActive(k));
    _lockedIds.removeWhere((id) => !_layoutAll.containsKey(id));
    // Nothing is held in the editor.
    _held.clear();
    _command = kIdle;
  }

  void _persistEditState() {
    _saveLayout(_spec.layoutKey, _layoutAll);
    for (var i = 0; i < _spec.groups.length; i++) {
      _saveActive(_spec.groups[i].prefsKey, _active[i]);
    }
  }

  void _pushHistory() => _history.push(_captureSnapshot());

  void _startEditTransform() {
    _pushHistory();
    setState(() {
      _editWarningId = null;
      // The tip at the top fades out while a button is moved.
      _editDragging = true;
    });
  }

  void _undo() {
    if (!_history.canUndo) return;
    setState(() {
      _applySnapshot(_history.undo(_captureSnapshot()));
      _editWarningId = null;
    });
    _persistEditState();
  }

  void _redo() {
    if (!_history.canRedo) return;
    setState(() {
      _applySnapshot(_history.redo(_captureSnapshot()));
      _editWarningId = null;
    });
    _persistEditState();
  }

  void _adjustSelectedSize(double delta) {
    final id = _selectedId;
    if (id == null) return;
    if (_lockedIds.contains(id)) return;
    final panelSize = _panelSize;
    final current = _layoutAll[id];
    if (panelSize == null || current == null) return;
    final w = panelSize.width;
    final h = panelSize.height;
    final s = GamepadEditMetrics.panelUnit(panelSize);
    final minSize = GamepadEditMetrics.minSizeFactor(_minBtnSize, s);
    final nextSize = (current.size + delta).clamp(minSize, _maxBtnSize);
    if (delta < 0 ? nextSize >= current.size : nextSize <= current.size) {
      _showSizeLimit(delta > 0);
      _flashEditWarning(id);
      return;
    }
    double px(double size) => GamepadEditMetrics.sizePx(panelSize, size);
    final sizePx = px(nextSize);
    final half = sizePx / 2;
    const safeEdgePad = GamepadEditMetrics.safeEdgePad;
    const safeTopPad = GamepadEditMetrics.safeTopEdgePad;
    final minX = safeEdgePad + half;
    final maxX = w - safeEdgePad - half;
    final minY = safeTopPad + half;
    final maxY = h - safeEdgePad - half;
    final cx = current.cx * w;
    final cy = current.cy * h;
    // Shrinking is always allowed: it is how a control that an older layout
    // or another screen size left past the edge gets fixed.
    final growing = nextSize > current.size;
    if (growing && (cx < minX || cx > maxX || cy < minY || cy > maxY)) {
      HapticFeedback.vibrate();
      setState(() => _editWarningId = id);
      _showBoundaryWarning();
      return;
    }
    var collides = false;
    for (final entry in _layoutAll.entries) {
      if (entry.key == id) continue;
      if (_spec.buttonFor(entry.key) == null) continue;
      final other = entry.value;
      final ox = other.cx * w;
      final oy = other.cy * h;
      final otherSizePx = px(other.size);
      if (GamepadEditMetrics.crowdsNeighbour(
        fromCentre: Offset(cx, cy),
        fromRadius: px(current.size) / 2,
        toCentre: Offset(cx, cy),
        toRadius: sizePx / 2,
        otherCentre: Offset(ox, oy),
        otherRadius: otherSizePx / 2,
      )) {
        collides = true;
        break;
      }
    }
    if (collides) {
      HapticFeedback.vibrate();
      setState(() => _editWarningId = id);
      _showOverlapWarning();
      return;
    }
    _pushHistory();
    setState(() {
      final nextLayout = Map<String, GamepadButtonLayout>.from(_layoutAll);
      nextLayout[id] = GamepadButtonLayout(cx / w, cy / h, nextSize);
      _layoutAll = nextLayout;
      _editWarningId = null;
    });
    _saveLayout(_spec.layoutKey, _layoutAll);
  }

  void _toggleSelectedLock() {
    final id = _selectedId;
    if (id == null) return;
    setState(() {
      // Locking stops a drag of this button without an end event.
      _editDragging = false;
      if (_lockedIds.contains(id)) {
        _lockedIds.remove(id);
      } else {
        _lockedIds.add(id);
      }
    });
  }

  void _showSizeLimit(bool atMax) =>
      _editNotices.showSizeLimit(context, atMax: atMax);

  void _flashEditWarning(String id) {
    _editWarningTimer?.cancel();
    setState(() => _editWarningId = id);
    _editWarningTimer = Timer(const Duration(milliseconds: 1200), () {
      if (!mounted) return;
      setState(() {
        if (_editWarningId == id) _editWarningId = null;
      });
    });
  }

  Future<void> _resetLayouts() async {
    _pushHistory();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_spec.layoutKey);
    await prefs.remove('${_spec.layoutKey}_start_stop');
    if (_spec.legacyHalfLayoutKeys case (final left, final right)) {
      await prefs.remove(left);
      await prefs.remove(right);
    }
    for (final group in _spec.groups) {
      await prefs.remove(group.prefsKey);
    }
    if (!mounted) return;
    setState(() {
      _layoutAll = {};
      _active = _defaultActive();
      _lockedIds.clear();
      _held.clear();
      _selectedId = null;
      _editWarningId = null;
    });
    _updateCommand();
  }

  void _toggleActive(String id) {
    final group = _spec.groupOf(id);
    if (group == null) return;
    final index = _spec.groups.indexOf(group);
    _pushHistory();
    setState(() {
      final ids = _active[index];
      if (ids.contains(id)) {
        ids.remove(id);
        _layoutAll.remove(id);
        // Its drag (if any) ends with it, without an end event.
        _editDragging = false;
        // Nothing is held in the editor.
        _held.clear();
        _lockedIds.remove(id);
        if (_selectedId == id) _selectedId = null;
      } else {
        _pinActiveLayouts();
        ids.add(id);
        _placeOnFreeSpot(id);
      }
      _saveActive(group.prefsKey, ids);
    });
  }

  void _removeSelected() {
    final id = _selectedId;
    if (id == null) return;
    _toggleActive(id);
  }

  /// Saves where the buttons already on the pad are: their default spots
  /// depend on which buttons are active, and adding one must not move them.
  void _pinActiveLayouts() {
    final panel = _panelSize;
    if (panel == null) return;
    final ids = _allActiveIds();
    final defaults = _spec.defaultLayout(panel, ids);
    final next = Map<String, GamepadButtonLayout>.from(_layoutAll);
    for (final id in ids) {
      final def = defaults[id];
      if (def != null) next.putIfAbsent(id, () => def);
    }
    _layoutAll = next;
  }

  /// Gives a button that was just added the free spot nearest to its
  /// default one, so it never lands on a button that was moved there.
  void _placeOnFreeSpot(String id) {
    final panel = _panelSize;
    if (panel == null) return;
    final ids = _allActiveIds();
    final def = _spec.defaultLayout(panel, ids)[id];
    if (def == null) return;
    final w = panel.width;
    final h = panel.height;
    double radius(double size) => GamepadEditMetrics.sizePx(panel, size) / 2;
    final r = radius(def.size);
    final spot = GamepadEditMetrics.freeSpotFor(
      preferred: Offset(def.cx * w, def.cy * h),
      radius: r,
      centreArea: Rect.fromLTRB(
        GamepadEditMetrics.safeEdgePad + r,
        GamepadEditMetrics.safeTopEdgePad + r,
        w - GamepadEditMetrics.safeEdgePad - r,
        h - GamepadEditMetrics.safeEdgePad - r,
      ),
      others: [
        for (final other in ids)
          if (other != id && _layoutAll[other] != null)
            (
              Offset(_layoutAll[other]!.cx * w, _layoutAll[other]!.cy * h),
              radius(_layoutAll[other]!.size),
            ),
      ],
    );
    _layoutAll = {
      ..._layoutAll,
      id: GamepadButtonLayout(spot.dx / w, spot.dy / h, def.size),
    };
    _saveLayout(_spec.layoutKey, _layoutAll);
  }

  Future<void> _showButtonsSheet() async {
    if (_menuOpen || !mounted) return;
    _menuOpen = true;
    try {
      await showGamepadControlsSheet(
        context: context,
        groups: [
          for (final group in _spec.groups)
            GamepadControlGroup(
              title: group.title,
              choices: [
                for (final b in group.buttons)
                  GamepadControlChoice(
                    id: b.id,
                    label: b.label,
                    asset: b.asset,
                  ),
              ],
            ),
        ],
        isActive: _isActive,
        onToggle: (id) {
          gamepadBuzz();
          _toggleActive(id);
        },
      );
    } finally {
      _menuOpen = false;
    }
  }

  Color _barAccent(String label) {
    switch (label) {
      case 'SPD':
        return const Color(0xFF38BDF8);
      case 'CMD':
        return const Color(0xFFF59E0B);
      case 'DRV':
        return const Color(0xFF22C55E);
      case 'TRN':
        return const Color(0xFFA855F7);
      case 'BLE':
        return const Color(0xFF3B82F6);
      case 'PRESET':
        return const Color(0xFFF59E0B);
      case 'EDIT':
        return const Color(0xFF60A5FA);
      case 'SETTINGS':
        return const Color(0xFF94A3B8);
      default:
        return Colors.white;
    }
  }

  Widget _buildAppBarBackButton() {
    return GamepadAppBarBackButton(
      onPressed: () async {
        gamepadBuzz();
        await exitControlPage();
      },
    );
  }

  void _showBoundaryWarning() => _editNotices.showBoundaryWarning(context);

  void _showOverlapWarning() => _editNotices.showOverlapWarning(context);

  Widget _appBarBadge(String label, String value) {
    IconData icon;
    Color accent;
    switch (label) {
      case 'SPD':
        icon = Icons.speed_rounded;
        accent = const Color(0xFF38BDF8);
        break;
      case 'CMD':
        icon = Icons.tune_rounded;
        accent = const Color(0xFFF59E0B);
        break;
      case 'DRV':
        icon = Icons.sports_motorsports_rounded;
        accent = const Color(0xFF22C55E);
        break;
      case 'TRN':
        icon = Icons.rotate_right_rounded;
        accent = const Color(0xFF38BDF8);
        break;
      default:
        icon = Icons.circle;
        accent = _barAccent(label);
    }
    return GamepadTelemetryChip(
      icon: icon,
      label: label,
      value: value,
      accentColor: accent,
      iconAsset: label == 'CMD' ? AppAssets.controlCommand : null,
      subdued: label == 'CMD',
    );
  }

  Widget _speedToggle() {
    return GamepadSpeedTogglePill(
      expanded: _speedPanelOpen,
      accent: CleanPalette.ink,
      // The speed on the button itself: "Speed · Med", or "Speed · 60".
      label: 'Speed · ${_speed.shortLabel}',
      onTap: () {
        setState(() => _speedPanelOpen = !_speedPanelOpen);
      },
    );
  }

  Widget _buildCenteredEditAppBar() {
    final selectedId = _selectedId;
    return GamepadEditToolbar(
      buttonsKey: const ValueKey('gamepad-edit-controls'),
      hasSelection: selectedId != null,
      selectedLocked: selectedId != null && _lockedIds.contains(selectedId),
      showGrid: _showGrid,
      canUndo: _history.canUndo,
      canRedo: _history.canRedo,
      buzzOnTap: _spec.editToolbarBuzz,
      onDone: toggleEdit,
      onButtons: _showButtonsSheet,
      onToggleLock: _toggleSelectedLock,
      onChangeSize: _adjustSelectedSize,
      onToggleGrid: () => setState(() => _showGrid = !_showGrid),
      onUndo: _undo,
      onRedo: _redo,
      onReset: _resetLayouts,
      onDelete: _removeSelected,
    );
  }

  /// The shared Speed panel. It floats under the Speed button over the pad,
  /// so opening it never moves or resizes the drive buttons; picking Lo /
  /// Med / Hi closes it.
  Widget _buildSpeedPanelOverlay(GamepadControlLayout layout) {
    final media = MediaQuery.of(context);
    final size = ControlSpeedPanel.sizeFor(
      media.size.width - media.padding.horizontal - 24,
    );
    return GamepadToolbarDropdown(
      layout: layout,
      slotIndex: _speedSlotIndex,
      panelWidth: size.width,
      child: !_speedPanelOpen || editMode
          ? const SizedBox.shrink()
          : ControlSpeedPanel(
              speed: _speed,
              width: size.width,
              showSteppers: size.steppers,
              onChanged: _setSpeed,
              onLevelPicked: (_) => setState(() => _speedPanelOpen = false),
            ),
    );
  }

  Widget _buildDimOverlay() {
    return const SizedBox.shrink();
  }

  void _sendLoop() {
    _sendBinary();
  }

  /// Lets a press through unless [GamepadVariantSpec.maxPresses] buttons
  /// are already held (a short click says no).
  bool _applyPressLimit(String id, bool isDown) {
    if (!isDown) return true;
    final max = _spec.maxPresses;
    if (max != null && _held.length >= max && !_held.contains(id)) {
      final now = DateTime.now();
      if (now.difference(_lastRejectHapticAt) >
          const Duration(milliseconds: 200)) {
        HapticFeedback.selectionClick();
        _lastRejectHapticAt = now;
      }
      return false;
    }
    return true;
  }

  void _onPressChanged(String id, bool isDown) {
    if (!_applyPressLimit(id, isDown)) return;
    if (isDown) {
      _held.add(id);
    } else {
      _held.remove(id);
    }
    _updateCommand();
  }

  List<String> _allActiveIds() {
    return [for (final ids in _active) ...ids];
  }

  @override
  Widget build(BuildContext context) {
    final playLayout = GamepadControlLayout.measure(context, [
      '',
      '@start',
      // Measured with the widest label, so the slot never changes size.
      '@speed:Speed · Med',
      _spec.telemetrySample,
      '@ble',
      '',
    ], leadingCount: 2);
    final controlLayout = editMode ? null : playLayout;
    final media = MediaQuery.of(context);
    final appBarMetrics = GamepadAppBarMetrics.forWidth(media.size.width);
    final textScaleFactor = media.textScaler.scale(1);
    // The editor's pad matches the driving pad's size exactly.
    final editorTopInset = editMode
        ? gamepadEditorTopInset(
            playLayout: playLayout,
            viewportWidth: media.size.width - media.padding.horizontal,
            textScaleFactor: textScaleFactor,
          )
        : 0.0;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) unawaited(exitControlPage());
      },
      child: Stack(
        children: [
          Scaffold(
            // The page has no text field of its own: a dialog's keyboard
            // covers the pad instead of squeezing it.
            resizeToAvoidBottomInset: false,
            extendBodyBehindAppBar: true,
            appBar: GamepadUnifiedAppBar(
              controlLayout: controlLayout,
              textScaleFactor: textScaleFactor,
              viewportWidth: media.size.width - media.padding.horizontal,
              toolbarItemCount: editMode ? 10 : null,
              singleRowToolbar: editMode,
              useGlassBackground: false,
              glassOpacity: 0.18,
              toolbarContent: editMode ? _buildCenteredEditAppBar() : null,
              leading: editMode ? null : _buildAppBarBackButton(),
              startStop: editMode ? null : buildToolbarStartStop(),
              speedToggle: editMode ? null : _speedToggle(),
              cmdChip: editMode
                  ? null
                  : SizedBox(
                      child: _appBarBadge(
                        'CMD',
                        _spec.telemetry(_buttonsByte(), _speed),
                      ),
                    ),
              bleBadge: editMode
                  ? null
                  : ConnectionStatusBadge(
                      autoPromptPairing: true,
                      appBarMetrics: appBarMetrics,
                      iconAsset: AppAssets.controlBle,
                      subdued: true,
                      onManagementBlocked: () => showGamepadTopNotice(
                        context,
                        message: 'Tap Stop first, then open Bluetooth.',
                        style: GamepadNoticeStyle.ble,
                      ),
                    ),
              actionsBuilder: editMode
                  ? null
                  : (gap) {
                      return GamepadAppBarActionGroup(
                        gap: gap,
                        items: [
                          GamepadAppBarActionItem(
                            label: 'Settings',
                            icon: Icons.settings_outlined,
                            iconAsset: AppAssets.controlSettings,
                            accent: _barAccent('SETTINGS'),
                            iconOnly: true,
                            compact: true,
                            onTap: _openSettings,
                          ),
                        ],
                      );
                    },
            ),
            body: Stack(
              children: [
                Positioned.fill(child: const ControlBackground()),
                SafeArea(
                  child: Stack(
                    children: [
                      if (editMode)
                        GamepadEditHint(
                          hasSelection: _selectedId != null,
                          dragging: _editDragging,
                        ),
                      LayoutBuilder(
                        builder: (context, cons) {
                          return Padding(
                            padding: EdgeInsets.fromLTRB(
                              8,
                              4 + editorTopInset,
                              8,
                              8,
                            ),
                            child: Column(
                              children: [
                                Expanded(
                                  child: ControlInputGate(
                                    started: controlStarted,
                                    editing: editMode,
                                    suspended: BleManager
                                        .instance
                                        .controlSuspendedListenable,
                                    onLockedTap: showStartFirstNotice,
                                    child: editMode
                                        ? _EditablePadPanel(
                                            variant: _spec,
                                            ids: _allActiveIds(),
                                            specs: _buttonSpecs,
                                            defaultLayout: _spec.defaultLayout,
                                            layout: _layoutAll,
                                            onLayoutChanged: (next) {
                                              setState(() {
                                                _editDragging = false;
                                                _layoutAll = next;
                                                _editWarningId = null;
                                              });
                                              _saveLayout(
                                                _spec.layoutKey,
                                                _layoutAll,
                                              );
                                            },
                                            onLayoutFitted: (next) => setState(
                                              () => _layoutAll = next,
                                            ),
                                            selectedId: _selectedId,
                                            lockedIds: _lockedIds,
                                            snapToGrid: _showGrid,
                                            onSelect: _selectButton,
                                            onPanelSize: (size) {
                                              _panelSize = size;
                                            },
                                            onStart: _startEditTransform,
                                            onCollision: _showOverlapWarning,
                                            onBoundaryWarning:
                                                _showBoundaryWarning,
                                            warningId: _editWarningId,
                                          )
                                        : _LayoutPadPanel(
                                            lightPressImpact:
                                                _spec.lightPressImpact,
                                            ids: _allActiveIds(),
                                            specs: _buttonSpecs,
                                            defaultLayout: _spec.defaultLayout,
                                            layout: _layoutAll,
                                            onPressChanged: _onPressChanged,
                                            resetSignal: _inputResetSignal,
                                          ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
                _buildDimOverlay(),
              ],
            ),
          ),
          if (controlLayout != null) _buildSpeedPanelOverlay(controlLayout),
        ],
      ),
    );
  }
}

typedef _DefaultLayout =
    Map<String, GamepadButtonLayout> Function(Size panel, List<String> ids);

/// [layout] with the buttons in [ids] moved, where needed, to fit inside
/// the pad's safe margins without overlapping (see
/// [GamepadEditMetrics.fitLayout]). Returns [layout] itself when nothing
/// had to move.
Map<String, GamepadButtonLayout> _fitLayoutToPanel(
  Size panel,
  List<String> ids,
  Map<String, GamepadButtonLayout> layout,
) {
  if (panel.isEmpty) return layout;
  final w = panel.width;
  final h = panel.height;
  final placed = [
    for (final id in ids)
      if (layout[id] != null) (id, layout[id]!),
  ];
  final fitted = GamepadEditMetrics.fitLayout(
    panel: panel,
    pad: const EdgeInsets.fromLTRB(
      GamepadEditMetrics.safeEdgePad,
      GamepadEditMetrics.safeTopEdgePad,
      GamepadEditMetrics.safeEdgePad,
      GamepadEditMetrics.safeEdgePad,
    ),
    controls: [
      for (final (_, l) in placed)
        (
          Offset(l.cx * w, l.cy * h),
          GamepadEditMetrics.sizePx(panel, l.size) / 2,
        ),
    ],
  );
  Map<String, GamepadButtonLayout>? out;
  for (var i = 0; i < placed.length; i++) {
    final (id, l) = placed[i];
    final spot = fitted[i];
    if ((spot - Offset(l.cx * w, l.cy * h)).distance <= 0.5) continue;
    out ??= Map<String, GamepadButtonLayout>.from(layout);
    out[id] = l.copyWith(cx: spot.dx / w, cy: spot.dy / h);
  }
  return out ?? layout;
}

class _EditSnapshot {
  final Map<String, GamepadButtonLayout> layoutAll;

  /// Active ids of each button group.
  final List<Set<String>> active;
  final Set<String> lockedIds;
  final String? selectedId;
  const _EditSnapshot({
    required this.layoutAll,
    required this.active,
    required this.lockedIds,
    required this.selectedId,
  });
}

class _EditablePadPanel extends StatefulWidget {
  final GamepadVariantSpec variant;
  final List<String> ids;
  final Map<String, GamepadButtonSpec> specs;
  final _DefaultLayout defaultLayout;
  final Map<String, GamepadButtonLayout> layout;
  final ValueChanged<Map<String, GamepadButtonLayout>> onLayoutChanged;

  /// The layout moved into place for this screen (missing buttons added,
  /// ones past the edge or overlapping moved). Shown, not saved: only a
  /// real edit is saved, so opening the editor on a smaller screen does not
  /// overwrite a layout made on a bigger one.
  final ValueChanged<Map<String, GamepadButtonLayout>> onLayoutFitted;
  final String? selectedId;
  final String? warningId;
  final Set<String> lockedIds;
  final bool snapToGrid;
  final ValueChanged<String> onSelect;
  final ValueChanged<Size> onPanelSize;
  final VoidCallback? onStart;
  final VoidCallback? onCollision;
  final VoidCallback? onBoundaryWarning;
  const _EditablePadPanel({
    required this.variant,
    required this.ids,
    required this.specs,
    required this.defaultLayout,
    required this.layout,
    required this.onLayoutChanged,
    required this.onLayoutFitted,
    required this.selectedId,
    this.warningId,
    required this.lockedIds,
    required this.snapToGrid,
    required this.onSelect,
    required this.onPanelSize,
    this.onStart,
    this.onCollision,
    this.onBoundaryWarning,
  });
  @override
  State<_EditablePadPanel> createState() => _EditablePadPanelState();
}

class _EditablePadPanelState extends State<_EditablePadPanel> {
  late Map<String, GamepadButtonLayout> _layout;
  bool _initialized = false;
  bool _showGuideX = false;
  bool _showGuideY = false;
  bool _guideSnapActive = false;
  double? _guideX;
  double? _guideY;
  @override
  void initState() {
    super.initState();
    _layout = Map<String, GamepadButtonLayout>.from(widget.layout);
  }

  @override
  void didUpdateWidget(covariant _EditablePadPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.layout, widget.layout)) {
      _layout = Map<String, GamepadButtonLayout>.from(widget.layout);
    }
    if (oldWidget.selectedId != widget.selectedId) {
      _resetGuide(notify: false);
    }
  }

  void _resetGuide({bool notify = true}) {
    if (!_showGuideX &&
        !_showGuideY &&
        !_guideSnapActive &&
        _guideX == null &&
        _guideY == null) {
      return;
    }
    void clearState() {
      _showGuideX = false;
      _showGuideY = false;
      _guideSnapActive = false;
      _guideX = null;
      _guideY = null;
    }

    if (notify) {
      setState(clearState);
    } else {
      clearState();
    }
  }

  void _handleGuideChanged(GamepadEditGuideState guide) {
    final nextShowX = guide.showVertical;
    final nextShowY = guide.showHorizontal;
    final nextSnap = guide.snap && (nextShowX || nextShowY);
    final nextX = nextShowX ? guide.verticalX : null;
    final nextY = nextShowY ? guide.horizontalY : null;
    if (_showGuideX == nextShowX &&
        _showGuideY == nextShowY &&
        _guideSnapActive == nextSnap &&
        _guideX == nextX &&
        _guideY == nextY) {
      return;
    }
    setState(() {
      _showGuideX = nextShowX;
      _showGuideY = nextShowY;
      _guideSnapActive = nextSnap;
      _guideX = nextX;
      _guideY = nextY;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.ids.isEmpty) {
      return Center(
        child: Text(
          'Tap + to add buttons',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, c) {
        final size = Size(c.maxWidth, c.maxHeight);
        // No room for the pad (e.g. a very short window): draw nothing
        // rather than fit the layout into zero space.
        if (size.isEmpty) return const SizedBox.shrink();
        widget.onPanelSize(size);
        final defaults = widget.defaultLayout(size, widget.ids);
        // Buttons the user placed keep their spots when fitting below.
        final fitOrder = GamepadEditMetrics.savedFirst(
          widget.ids,
          _layout.containsKey,
        );
        bool changed = false;
        if (!_initialized) {
          _initialized = true;
        }
        for (final id in widget.ids) {
          final def = defaults[id];
          if (def != null && _layout[id] == null) {
            _layout[id] = def;
            changed = true;
          }
        }
        _layout.removeWhere((k, _) => !widget.ids.contains(k));
        // A layout from another screen size can sit past the edge or on
        // top of another button: show it moved into place (saved only once
        // the user edits).
        final fitted = _fitLayoutToPanel(size, fitOrder, _layout);
        if (!identical(fitted, _layout)) {
          fitted.forEach((id, layout) => _layout[id] = layout);
          changed = true;
        }
        if (changed) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            setState(() {});
            widget.onLayoutFitted(_layout);
          });
        }
        final guides = Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(
              painter: GamepadEditAlignmentGuidesPainter(
                showVertical: _showGuideX,
                showHorizontal: _showGuideY,
                verticalX: _guideX,
                horizontalY: _guideY,
                color: _guideSnapActive
                    ? _opacity(const Color(0xFFFACC15), 0.95)
                    : _opacity(const Color(0xFFFACC15), 0.60),
              ),
            ),
          ),
        );
        return Stack(
          children: [
            // Same box the buttons are placed and snapped in.
            if (widget.snapToGrid)
              const Positioned.fill(child: GamepadEditGrid()),
            if (widget.variant.guidesUnderButtons) guides,
            ...widget.ids.map((id) {
              final spec = widget.specs[id];
              final layout = _layout[id];
              if (spec == null || layout == null) {
                return const SizedBox.shrink();
              }
              return _EditableButton(
                id: id,
                layout: layout,
                panelSize: size,
                asset: spec.asset,
                allLayouts: _layout,
                selected: widget.selectedId == id,
                externalWarning: widget.warningId == id,
                dimmed: widget.selectedId != null && widget.selectedId != id,
                locked: widget.lockedIds.contains(id),
                snapToGrid: widget.snapToGrid,
                pinchResize: widget.variant.pinchResize,
                nearCollisionWarning: widget.variant.nearCollisionWarning,
                opaqueHitTest: widget.variant.editorOpaqueHitTest,
                onChanged: (next) {
                  setState(() => _layout[id] = next);
                },
                onGuideChanged: _handleGuideChanged,
                onEnd: () {
                  _resetGuide();
                  widget.onLayoutChanged(_layout);
                },
                onTap: () => widget.onSelect(id),
                onStart: widget.onStart,
                onCollision: widget.onCollision,
                onBoundaryWarning: widget.onBoundaryWarning,
              );
            }),
            if (!widget.variant.guidesUnderButtons) guides,
          ],
        );
      },
    );
  }
}

class _LayoutPadPanel extends StatelessWidget {
  final bool lightPressImpact;
  final List<String> ids;
  final Map<String, GamepadButtonSpec> specs;
  final _DefaultLayout defaultLayout;
  final Map<String, GamepadButtonLayout> layout;
  final void Function(String id, bool down) onPressChanged;
  final Listenable resetSignal;
  const _LayoutPadPanel({
    required this.lightPressImpact,
    required this.ids,
    required this.specs,
    required this.defaultLayout,
    required this.layout,
    required this.onPressChanged,
    required this.resetSignal,
  });
  @override
  Widget build(BuildContext context) {
    if (ids.isEmpty) {
      return Center(
        child: Text(
          'No buttons',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, c) {
        final size = Size(c.maxWidth, c.maxHeight);
        // No room for the pad (e.g. a very short window): draw nothing
        // rather than fit the layout into zero space.
        if (size.isEmpty) return const SizedBox.shrink();
        final defaults = defaultLayout(size, ids);
        final effective = _fitLayoutToPanel(
          size,
          GamepadEditMetrics.savedFirst(ids, layout.containsKey),
          {...defaults, ...layout},
        );
        final w = size.width;
        final h = size.height;
        return Stack(
          children: ids.map((id) {
            final spec = specs[id];
            final l = effective[id];
            if (spec == null || l == null) {
              return const SizedBox.shrink();
            }
            final d = GamepadEditMetrics.sizePx(size, l.size);
            final cx = l.cx * w;
            final cy = l.cy * h;
            return Positioned(
              left: cx - d / 2,
              top: cy - d / 2,
              child: GamepadImageHoldButton(
                label: spec.label,
                sendValue: spec.sendValue,
                asset: spec.asset,
                diameter: d,
                showLabel: false,
                resetSignal: resetSignal,
                lightImpactBeforeBuzz: lightPressImpact,
                onPressChanged: onPressChanged,
              ),
            );
          }).toList(),
        );
      },
    );
  }
}

class _EditableButton extends StatefulWidget {
  final String id;
  final GamepadButtonLayout layout;
  final Size panelSize;
  final String asset;
  final Map<String, GamepadButtonLayout> allLayouts;
  final bool selected;
  final bool externalWarning;
  final bool dimmed;
  final bool locked;
  final bool snapToGrid;
  final bool pinchResize;
  final bool nearCollisionWarning;
  final bool opaqueHitTest;
  final ValueChanged<GamepadButtonLayout> onChanged;
  final ValueChanged<GamepadEditGuideState>? onGuideChanged;
  final VoidCallback onEnd;
  final VoidCallback onTap;
  final VoidCallback? onStart;
  final VoidCallback? onCollision;
  final VoidCallback? onBoundaryWarning;
  const _EditableButton({
    required this.id,
    required this.layout,
    required this.panelSize,
    required this.asset,
    required this.allLayouts,
    required this.selected,
    this.externalWarning = false,
    required this.dimmed,
    required this.locked,
    required this.snapToGrid,
    required this.pinchResize,
    required this.nearCollisionWarning,
    required this.opaqueHitTest,
    required this.onChanged,
    this.onGuideChanged,
    required this.onEnd,
    required this.onTap,
    this.onStart,
    this.onCollision,
    this.onBoundaryWarning,
  });
  @override
  State<_EditableButton> createState() => _EditableButtonState();
}

class _EditableButtonState extends State<_EditableButton> {
  Offset _startFocal = Offset.zero;
  GamepadButtonLayout _startLayout = const GamepadButtonLayout(0, 0, 0);

  /// True only while a drag that began on the already-selected button is
  /// running. A touch on an unselected button just selects it; the rest of
  /// that gesture must not move it, even though it is selected by then.
  bool _gestureActive = false;
  static const double _safeEdgePad = GamepadEditMetrics.safeEdgePad;
  static const double _safeTopEdgePad = GamepadEditMetrics.safeTopEdgePad;
  static const double _snapThresholdPx = 5.0;
  static const double _edgeWarnThresholdPx =
      GamepadEditMetrics.edgeWarnThresholdPx;
  bool _dragging = false;
  static const double _nearCollisionPx = 10.0;
  bool _colliding = false;

  /// Within [_nearCollisionPx] of the minimum gap (only with
  /// [_EditableButton.nearCollisionWarning]).
  bool _nearCollision = false;
  bool _nearEdgeWarning = false;
  void _onScaleStart(ScaleStartDetails d) {
    _gestureActive = false;
    if (widget.locked) return;
    if (!widget.selected) {
      widget.onTap();
      return;
    }
    _gestureActive = true;
    _startFocal = d.focalPoint;
    _startLayout = widget.layout;
    _dragging = false;
    _nearEdgeWarning = false;
    widget.onGuideChanged?.call(const GamepadEditGuideState.hidden());
    widget.onStart?.call();
  }

  void _onScaleUpdate(ScaleUpdateDetails d) {
    if (!_gestureActive || widget.locked || !widget.selected) return;
    final w = widget.panelSize.width;
    final h = widget.panelSize.height;
    final s = GamepadEditMetrics.panelUnit(widget.panelSize);
    double px(double size) => GamepadEditMetrics.sizePx(widget.panelSize, size);
    final dx = d.focalPoint.dx - _startFocal.dx;
    final dy = d.focalPoint.dy - _startFocal.dy;
    final moved = dx.abs() > 1 || dy.abs() > 1;
    if (moved && !_dragging) {
      setState(() => _dragging = true);
    }
    // A plain drag (scale 1) keeps the size; pinching stays within the
    // editor's range, never below a pressable button.
    double size = d.scale == 1.0 || !widget.pinchResize
        ? _startLayout.size
        : (_startLayout.size * d.scale).clamp(
            GamepadEditMetrics.minSizeFactor(_minBtnSize, s),
            _maxBtnSize,
          );
    final sizePx = px(size);
    final half = sizePx / 2;
    double cx = _startLayout.cx * w + dx;
    double cy = _startLayout.cy * h + dy;
    if (widget.snapToGrid) {
      cx = GamepadEditMetrics.snapToGrid(cx);
      cy = GamepadEditMetrics.snapToGrid(cy);
    }
    final centerX = w / 2;
    final centerY = h / 2;
    final snapX = (cx - centerX).abs() <= _snapThresholdPx;
    final snapY = (cy - centerY).abs() <= _snapThresholdPx;
    if (snapX) cx = centerX;
    if (snapY) cy = centerY;
    widget.onGuideChanged?.call(
      GamepadEditGuideState(
        showVertical: snapX,
        showHorizontal: snapY,
        verticalX: snapX ? 0.5 : null,
        horizontalY: snapY ? 0.5 : null,
        snap: snapX || snapY,
      ),
    );
    final minX = _safeEdgePad + half;
    final maxX = w - _safeEdgePad - half;
    final minY = _safeTopEdgePad + half;
    final maxY = h - _safeEdgePad - half;
    final attemptedOutOfBounds =
        cx < minX || cx > maxX || cy < minY || cy > maxY;
    cx = GamepadEditMetrics.clampCentre(cx, minX, maxX);
    cy = GamepadEditMetrics.clampCentre(cy, minY, maxY);
    final nearEdge =
        attemptedOutOfBounds ||
        ((cx - minX).abs() <= _edgeWarnThresholdPx) ||
        ((maxX - cx).abs() <= _edgeWarnThresholdPx) ||
        ((cy - minY).abs() <= _edgeWarnThresholdPx) ||
        ((maxY - cy).abs() <= _edgeWarnThresholdPx);
    if (nearEdge != _nearEdgeWarning) {
      setState(() => _nearEdgeWarning = nearEdge);
      if (nearEdge) {
        widget.onBoundaryWarning?.call();
      }
    }
    var collides = false;
    var near = false;
    for (final entry in widget.allLayouts.entries) {
      if (entry.key == widget.id) continue;
      final other = entry.value;
      final otherCentre = Offset(other.cx * w, other.cy * h);
      final otherRadius = px(other.size) / 2;
      if (GamepadEditMetrics.crowdsNeighbour(
        fromCentre: Offset(widget.layout.cx * w, widget.layout.cy * h),
        fromRadius: px(widget.layout.size) / 2,
        toCentre: Offset(cx, cy),
        toRadius: sizePx / 2,
        otherCentre: otherCentre,
        otherRadius: otherRadius,
      )) {
        collides = true;
        near = true;
        break;
      }
      final gap =
          (Offset(cx, cy) - otherCentre).distance - sizePx / 2 - otherRadius;
      if (gap < GamepadEditMetrics.minControlGap + _nearCollisionPx) {
        near = true;
      }
    }
    near = near && widget.nearCollisionWarning;
    if (near != _nearCollision) {
      setState(() => _nearCollision = near);
    }
    if (collides) {
      if (!_colliding) {
        HapticFeedback.vibrate();
        setState(() => _colliding = true);
        widget.onCollision?.call();
      }
      return;
    }
    if (_colliding) {
      setState(() => _colliding = false);
    }
    widget.onChanged(GamepadButtonLayout(cx / w, cy / h, size));
  }

  @override
  Widget build(BuildContext context) {
    final w = widget.panelSize.width;
    final h = widget.panelSize.height;
    final size = GamepadEditMetrics.sizePx(
      widget.panelSize,
      widget.layout.size,
    );
    final cx = widget.layout.cx * w;
    final cy = widget.layout.cy * h;
    final showWarning =
        _colliding ||
        _nearCollision ||
        _nearEdgeWarning ||
        widget.externalWarning;
    // Drawn exactly as in play (same inset and fit, ears and tail
    // included), so spacing in the editor is what the driver gets.
    Widget buildButtonVisual() => Padding(
      padding: const EdgeInsets.all(2),
      child: Image.asset(
        widget.asset,
        fit: BoxFit.contain,
        errorBuilder: (context, error, stackTrace) => Container(
          color: _opacity(Colors.red, 0.18),
          alignment: Alignment.center,
          child: Text(
            widget.asset.split('/').last.split('.').first,
            style: Theme.of(context).textTheme.labelSmall,
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
    final buttonContent = SizedBox(
      width: size,
      height: size,
      child: Stack(
        fit: StackFit.expand,
        children: [
          GamepadEditSelectionVisual(
            selected: widget.selected,
            dimmed: widget.dimmed,
            warning: showWarning,
            selectionMask: buildButtonVisual(),
            child: buildButtonVisual(),
          ),
        ],
      ),
    );
    return Positioned(
      left: cx - size / 2,
      top: cy - size / 2,
      child: GestureDetector(
        behavior: widget.opaqueHitTest ? HitTestBehavior.opaque : null,
        onScaleStart: widget.locked ? null : _onScaleStart,
        onScaleUpdate: widget.locked ? null : _onScaleUpdate,
        onScaleEnd: widget.locked
            ? null
            : (_) {
                final began = _gestureActive;
                _gestureActive = false;
                if (!began) return;
                widget.onGuideChanged?.call(
                  const GamepadEditGuideState.hidden(),
                );
                if (_colliding ||
                    _nearCollision ||
                    _dragging ||
                    _nearEdgeWarning) {
                  setState(() {
                    _colliding = false;
                    _nearCollision = false;
                    _dragging = false;
                    _nearEdgeWarning = false;
                  });
                }
                widget.onEnd();
              },
        onTap: widget.onTap,
        child: SizedBox(
          width: size,
          height: size,
          child: widget.opaqueHitTest
              ? IgnorePointer(child: buttonContent)
              : buttonContent,
        ),
      ),
    );
  }
}
