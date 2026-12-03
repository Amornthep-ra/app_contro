// lib/features/gamepad/gamepad_page.dart
import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/ui/clean_palette.dart';
import '../../core/widgets/control_speed_panel.dart';
import '../../core/ui/control_speed.dart';
import '../../core/widgets/control_input_gate.dart';
import '../../core/widgets/control_page_mixin.dart';
import '../../core/widgets/control_background.dart';
import '../../core/widgets/editable_pad_control.dart';
import '../../core/widgets/gamepad_edit_hint.dart';
import '../../core/widgets/gamepad_control_toolbar.dart';
import 'package:flutter/services.dart';
import '../../core/ble/ble_manager.dart';
import '../../core/ble/joystick_packet.dart';
import '../../core/ble/control_timing.dart';
import '../../core/ui/control_mode.dart';
import '../../core/ui/control_mode_preference.dart';
import '../../core/ui/gamepad_components.dart';
import '../../core/ui/gamepad_edit_metrics.dart';
import '../../core/ui/pad_button_face.dart';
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
import '../../core/widgets/pad_layout_editor.dart';
import 'control_mode_settings_page.dart';
import 'gamepad_variant.dart';

export 'gamepad_variant.dart' show GamepadVariant;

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
  bool _menuOpen = false;

  /// The buttons on the pad, where they are, and their editing.
  late final _editor = PadLayoutEditor(
    rules: _spec.editRules,
    defaultLayout: _spec.defaultLayout,
    defaultActive: _buttonSpecs.keys.toSet(),
    order: (active) => [
      for (final group in _spec.groups) ...active.where(group.ids.contains),
    ],
  );
  DateTime _lastRejectHapticAt = DateTime.fromMillisecondsSinceEpoch(0);

  /// A button is being moved or sized by touch (the editor tip hides).
  bool _editDragging = false;

  /// A control was moved and that is not saved yet. A drag saves when it
  /// ends, but Lock, Done or leaving the page can cut it off.
  bool _moveUnsaved = false;
  String? _editWarningId;
  final _editNotices = GamepadEditNotices();
  Timer? _editWarningTimer;
  Timer? _tick;
  String _lastPacketKey = '';
  int _lastSendMs = 0;

  /// Tells the hold buttons that input was cleared, so they stop showing
  /// a press and ignore fingers still down (as on the Joystick page).
  final _inputResetSignal = ValueNotifier<int>(0);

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
    final layoutsLoaded = trackLayoutLoad(_loadPad());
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
    _saveCutOffMove();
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

  Future<void> _savePreset(int slot, String name) => _spec.store.savePreset(
    slot,
    _editor.layout,
    _editor.ids,
    name: name,
    extra: {
      if (_spec.presetSpeedLevel) 'speed': _speed.level.label,
      'drive': _speed.drive,
      'turn': _speed.turn,
    },
  );

  Future<void> _loadPreset(int slot) async {
    final saved = await _spec.store.loadPreset(
      slot,
      now: () => (layout: _editor.layout, active: _editor.active),
    );
    if (saved == null || !mounted) return;
    final data = saved.data;
    // Undo in the editor brings back what was on the pad before.
    _editor.remember();
    resetInputState();
    _editor.show(saved.pad.layout, saved.pad.active);
    _editWarningId = null;
    _speed = _presetSpeed(data['drive'], data['turn'], data['speed']);
    setState(() {});
    _savePad();
    unawaited(ControlSpeedStore.save(_speed));
    _sendBinary(force: true);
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
    store: _spec.presets,
    onSave: _savePreset,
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

  Future<void> _loadPad() async {
    final saved = await _spec.store.load();
    _editor.show(saved.layout, saved.active);
    if (mounted) setState(() {});
  }

  Future<void> _savePad() {
    _moveUnsaved = false;
    return _spec.store.save(_editor.layout, _editor.ids);
  }

  void _saveCutOffMove() {
    if (_moveUnsaved) unawaited(_savePad());
  }

  @override
  void toggleEdit() {
    if (!editMode && !layoutLoaded) return;
    stopControlForEditor();
    _saveCutOffMove();
    setState(() {
      editMode = !editMode;
      _editWarningId = null;
      // A drag cut off by Done never ends; the tip must show next time.
      _editDragging = false;
    });
  }

  void _selectButton(String id) {
    setState(() {
      _editor.selectedId = id;
      _editWarningId = null;
      _editDragging = false;
    });
  }

  void _startEditTransform() {
    _editor.remember();
    setState(() {
      _editWarningId = null;
      // The tip at the top fades out while a button is moved.
      _editDragging = true;
    });
  }

  void _undo() => _stepHistory(_editor.undo);

  void _redo() => _stepHistory(_editor.redo);

  void _stepHistory(VoidCallback step) {
    setState(() {
      step();
      _editWarningId = null;
      // Nothing is held in the editor.
      _held.clear();
      _command = kIdle;
    });
    _savePad();
  }

  void _adjustSelectedSize(double delta) {
    final result = _editor.resizeSelected(delta);
    final id = _editor.selectedId;
    switch (result) {
      case null:
        return;
      case PadResizeResult.sizeLimit:
        _showSizeLimit(delta > 0);
        _flashEditWarning(id!);
      case PadResizeResult.edge:
        HapticFeedback.vibrate();
        setState(() => _editWarningId = id);
        _showBoundaryWarning();
      case PadResizeResult.overlap:
        HapticFeedback.vibrate();
        setState(() => _editWarningId = id);
        _showOverlapWarning();
      case PadResizeResult.done:
        setState(() => _editWarningId = null);
        _savePad();
    }
  }

  void _toggleSelectedLock() {
    _saveCutOffMove();
    setState(() {
      // Locking stops a drag of this button without an end event.
      _editDragging = false;
      _editor.toggleSelectedLock();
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

  void _resetLayouts() {
    _editor.remember();
    setState(() {
      _editor.reset();
      _held.clear();
      _editWarningId = null;
    });
    unawaited(_spec.store.clear());
    _updateCommand();
  }

  void _toggleActive(String id) {
    final group = _spec.groupOf(id);
    if (group == null) return;
    _editor.remember();
    final removing = _editor.active.contains(id);
    setState(() {
      if (removing) {
        _editor.remove(id);
        // Its drag (if any) ends with it, without an end event.
        _editDragging = false;
        // Nothing is held in the editor.
        _held.clear();
      } else {
        _editor.add(id);
      }
    });
    _savePad();
  }

  void _removeSelected() {
    final id = _editor.selectedId;
    if (id == null) return;
    _toggleActive(id);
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
                    glyph: b.glyph,
                  ),
              ],
            ),
        ],
        isActive: (id) => _editor.active.contains(id),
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
    return GamepadEditToolbar(
      buttonsKey: const ValueKey('gamepad-edit-controls'),
      hasSelection: _editor.selectedId != null,
      selectedLocked: _editor.selectedLocked,
      showGrid: _showGrid,
      canUndo: _editor.canUndo,
      canRedo: _editor.canRedo,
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
                  : withBluetoothAttention(
                      ConnectionStatusBadge(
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
                          hasSelection: _editor.selectedId != null,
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
                                            ids: _editor.ids,
                                            specs: _buttonSpecs,
                                            defaultLayout: _spec.defaultLayout,
                                            layout: _editor.layout,
                                            onLayoutChanged: (next) {
                                              setState(() {
                                                _editDragging = false;
                                                _editor.layout = next;
                                                _editWarningId = null;
                                              });
                                              _savePad();
                                            },
                                            onLayoutMoving: (next) {
                                              _editor.layout = next;
                                              _moveUnsaved = true;
                                            },
                                            onLayoutFitted: (next) => setState(
                                              () => _editor.layout = next,
                                            ),
                                            selectedId: _editor.selectedId,
                                            dragging: _editDragging,
                                            lockedIds: _editor.locked,
                                            snapToGrid: _showGrid,
                                            onSelect: _selectButton,
                                            onPanelSize: (size) {
                                              _editor.panel = size;
                                            },
                                            onStart: _startEditTransform,
                                            onCollision: _showOverlapWarning,
                                            onBoundaryWarning:
                                                _showBoundaryWarning,
                                            warningId: _editWarningId,
                                          )
                                        : _LayoutPadPanel(
                                            variant: _spec,
                                            ids: _editor.ids,
                                            specs: _buttonSpecs,
                                            defaultLayout: _spec.defaultLayout,
                                            layout: _editor.layout,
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

class _EditablePadPanel extends StatefulWidget {
  final GamepadVariantSpec variant;
  final List<String> ids;
  final Map<String, GamepadButtonSpec> specs;
  final _DefaultLayout defaultLayout;
  final Map<String, GamepadButtonLayout> layout;
  final ValueChanged<Map<String, GamepadButtonLayout>> onLayoutChanged;

  /// The layout at every step of a drag.
  final ValueChanged<Map<String, GamepadButtonLayout>> onLayoutMoving;

  /// The layout moved into place for this screen (missing buttons added,
  /// ones past the edge or overlapping moved). Shown, not saved: only a
  /// real edit is saved, so opening the editor on a smaller screen does not
  /// overwrite a layout made on a bigger one.
  final ValueChanged<Map<String, GamepadButtonLayout>> onLayoutFitted;
  final String? selectedId;
  final bool dragging;
  final String? warningId;
  final Set<String> lockedIds;
  final bool snapToGrid;
  final ValueChanged<String> onSelect;
  final ValueChanged<Size> onPanelSize;
  final VoidCallback onStart;
  final VoidCallback onCollision;
  final VoidCallback onBoundaryWarning;
  const _EditablePadPanel({
    required this.variant,
    required this.ids,
    required this.specs,
    required this.defaultLayout,
    required this.layout,
    required this.onLayoutChanged,
    required this.onLayoutMoving,
    required this.onLayoutFitted,
    required this.selectedId,
    required this.dragging,
    this.warningId,
    required this.lockedIds,
    required this.snapToGrid,
    required this.onSelect,
    required this.onPanelSize,
    required this.onStart,
    required this.onCollision,
    required this.onBoundaryWarning,
  });
  @override
  State<_EditablePadPanel> createState() => _EditablePadPanelState();
}

class _EditablePadPanelState extends State<_EditablePadPanel> {
  late Map<String, GamepadButtonLayout> _layout;
  bool _initialized = false;
  GamepadEditGuideState _guide = GamepadEditGuideState.hidden;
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
    // Selecting another button or locking this one ends a drag unreported.
    if (oldWidget.selectedId != widget.selectedId ||
        widget.lockedIds.contains(widget.selectedId)) {
      _guide = GamepadEditGuideState.hidden;
    }
  }

  void _showGuide(GamepadEditGuideState guide) {
    if (guide != _guide) setState(() => _guide = guide);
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
        final fitted = widget.variant.editRules.fit(size, fitOrder, _layout);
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
                showVertical: _guide.verticalX != null,
                showHorizontal: _guide.horizontalY != null,
                verticalX: _guide.verticalX,
                horizontalY: _guide.horizontalY,
                color: _opacity(const Color(0xFFFACC15), 0.95),
              ),
            ),
          ),
        );
        final controls = widget.ids.map((id) {
          final spec = widget.specs[id];
          final layout = _layout[id];
          if (spec == null || layout == null) {
            return const SizedBox.shrink();
          }
          // Drawn exactly as in play, so spacing in the editor is what
          // the driver gets.
          final face = PadButtonFace(glyph: spec.glyph);
          return EditablePadControl(
            id: id,
            rules: widget.variant.editRules,
            layout: layout,
            panelSize: size,
            allLayouts: _layout,
            selected: widget.selectedId == id,
            externalWarning: widget.warningId == id,
            dimmed: widget.selectedId != null && widget.selectedId != id,
            locked: widget.lockedIds.contains(id),
            snapToGrid: widget.snapToGrid,
            hitTestBehavior: widget.variant.editorOpaqueHitTest
                ? HitTestBehavior.opaque
                : null,
            selectionMask: face,
            onChanged: (next) {
              setState(() => _layout[id] = next);
              widget.onLayoutMoving(_layout);
            },
            onGuideChanged: _showGuide,
            onEnd: () => widget.onLayoutChanged(_layout),
            onSelect: () => widget.onSelect(id),
            onStart: widget.onStart,
            onCollision: widget.onCollision,
            onBoundaryWarning: widget.onBoundaryWarning,
            builder: (_, _) => face,
          );
        }).toList();
        return Stack(
          children: [
            // Same box the buttons are placed and snapped in.
            if (widget.snapToGrid)
              const Positioned.fill(child: GamepadEditGrid()),
            if (widget.variant.guidesUnderButtons) guides,
            ...widget.dragging
                ? EditablePadControl.selectedOnTop(controls)
                : controls,
            if (!widget.variant.guidesUnderButtons) guides,
          ],
        );
      },
    );
  }
}

class _LayoutPadPanel extends StatelessWidget {
  final GamepadVariantSpec variant;
  final List<String> ids;
  final Map<String, GamepadButtonSpec> specs;
  final _DefaultLayout defaultLayout;
  final Map<String, GamepadButtonLayout> layout;
  final void Function(String id, bool down) onPressChanged;
  final Listenable resetSignal;
  const _LayoutPadPanel({
    required this.variant,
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
        final effective = variant.editRules.fit(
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
              child: GamepadPadHoldButton(
                label: spec.label,
                sendValue: spec.sendValue,
                glyph: spec.glyph,
                diameter: d,
                showLabel: false,
                resetSignal: resetSignal,
                lightImpactBeforeBuzz: variant.lightPressImpact,
                onPressChanged: onPressChanged,
              ),
            );
          }).toList(),
        );
      },
    );
  }
}
