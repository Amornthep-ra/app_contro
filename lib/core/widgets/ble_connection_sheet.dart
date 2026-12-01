// lib/core/widgets/ble_connection_sheet.dart
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';

import '../ble/ble_connect_flow_controller.dart';
import '../ble/ble_connection_coordinator.dart';
import '../ble/ble_manager.dart';
import '../ble/ble_presentation_state.dart';
import '../ui/ambient_motion.dart';
import '../ui/clean_palette.dart';
import '../ui/clean_tokens.dart';
import 'ble_connection_panel.dart';
import 'ble_connection_status.dart';
import 'ble_device_row.dart';
import 'bluetooth_off_prompt.dart';
import 'clean_chrome.dart';
import 'clean_widgets.dart';

/// What the sheet header shows.
///
/// Follows the toolbar badge ([badge]) so both always agree. The sheet's own
/// scan/connect state only fills in while the badge is idle ("Not
/// connected", "Checking…") or still says "Scanning…" after a scan ended.
@visibleForTesting
BlePresentationState resolveBleSheetPresentation({
  required BlePresentationState badge,
  required bool connected,
  required bool connecting,
  required bool scanning,
}) {
  if (connected) {
    return const BlePresentationState(BlePresentationKind.connected);
  }
  final badgeIdle = switch (badge.kind) {
    BlePresentationKind.notConnected ||
    BlePresentationKind.checking ||
    BlePresentationKind.scanning ||
    // The badge can lag a disconnect by a frame.
    BlePresentationKind.connected => true,
    _ => false,
  };
  if (!badgeIdle) return badge;
  if (connecting) {
    return const BlePresentationState(BlePresentationKind.connecting);
  }
  if (scanning) {
    return const BlePresentationState(BlePresentationKind.scanning);
  }
  if (badge.kind == BlePresentationKind.checking) return badge;
  return const BlePresentationState(BlePresentationKind.notConnected);
}

/// Hint under the sheet title while not connected.
String _bleSheetHint(BlePresentationKind kind) => switch (kind) {
  BlePresentationKind.scanning => 'Keep your robot close to the phone.',
  BlePresentationKind.connecting => 'Connecting to your robot…',
  BlePresentationKind.reconnecting => 'Trying to connect again…',
  BlePresentationKind.bluetoothOff => 'Turn on Bluetooth to find your robot.',
  BlePresentationKind.permissionNeeded =>
    'Allow Bluetooth for this app in Settings.',
  BlePresentationKind.unavailable =>
    'This phone does not support Bluetooth LE.',
  BlePresentationKind.reconnectFailed => "Can't find your robot. Is it on?",
  BlePresentationKind.checking ||
  BlePresentationKind.turningOn ||
  BlePresentationKind.turningOff ||
  BlePresentationKind.disconnecting => 'One moment…',
  BlePresentationKind.notConnected ||
  BlePresentationKind.connected => 'Turn on your robot, then scan.',
};

class _BleEntry {
  final ScanResult result;
  final DateTime lastSeen;

  const _BleEntry(this.result, this.lastSeen);

  _BleEntry copyWith({ScanResult? result, DateTime? lastSeen}) {
    return _BleEntry(result ?? this.result, lastSeen ?? this.lastSeen);
  }
}

class BleConnectionSheet extends StatefulWidget {
  const BleConnectionSheet({
    super.key,
    required this.onPairingRequested,
    required this.coordinator,
    required this.isBleConnected,
    required this.enableBlePlatformBindings,
    this.presentationState,
    this.pairingPromptEnabled = true,
    this.adapterStates,
  });

  final Future<void> Function(bool automatic) onPairingRequested;
  final BleConnectionCoordinator coordinator;
  final bool Function() isBleConnected;
  final bool enableBlePlatformBindings;

  /// The toolbar badge's state, so the sheet header says the same thing.
  final ValueListenable<BlePresentationState>? presentationState;

  /// False where the page shows no pairing prompt (Joystick's editor):
  /// the sheet then stays open instead of closing for one, so Disconnect
  /// and Forget stay reachable.
  final bool pairingPromptEnabled;

  /// Replaces FlutterBluePlus.adapterState in tests.
  @visibleForTesting
  final Stream<BluetoothAdapterState> Function()? adapterStates;

  @override
  State<BleConnectionSheet> createState() => _BleConnectionSheetState();
}

class _BleConnectionSheetState extends State<BleConnectionSheet> {
  Timer? _cleanupTimer;

  /// Set after Open settings from the Bluetooth-off prompt: scans once
  /// Bluetooth is on, like the Bluetooth page.
  StreamSubscription<BluetoothAdapterState>? _scanWhenOnSub;
  bool _bluetoothOffPromptOpen = false;
  final Map<String, _BleEntry> _deviceMap = {};
  bool _pairingRequestPending = false;
  BleConnectionCoordinator get _bleCoordinator => widget.coordinator;

  late final BleConnectFlowController _flow;
  bool get _scanning => _flow.scanning;
  bool get _connecting => _flow.connecting;
  int get _scanSecondsLeft => _flow.scanSecondsLeft;
  String? get _lastDeviceId => _flow.lastDeviceId;
  String? get _lastDeviceName => _flow.lastDeviceName;
  bool get _pendingConnectLast => _flow.pendingConnectLast;

  /// Row the user tapped (or the last device for `Connect <name>`), so only
  /// that one shows a spinner while connecting.
  String? get _connectingDeviceId => _flow.connectingDeviceId;
  BleControlSecurityState get _securityState => _flow.securityState;
  final ScrollController _scrollController = ScrollController();
  bool _showDiagnostics = false;
  bool _diagnosticsCopied = false;
  Timer? _copiedTimer;

  @override
  void initState() {
    super.initState();
    _flow = BleConnectFlowController(
      coordinator: _bleCoordinator,
      initialSource: 'connection_badge_initial',
      manualSource: 'connection_badge_manual',
      connectSource: 'connection_status_badge',
      onCoordinatorState: _onCoordinatorState,
    )..addListener(_onFlowChanged);
    if (widget.enableBlePlatformBindings) {
      unawaited(_flow.start());
      _cleanupTimer = Timer.periodic(
        const Duration(seconds: 2),
        (_) => _pruneOldDevices(),
      );
      _startScan();
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _flow.applyState(_bleCoordinator.state);
      });
    }
  }

  void _onFlowChanged() {
    if (mounted) setState(() {});
  }

  void _onCoordinatorState(BleConnectionCoordinatorState state) {
    if (!mounted) return;
    setState(() {
      _deviceMap
        ..clear()
        ..addEntries(
          state.devices.map(
            (result) => MapEntry(
              result.device.remoteId.str,
              _BleEntry(result, DateTime.now()),
            ),
          ),
        );
    });
    if (widget.pairingPromptEnabled &&
        !_pairingRequestPending &&
        !_bleCoordinator.pairingPromptPresentedForConnection &&
        requiresBlePairingCode(state.securityState) &&
        widget.isBleConnected()) {
      unawaited(_requestPairingCode(automatic: true));
    }
  }

  Future<void> _requestPairingCode({required bool automatic}) async {
    if (!mounted || _pairingRequestPending) return;
    if (!widget.isBleConnected() || !requiresBlePairingCode(_securityState)) {
      return;
    }
    _pairingRequestPending = true;
    final sheetRoute = ModalRoute.of(context);
    final navigator = Navigator.of(context);
    final request = widget.onPairingRequested(automatic);
    // Already closing (swiped down, its exit animation running): the
    // route is no longer in the stack, so popping to it would close the
    // pages under it. The badge prompts once the sheet has closed.
    if (sheetRoute == null || !sheetRoute.isActive) {
      await request;
      return;
    }
    // Close this sheet, also when a dialog (such as Forget?) is open over
    // it: a plain pop would close only the dialog and leave the sheet
    // waiting for a request it already made.
    if (!sheetRoute.isCurrent) {
      navigator.popUntil((route) => route == sheetRoute);
    }
    navigator.pop();
    await request;
  }

  @override
  void dispose() {
    _flow
      ..removeListener(_onFlowChanged)
      ..dispose();
    _cleanupTimer?.cancel();
    _scanWhenOnSub?.cancel();
    _copiedTimer?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  void _pruneOldDevices() {
    if (!_scanning) return;
    final now = DateTime.now();
    _deviceMap.removeWhere(
      (_, entry) =>
          now.difference(entry.lastSeen) > const Duration(seconds: 20),
    );
    if (mounted) setState(() {});
  }

  Future<void> _confirmForgetLastDevice() async {
    final id = _lastDeviceId;
    if (id == null) return;
    final name = _deviceName(id) ?? id;
    final connectedToIt = _flow.isConnectedTo(
      id,
      connected: widget.isBleConnected(),
    );
    final confirmed = await confirmForgetBleRobot(
      context: context,
      name: name,
      connected: connectedToIt,
    );
    if (confirmed) await _bleCoordinator.forgetLastDevice();
  }

  void _toggleDiagnostics() {
    setState(() => _showDiagnostics = !_showDiagnostics);
    // The panel opens at the top of the list: bring it into view.
    if (_showDiagnostics && _scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
  }

  Future<void> _startScan() => _bleCoordinator.startScan();

  /// The Scan button: with Bluetooth off, asks to turn it on (as the
  /// Bluetooth page does) instead of a scan that cannot run.
  Future<void> _onScanPressed() async {
    final adapterStates =
        widget.adapterStates ?? () => FlutterBluePlus.adapterState;
    final adapter = await adapterStates().first;
    if (!mounted) return;
    if (adapter == BluetoothAdapterState.on) {
      await _startScan();
      return;
    }
    if (_bluetoothOffPromptOpen) return;
    _bluetoothOffPromptOpen = true;
    final bool openedSettings;
    try {
      openedSettings = await promptToTurnOnBluetooth(context);
    } finally {
      _bluetoothOffPromptOpen = false;
    }
    if (!openedSettings || !mounted) return;
    await _scanWhenOnSub?.cancel();
    _scanWhenOnSub = adapterStates()
        .where((state) => state == BluetoothAdapterState.on)
        .take(1)
        .listen((_) {
          _scanWhenOnSub = null;
          if (mounted) unawaited(_startScan());
        });
  }

  Future<void> _stopScan() => _bleCoordinator.stopScan();

  Future<void> _disconnect() => _bleCoordinator.disconnect();

  Future<void> _openPairingCode() => _requestPairingCode(automatic: false);

  Future<void> _connect(ScanResult result) => _flow.connect(result);

  Future<void> _connectLast() => _flow.connectLast();

  String _diagnosticAge(Duration? age) {
    if (age == null) return '-';
    if (age.inSeconds < 1) return '${age.inMilliseconds} ms';
    if (age.inMinutes < 1) return '${age.inSeconds} s';
    return '${age.inMinutes} min';
  }

  Future<void> _copyDiagnostics(BleDiagnosticsSnapshot diagnostics) async {
    await Clipboard.setData(
      ClipboardData(text: formatBleDiagnostics(diagnostics)),
    );
    if (!mounted) return;
    // A snack bar would sit behind this sheet's barrier: confirm on the
    // button instead.
    setState(() => _diagnosticsCopied = true);
    _copiedTimer?.cancel();
    _copiedTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _diagnosticsCopied = false);
    });
  }

  Widget _buildDiagnosticsPanel(BleDiagnosticsSnapshot diagnostics) {
    final write = diagnostics.writeCharacteristic;
    final read = diagnostics.readCharacteristic;
    final rows = <(String, String)>[
      ('Status', diagnostics.connectionStatus.name),
      ('Device', diagnostics.deviceName ?? diagnostics.deviceId ?? '-'),
      ('Device ID', diagnostics.deviceId ?? '-'),
      (
        'Mode / owner',
        '${diagnostics.trafficMode.name} / ${diagnostics.trafficOwnerName}',
      ),
      (
        'MTU / payload',
        '${diagnostics.mtu?.toString() ?? '-'} / ${diagnostics.payloadSize}',
      ),
      (
        'Write characteristic',
        write == null ? '-' : '${write.uuid} (${write.propertySummary})',
      ),
      (
        'Receive characteristic',
        read == null ? '-' : '${read.uuid} (${read.propertySummary})',
      ),
      ('Notification', diagnostics.notificationMode.name),
      ('Last TX', _diagnosticAge(diagnostics.lastTxAge)),
      ('Last RX', _diagnosticAge(diagnostics.lastRxAge)),
      ('Reconnect attempts', diagnostics.reconnectAttempt.toString()),
      ('Auto-connect target', diagnostics.autoConnectTargetId ?? '-'),
      ('Auto-connect age', _diagnosticAge(diagnostics.autoConnectOperationAge)),
      ('Last auto-connect', diagnostics.lastAutoConnectOutcome ?? '-'),
      ('Last failure', diagnostics.lastFailureReason ?? '-'),
      ('Last failure age', _diagnosticAge(diagnostics.lastFailureAge)),
      ('Last disconnect', diagnostics.lastDisconnectReason?.name ?? '-'),
      ('Last disconnect age', _diagnosticAge(diagnostics.lastDisconnectAge)),
      (
        'Last scan permission',
        diagnostics.lastScanPermissionResult?.name ?? '-',
      ),
    ];

    return Container(
      key: const ValueKey('ble-sheet-diagnostics'),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(16, 4, 4, 12),
      decoration: BoxDecoration(
        color: CleanPalette.canvas,
        borderRadius: BorderRadius.circular(CleanRadius.md),
        border: Border.all(color: CleanPalette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'BLE diagnostics',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: CleanPalette.ink,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              CleanTextButton(
                label: _diagnosticsCopied ? 'Copied' : 'Copy',
                icon: _diagnosticsCopied
                    ? Icons.check_rounded
                    : Icons.copy_rounded,
                onPressed: () => _copyDiagnostics(diagnostics),
              ),
            ],
          ),
          for (final (label, value) in rows)
            Padding(
              padding: const EdgeInsets.only(top: 6, right: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 132,
                    child: Text(
                      label,
                      style: const TextStyle(
                        color: CleanPalette.inkSoft,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Expanded(
                    child: SelectableText(
                      value,
                      style: const TextStyle(
                        color: CleanPalette.ink,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  BlePresentationState _presentation(
    BlePresentationState badge,
    bool connected,
  ) => resolveBleSheetPresentation(
    badge: badge,
    connected: connected,
    connecting: _connecting,
    scanning: _scanning,
  );

  /// Display name for a device id: from the scan list, else the remembered
  /// last-device name.
  String? _deviceName(String? id) {
    if (id == null) return null;
    final entry = _deviceMap[id];
    if (entry != null) return bleScanResultName(entry.result);
    return id == _lastDeviceId ? _lastDeviceName : null;
  }

  String _connectedName() => resolveBleConnectedDeviceName(
    currentName: BleManager.instance.currentDeviceName,
    currentId: BleManager.instance.currentDeviceId,
    lastDeviceName: _lastDeviceName,
    unknownName: 'Unknown device',
  );

  Widget _buildHeader(BlePresentationState presentation, bool connected) {
    final title = connected ? _connectedName() : presentation.label;
    final target = _deviceName(
      _connectingDeviceId ?? (_pendingConnectLast ? _lastDeviceId : null),
    );
    final hint =
        presentation.kind == BlePresentationKind.connecting && target != null
        ? 'Connecting to $target'
        : _bleSheetHint(presentation.kind);
    final status = BleStatusSummary(
      presentation: presentation,
      title: title,
      hint: hint,
      connected: connected,
      securityState: _securityState,
      animate: AmbientMotion.enabledFor(context),
      compact: true,
    );
    final actions = BleConnectionActions(
      connected: connected,
      securityState: _securityState,
      scanning: _scanning,
      scanSecondsLeft: _scanSecondsLeft,
      connecting: _connecting || _connectingDeviceId != null,
      height: CleanSpace.minTap,
      onScan: () => unawaited(_onScanPressed()),
      onStop: () => unawaited(_stopScan()),
      onDisconnect: () => unawaited(_disconnect()),
      onEnterPin: widget.pairingPromptEnabled
          ? () => unawaited(_openPairingCode())
          : null,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        // Actions sit beside the status when there is room (landscape) and
        // move under it on narrow sheets or with large text.
        final scale = MediaQuery.textScalerOf(context).scale(1);
        final wide = constraints.maxWidth >= 560 * scale;
        if (wide) {
          return Row(
            children: [
              Expanded(child: status),
              const SizedBox(width: CleanSpace.md),
              SizedBox(width: 300, child: actions),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            status,
            const SizedBox(height: CleanSpace.md),
            actions,
          ],
        );
      },
    );
  }

  Widget? _buildLastRobot(bool connected) {
    final id = _lastDeviceId;
    if (id == null) return null;
    final isCurrent = _flow.isConnectedTo(id, connected: connected);
    return BleLastRobotRow(
      name: _deviceName(id) ?? id,
      id: id,
      isCurrent: isCurrent,
      busy: _connectingDeviceId == id,
      canConnect:
          !_scanning &&
          !_connecting &&
          !_pendingConnectLast &&
          _connectingDeviceId == null,
      onConnect: () => unawaited(_connectLast()),
      onForget: () => unawaited(_confirmForgetLastDevice()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final connected = widget.isBleConnected();
    final devices = sortBleScanResults(_deviceMap.values.map((e) => e.result));
    final media = MediaQuery.of(context);
    final landscape = media.size.width > media.size.height;
    // The header and footer stay put and only the middle scrolls, so Close
    // is always visible. Landscape screens are short: use most of them.
    final maxHeight = math.max(
      0.0,
      math.min(
        media.size.height * (landscape ? 0.85 : 0.6),
        media.size.height - media.padding.vertical - 48,
      ),
    );

    final presentationState = widget.presentationState;
    final header = presentationState == null
        ? _buildHeader(
            _presentation(
              const BlePresentationState(BlePresentationKind.notConnected),
              connected,
            ),
            connected,
          )
        : ValueListenableBuilder<BlePresentationState>(
            valueListenable: presentationState,
            builder: (context, badge, _) =>
                _buildHeader(_presentation(badge, connected), connected),
          );

    final lastRobot = _buildLastRobot(connected);
    final body = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Diagnostics are for troubleshooting: closed until asked for, and
        // shown first when opened so they appear right under the header.
        if (_showDiagnostics)
          StreamBuilder<BleDiagnosticsSnapshot>(
            stream: BleManager.instance.diagnosticsStream,
            initialData: BleManager.instance.diagnostics,
            builder: (context, snapshot) => _buildDiagnosticsPanel(
              snapshot.data ?? BleManager.instance.diagnostics,
            ),
          ),
        // The robots nearby come first: landscape sheets are short, and
        // the last robot also shows in the list ("Last used") when in
        // range.
        if (!connected)
          BleRobotList(
            results: devices,
            scanning: _scanning,
            lastDeviceId: _lastDeviceId,
            connectingDeviceId: _connectingDeviceId,
            enabled: !_connecting && _connectingDeviceId == null,
            onConnect: (result) => unawaited(_connect(result)),
          ),
        if (lastRobot != null) ...[
          if (!connected) const SizedBox(height: CleanSpace.lg),
          lastRobot,
        ],
        const SizedBox(height: CleanSpace.md),
      ],
    );

    final footer = Row(
      children: [
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: CleanTextButton(
              label: _showDiagnostics ? 'Hide diagnostics' : 'Diagnostics',
              icon: _showDiagnostics
                  ? Icons.expand_less_rounded
                  : Icons.monitor_heart_outlined,
              tone: CleanPalette.inkSoft,
              onPressed: _toggleDiagnostics,
            ),
          ),
        ),
        const SizedBox(width: CleanSpace.sm),
        CleanSecondaryButton(
          label: 'Close',
          icon: Icons.close_rounded,
          height: CleanSpace.minTap,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );

    return CleanSheetFrame(
      maxHeight: maxHeight,
      scrollController: _scrollController,
      header: header,
      body: body,
      footer: footer,
    );
  }
}
