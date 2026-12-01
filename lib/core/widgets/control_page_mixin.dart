import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../ble/ble_connection_coordinator.dart';
import '../ble/ble_manager.dart';
import '../ui/control_mode.dart';
import '../ui/control_mode_preference.dart';
import '../ui/clean_palette.dart';
import 'control_attention_ring.dart';
import 'control_start_stop.dart';
import 'gamepad_appbar_controls.dart';
import 'pairing_code_dialog.dart';

/// Log source of each mode switch, kept from the per-page versions so
/// logs compare with older builds.
const _modeSwitchSources = <(ControlMode, ControlMode), String>{
  (ControlMode.fourButton, ControlMode.eightButton):
      'gamepad_preset_to_precision',
  (ControlMode.fourButton, ControlMode.joystick): 'gamepad_4_to_joystick',
  (ControlMode.eightButton, ControlMode.fourButton):
      'gamepad_precision_to_preset',
  (ControlMode.eightButton, ControlMode.joystick): 'gamepad_8_to_joystick',
  (ControlMode.joystick, ControlMode.fourButton): 'joystick_to_gamepad_4',
  (ControlMode.joystick, ControlMode.eightButton): 'joystick_to_gamepad_8',
};

/// What the 4 BTN, 8 BTN and Joystick pages share: the control session
/// (BLE ownership, Start/Stop, leaving the page), the layout editor and
/// opening from Settings. Each page only says what it sends.
///
/// Call [initControlSession] from `initState` and [disposeControlSession]
/// from `dispose`.
mixin ControlPageMixin<T extends StatefulWidget> on State<T> {
  /// BLE traffic owner while this page holds control; null otherwise.
  int? controlOwner;
  bool controlStarted = false;
  bool startInProgress = false;

  /// Set once the page starts leaving (Back or dispose); nothing may start.
  bool leavingControlPage = false;

  /// Set while the page hands control over to another mode's page.
  bool modeSwitchInProgress = false;

  /// Set once the saved layout has loaded (or failed to). The editor waits
  /// for it, so a late load cannot overwrite what was just dragged.
  bool layoutLoaded = false;

  /// Wraps the page's layout load so [layoutLoaded] follows it.
  Future<void> trackLayoutLoad(Future<void> load) =>
      load.whenComplete(() => layoutLoaded = true);

  StreamSubscription<bool>? _controlConnectionSub;

  bool get editMode;

  /// The mode this page shows.
  ControlMode get controlMode;

  /// Called inside the [setState] that starts a mode switch, to close
  /// page-specific menus.
  void onModeSwitchStarted() {}

  /// Name given to the BLE owner, also the prefix of its log sources.
  String get controlOwnerName;

  /// Test seam: replaces [BleConnectionCoordinator.acquireControlForStart].
  Future<int?> Function()? get acquireControlOverride;

  /// Starts the page's periodic send loop, if it has one.
  void startControlLoop();

  /// Stops the page's periodic send loop, if it has one.
  void stopControlLoop();

  /// Stops all sending for good: the page is leaving.
  void stopSendingForExit() => stopControlLoop();

  /// Sends the first (neutral) packet right after Start.
  void sendStartPacket();

  /// Sends the stop packet when giving control back on a normal exit.
  Future<void> sendExitStop(int owner) async {
    final manager = BleManager.instance;
    if (manager.isConnected) await manager.sendControlStop(owner: owner);
  }

  /// Clears held buttons and sticks.
  void resetInputState();
  void toggleEdit();
  Future<void> showPresetSheet();

  /// Rings Start / the Bluetooth badge when a locked tap says to use it.
  final startAttention = ControlAttentionSignal();

  /// Start on this page failed and nothing changed since (no connection
  /// change, no Start that worked): pointing at Start again would only
  /// repeat that failure.
  bool _startFailed = false;
  final bluetoothAttention = ControlAttentionSignal();

  bool get canStartControl =>
      !leavingControlPage && !startInProgress && !modeSwitchInProgress;

  /// Whether a control packet may go out now.
  bool get canSendControl =>
      controlStarted &&
      !startInProgress &&
      !modeSwitchInProgress &&
      controlOwner != null &&
      !BleManager.instance.controlSuspendedForLifecycle;

  void initControlSession() {
    BleManager.instance.controlSuspendedListenable.addListener(
      handleControlSuspended,
    );
    _controlConnectionSub = BleManager.instance.connectionStream.listen((
      connected,
    ) {
      if (!mounted) return;
      _startFailed = false;
      resetInputState();
      if (!connected) {
        stopControlLoop();
        setState(() => controlStarted = false);
        unawaited(releaseControl());
      }
    });
  }

  void disposeControlSession() {
    leavingControlPage = true;
    stopSendingForExit();
    _controlConnectionSub?.cancel();
    BleManager.instance.controlSuspendedListenable.removeListener(
      handleControlSuspended,
    );
    startAttention.dispose();
    bluetoothAttention.dispose();
    unawaited(releaseControl());
  }

  Future<void> startControl() async {
    final suspended = BleManager.instance.controlSuspendedForLifecycle;
    if ((controlStarted && !suspended) || !canStartControl) return;
    // Start was what the hint asked for: it has done its job.
    hideGamepadTopNotice();
    setState(() => startInProgress = true);
    final owner =
        await (acquireControlOverride?.call() ??
            BleConnectionCoordinator.instance.acquireControlForStart(
              ownerName: controlOwnerName,
            ));
    // Give control back if the page left, switched mode or opened the
    // editor while Start was pending, or the app was suspended meanwhile
    // (that stop ran while Start was not shown as started).
    if (!mounted ||
        leavingControlPage ||
        modeSwitchInProgress ||
        editMode ||
        (owner != null && BleManager.instance.controlSuspendedForLifecycle)) {
      if (owner != null) {
        await BleManager.instance.stopAndReleaseControl(owner: owner);
      }
      if (mounted) setState(() => startInProgress = false);
      return;
    }
    if (owner == null) {
      setState(() => startInProgress = false);
      if (requiresBlePairingCode(
        BleConnectionCoordinator.instance.state.securityState,
      )) {
        final paired = await promptForBlePairingCode(context: context);
        if (paired == true && mounted) {
          await startControl();
        }
        return;
      }
      _startFailed = true;
      showStartBluetoothNotice(failed: true);
      return;
    }
    _startFailed = false;
    controlOwner = owner;
    resetInputState();
    setState(() {
      startInProgress = false;
      controlStarted = true;
    });
    startControlLoop();
    sendStartPacket();
  }

  Future<void> stopControl() async {
    if (!controlStarted) return;
    stopControlLoop();
    resetInputState();
    if (mounted) setState(() => controlStarted = false);
    await releaseControl(emergency: true);
  }

  /// Gives BLE control back. [emergency] stops the robot like Emergency
  /// Stop; otherwise it sends the stop packet and releases the traffic mode.
  Future<void> releaseControl({bool emergency = false}) async {
    final owner = controlOwner;
    controlOwner = null;
    if (owner == null) return;
    final manager = BleManager.instance;
    if (emergency) {
      await manager.emergencyStopAndReleaseControl(
        owner: owner,
        source: '${controlOwnerName}_emergency_stop',
      );
      return;
    }
    manager.disableControlReconnect(owner);
    try {
      await sendExitStop(owner);
    } finally {
      manager.releaseTrafficMode(owner);
    }
  }

  /// Leaves the page (app bar Back and system back): once only, after
  /// control was given back.
  Future<void> exitControlPage() async {
    if (leavingControlPage) return;
    leavingControlPage = true;
    final route = ModalRoute.of(context);
    stopSendingForExit();
    await releaseControl();
    if (!mounted) return;
    final navigator = Navigator.of(context);
    // A dialog (or Settings) may have opened while the stop packet was
    // sent: close what sits on this page, then the page itself.
    if (route != null && route.isActive && !route.isCurrent) {
      navigator.popUntil((r) => r == route);
    }
    if (navigator.canPop()) {
      navigator.pop();
    } else {
      navigator.pushNamedAndRemoveUntil(
        Navigator.defaultRouteName,
        (route) => false,
      );
    }
  }

  /// Entering the editor stops driving like Emergency Stop; driving again
  /// needs Start. Call from [toggleEdit] before flipping [editMode].
  void stopControlForEditor() {
    if (!editMode && controlStarted) unawaited(stopControl());
  }

  /// Opens Settings (the route [buildRoute] makes), then opens what it
  /// asked for here or switches to the mode it picked.
  Future<void> openControlSettings(
    Route<ControlModeSettingsResult> Function() buildRoute,
  ) async {
    if (editMode || modeSwitchInProgress || leavingControlPage) return;
    final result = await Navigator.of(context).push(buildRoute());
    if (!mounted || result == null || leavingControlPage) return;
    if (result.mode == controlMode) {
      openFromSettings(result.open);
      return;
    }
    await switchToControlMode(result.mode, open: result.open);
  }

  /// Replaces this page with [target]'s page, handing BLE control over so
  /// the robot keeps its link, then opens [open] there.
  Future<void> switchToControlMode(
    ControlMode target, {
    ControlModeOpen? open,
  }) async {
    if (modeSwitchInProgress ||
        editMode ||
        leavingControlPage ||
        target == controlMode) {
      return;
    }
    final owner = controlOwner;
    setState(() {
      modeSwitchInProgress = true;
      controlStarted = false;
      onModeSwitchStarted();
    });
    resetInputState();
    stopSendingForExit();
    unawaited(ControlModePreference.save(target));
    controlOwner = null;
    if (owner != null) {
      BleManager.instance.handoffControlForModeSwitch(
        owner: owner,
        source: _modeSwitchSources[(controlMode, target)]!,
      );
    }
    if (!mounted) return;
    Navigator.of(context).pushReplacementNamed<void, bool>(
      controlModeRoute(target),
      result: true,
      arguments: ControlPageArguments(open: open),
    );
  }

  /// How long "Tap Start to drive." stays (the ring on Start shows where).
  static const startHintDuration = Duration(seconds: 2);

  /// A tap on the locked pad: says what to do first. With a robot
  /// connected, or a last robot Start can connect to, that is Start;
  /// otherwise Bluetooth (Start would only fail with the same words).
  void showStartFirstNotice() {
    // A light tap felt in the hand: "not yet".
    HapticFeedback.lightImpact();
    // Start is already on its way: nothing to point at.
    if (startInProgress) return;
    // Start also connects to the last robot by itself, so with one known
    // the next step is Start, not Bluetooth; unless Start just failed to.
    final lastRobot =
        BleConnectionCoordinator.instance.state.lastDeviceId ?? '';
    final connected = BleManager.instance.isConnected;
    if (connected || (lastRobot.isNotEmpty && !_startFailed)) {
      showGamepadTopNotice(
        context,
        message: 'Tap Start to drive.',
        style: GamepadNoticeStyle.info,
        duration: startHintDuration,
      );
      startAttention.ping();
      return;
    }
    showStartBluetoothNotice(failed: false);
  }

  /// What stands between the user and driving when no robot drives yet
  /// (`controlStartFailureMessage`). A message that sends them to the
  /// Bluetooth badge is a hint (Bluetooth look) and rings the badge; one
  /// fixed elsewhere (phone settings, robot update) is red after a failed
  /// Start, with nothing to ring.
  void showStartBluetoothNotice({required bool failed}) {
    final state = BleConnectionCoordinator.instance.state;
    final toBluetooth = controlStartFailureNeedsBluetooth(state);
    showGamepadTopNotice(
      context,
      message: controlStartFailureMessage(state),
      style: toBluetooth || !failed
          ? GamepadNoticeStyle.ble
          : GamepadNoticeStyle.error,
    );
    if (toBluetooth) bluetoothAttention.ping();
  }

  /// The toolbar's Bluetooth badge, ringed when a locked tap points at it.
  Widget withBluetoothAttention(Widget badge) => ControlAttentionRing(
    signal: bluetoothAttention,
    color: CleanPalette.accent,
    child: badge,
  );

  Widget buildToolbarStartStop() {
    return ControlAttentionRing(
      signal: startAttention,
      color: GamepadStartStopControlButton.startColor,
      child: _buildStartStop(),
    );
  }

  Widget _buildStartStop() {
    return ValueListenableBuilder<bool>(
      valueListenable: BleManager.instance.controlSuspendedListenable,
      builder: (context, suspended, _) => ControlStartStopButton(
        started: controlStarted && !suspended,
        busy: startInProgress,
        onPressed: controlStarted && !suspended
            ? stopControl
            : (canStartControl ? startControl : null),
      ),
    );
  }

  /// Listener of the BLE control suspension (app sent to the background):
  /// the robot was stopped, so the page shows Start again.
  void handleControlSuspended() {
    if (!BleManager.instance.controlSuspendedForLifecycle || !controlStarted) {
      return;
    }
    stopControlLoop();
    resetInputState();
    if (mounted) setState(() => controlStarted = false);
  }

  /// Reached by switching from Settings: open the editor or Saved layouts
  /// once the saved layout has loaded and the pad has been laid out.
  Future<void> openAfterLoad(Future<void> loaded, ControlModeOpen open) async {
    await loaded;
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) openFromSettings(open);
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  /// Opens what Settings asked for, on this page.
  void openFromSettings(ControlModeOpen? open) {
    if (leavingControlPage) return;
    switch (open) {
      case ControlModeOpen.layoutEditor:
        if (!editMode) toggleEdit();
      case ControlModeOpen.savedLayouts:
        unawaited(showPresetSheet());
      case null:
        break;
    }
  }
}
