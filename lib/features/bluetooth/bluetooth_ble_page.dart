// lib/features/bluetooth/bluetooth_ble_page.dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';

import '../../core/ble/ble_adapter_observation.dart';
import '../../core/ble/ble_connect_flow_controller.dart';
import '../../core/ble/ble_manager.dart';
import '../../core/ble/ble_connection_coordinator.dart';
import '../../core/ble/ble_presentation_state.dart';
import '../../core/ui/ambient_motion.dart';
import '../../core/ui/clean_palette.dart';
import '../../core/ui/clean_tokens.dart';
import '../../core/widgets/ble_connection_panel.dart';
import '../../core/widgets/ble_connection_status.dart';
import '../../core/widgets/ble_device_row.dart';
import '../../core/widgets/bluetooth_off_prompt.dart';
import '../../core/widgets/clean_chrome.dart';
import '../../core/widgets/clean_widgets.dart';
import '../../core/widgets/pairing_code_dialog.dart';

export '../../core/widgets/ble_connection_status.dart'
    show resolveBleConnectedDeviceName;
export '../../core/widgets/ble_device_row.dart'
    show bleScanResultName, sortBleScanResults;

@visibleForTesting
bool isCurrentBleDeviceId({
  required String candidateDeviceId,
  String? currentDeviceId,
}) => candidateDeviceId == currentDeviceId;

const double _kToolbarHeight = 64;

class BluetoothBlePage extends StatefulWidget {
  const BluetoothBlePage({
    super.key,
    this.coordinator,
    this.isBleConnected,
    this.pairingPromptLauncher = promptForBlePairingCode,
    this.enableBlePlatformBindings = true,
    this.scanOnOpen = false,
    this.popOnConnect = false,
  });

  final BleConnectionCoordinator? coordinator;
  final bool Function()? isBleConnected;
  final BlePairingPromptLauncher pairingPromptLauncher;

  /// Test seam that leaves production BLE subscriptions and initialization off.
  @visibleForTesting
  final bool enableBlePlatformBindings;

  /// Opened from "Scan devices": scan at once and do not reconnect to the
  /// last robot on its own (Home's Reconnect does that).
  final bool scanOnOpen;

  /// Go back once a robot this page connected is ready to control.
  final bool popOnConnect;

  @override
  State<BluetoothBlePage> createState() => _BluetoothBlePageState();
}

class _BluetoothBlePageState extends State<BluetoothBlePage>
    with WidgetsBindingObserver {
  bool _pairingCheckScheduled = false;

  void _schedulePairingCheck() {
    if (!mounted || _pairingCheckScheduled) return;
    _pairingCheckScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _pairingCheckScheduled = false;
      if (mounted) unawaited(_enterPairingCode(automatic: true));
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _schedulePairingCheck();
  }

  bool _scrolled = false;

  StreamSubscription<BluetoothAdapterState>? _adapterStateSub;
  bool _scanRequestedWhileBluetoothOff = false;
  bool _bluetoothOffDialogOpen = false;
  StreamSubscription<bool>? _isScanningSub;
  StreamSubscription<bool>? _connStateSub;

  static const int _scanTimeoutSeconds = 10;
  int? _bleTrafficOwner;

  bool _pairingDialogOpen = false;

  late final BleConnectFlowController _flow;
  bool get _scanning => _flow.scanning;
  bool get _connecting => _flow.connecting;
  int get _scanSecondsLeft => _flow.scanSecondsLeft;
  List<ScanResult> get _devices => _flow.devices;
  String? get _lastDeviceId => _flow.lastDeviceId;
  String? get _lastDeviceNamePersisted => _flow.lastDeviceName;
  bool get _pendingConnectLast => _flow.pendingConnectLast;

  /// Row the user tapped, so its spinner shows while connecting.
  String? get _connectingDeviceId => _flow.connectingDeviceId;
  BleControlSecurityState get _securityState => _flow.securityState;
  BleConnectionCoordinator get _bleCoordinator =>
      widget.coordinator ?? BleConnectionCoordinator.instance;
  bool get _isBleConnected =>
      widget.isBleConnected?.call() ?? BleManager.instance.isConnected;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _openedDisconnected = !_isBleConnected;
    _flow = BleConnectFlowController(
      coordinator: _bleCoordinator,
      initialSource: 'bluetooth_page_initial',
      manualSource: 'bluetooth_page_manual',
      connectSource: 'bluetooth_page',
      autoConnectTimeout: const Duration(seconds: _scanTimeoutSeconds),
      onCoordinatorState: _onCoordinatorState,
    )..addListener(_onFlowChanged);
    if (widget.enableBlePlatformBindings) {
      _bleTrafficOwner = BleManager.instance.claimTrafficMode(
        BleTrafficMode.textCommand,
        ownerName: 'bluetooth_page',
      );
      _bindConnectionGuard();
      _bindAdapterState();
      unawaited(_open());
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _flow.applyState(_bleCoordinator.state);
      });
    }
  }

  Future<void> _open() async {
    await _flow.start(connectLast: !widget.scanOnOpen);
    if (mounted && widget.scanOnOpen && !_isBleConnected) await _startScan();
  }

  /// Whether the page opened without a robot: [BluetoothBlePage.popOnConnect]
  /// only closes the page for a connection made here.
  bool _openedDisconnected = false;
  bool _poppedOnConnect = false;

  void _onFlowChanged() {
    if (!mounted) return;
    setState(() {});
    _popIfReady();
  }

  void _popIfReady() {
    if (!widget.popOnConnect || _poppedOnConnect || !_openedDisconnected) {
      return;
    }
    if (!_isBleConnected || _securityState != BleControlSecurityState.ready) {
      return;
    }
    // Not while a dialog (PIN, Forget) is on top.
    if (ModalRoute.of(context)?.isCurrent != true) return;
    _poppedOnConnect = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).maybePop();
    });
  }

  void _onCoordinatorState(BleConnectionCoordinatorState state) {
    if (!mounted) return;
    if (requiresBlePairingCode(state.securityState) && _isBleConnected) {
      _schedulePairingCheck();
    }
  }

  void _bindConnectionGuard() {
    _connStateSub = BleManager.instance.connectionStream.listen((connected) {
      if (!mounted) return;

      if (!connected) _flow.markDisconnected();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _adapterStateSub?.cancel();
    _isScanningSub?.cancel();
    _connStateSub?.cancel();
    _flow
      ..removeListener(_onFlowChanged)
      ..dispose();
    final trafficOwner = _bleTrafficOwner;
    _bleTrafficOwner = null;
    if (trafficOwner != null) {
      BleManager.instance.releaseTrafficMode(trafficOwner);
    }

    super.dispose();
  }

  Future<void> _startScan() async {
    final state = await FlutterBluePlus.adapterState.first;
    if (state != BluetoothAdapterState.on) {
      _scanRequestedWhileBluetoothOff = true;
      await _showBluetoothOffDialog();
      return;
    }
    await _bleCoordinator.startScan(
      timeout: const Duration(seconds: _scanTimeoutSeconds),
    );
  }

  void _bindAdapterState() {
    _adapterStateSub = FlutterBluePlus.adapterState.listen((adapterState) {
      BleAdapterObservationBoundary.instance.recordAlreadyObserved(
        adapterState,
      );
      if (!mounted ||
          adapterState != BluetoothAdapterState.on ||
          !_scanRequestedWhileBluetoothOff) {
        return;
      }

      _scanRequestedWhileBluetoothOff = false;
      unawaited(
        _bleCoordinator.startScan(
          timeout: const Duration(seconds: _scanTimeoutSeconds),
        ),
      );
    });
  }

  Future<void> _showBluetoothOffDialog() async {
    if (!mounted || _bluetoothOffDialogOpen) return;
    _bluetoothOffDialogOpen = true;
    try {
      final openSettings = await promptToTurnOnBluetooth(context);
      if (!openSettings) _scanRequestedWhileBluetoothOff = false;
    } finally {
      _bluetoothOffDialogOpen = false;
    }
  }

  Future<void> _stopScan() => _bleCoordinator.stopScan();

  Future<void> _disconnect() async {
    await _bleCoordinator.disconnect();
  }

  Future<void> _confirmForgetLastDevice(String name, bool connected) async {
    final confirmed = await confirmForgetBleRobot(
      context: context,
      name: name,
      connected: connected,
    );
    if (confirmed) await _bleCoordinator.forgetLastDevice();
  }

  void _connectLastDevice() => unawaited(_flow.connectLast());

  Future<void> _connect(ScanResult result) => _flow.connect(result);

  Future<void> _enterPairingCode({bool automatic = false}) async {
    if (_pairingDialogOpen || !mounted) return;
    if (ModalRoute.of(context)?.isCurrent != true ||
        (WidgetsBinding.instance.lifecycleState != null &&
            WidgetsBinding.instance.lifecycleState !=
                AppLifecycleState.resumed)) {
      return;
    }
    if (!_isBleConnected) {
      if (automatic) return;
      ScaffoldMessenger.of(context).showSnackBar(
        cleanSnackBar('Connect to your robot before entering the PIN.'),
      );
      return;
    }
    if (!requiresBlePairingCode(_securityState)) return;
    if (automatic) {
      if (!_bleCoordinator.claimAutomaticPairingPrompt(connected: true)) {
        return;
      }
    } else {
      _bleCoordinator.markPairingPromptPresented();
    }
    _pairingDialogOpen = true;
    try {
      await widget.pairingPromptLauncher(
        context: context,
        coordinator: _bleCoordinator,
      );
    } catch (error, stackTrace) {
      if (automatic) {
        _bleCoordinator.releaseAutomaticPairingPrompt();
      }
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'BLE pairing prompt',
          context: ErrorDescription(
            'while opening the BLE Connection pairing prompt',
          ),
        ),
      );
    } finally {
      _pairingDialogOpen = false;
      _schedulePairingCheck();
    }
  }

  bool _handleScroll(ScrollNotification notification) {
    if (notification.depth != 0) return false;
    final scrolled = notification.metrics.pixels > 4;
    if (scrolled != _scrolled) setState(() => _scrolled = scrolled);
    return false;
  }

  String? _resolveLastDeviceName(String? deviceId) {
    if (deviceId == null) return _lastDeviceNamePersisted;
    for (final candidate in _devices) {
      if (candidate.device.remoteId.str == deviceId) {
        final name = bleScanResultName(candidate);
        return name.isNotEmpty ? name : deviceId;
      }
    }
    return _lastDeviceNamePersisted ?? deviceId;
  }

  String _connectedName() => resolveBleConnectedDeviceName(
    currentName: BleManager.instance.currentDeviceName,
    currentId: BleManager.instance.currentDeviceId,
    lastDeviceName: _lastDeviceNamePersisted,
    unknownName: 'Unknown device',
  );

  @override
  Widget build(BuildContext context) {
    if (ModalRoute.isCurrentOf(context) == true) _schedulePairingCheck();
    final media = MediaQuery.of(context);
    final connectedDeviceId = BleManager.instance.currentDeviceId;
    final results = sortBleScanResults(
      _devices.where(
        (result) => !isCurrentBleDeviceId(
          candidateDeviceId: result.device.remoteId.str,
          currentDeviceId: connectedDeviceId,
        ),
      ),
    );

    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: CleanPalette.canvas,
      appBar: cleanAppBar(
        context: context,
        title: const CleanPageTitle('BLE Connection'),
        scrolled: _scrolled,
        showBack: Navigator.of(context).canPop(),
        toolbarHeight: _kToolbarHeight,
      ),
      body: StreamBuilder<bool>(
        stream: BleManager.instance.connectionStream,
        initialData: BleManager.instance.isConnected,
        builder: (context, snap) {
          final connected = widget.isBleConnected != null
              ? _isBleConnected
              : snap.data ?? false;
          return NotificationListener<ScrollNotification>(
            onNotification: _handleScroll,
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                CleanSpace.page,
                media.padding.top + _kToolbarHeight + 4,
                CleanSpace.page,
                CleanSpace.xxl + media.padding.bottom,
              ),
              children: [
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: CleanSpace.contentMaxWidth,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildStatusCard(connected),
                        if (_lastDeviceId != null) ...[
                          const SizedBox(height: CleanSpace.md),
                          _buildLastDeviceRow(
                            connected: connected,
                            connectedDeviceId: connectedDeviceId,
                          ),
                        ],
                        const SizedBox(height: CleanSpace.section),
                        BleRobotList(
                          results: results,
                          scanning: _scanning,
                          lastDeviceId: _lastDeviceId,
                          connectingDeviceId: _connectingDeviceId,
                          enabled: !_connecting && _connectingDeviceId == null,
                          onConnect: _connect,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Status card
  // ---------------------------------------------------------------------------

  BlePresentationState _presentation(bool connected) {
    if (connected) {
      return const BlePresentationState(BlePresentationKind.connected);
    }
    if (_connecting || _connectingDeviceId != null) {
      return const BlePresentationState(BlePresentationKind.connecting);
    }
    if (_scanning) {
      return const BlePresentationState(BlePresentationKind.scanning);
    }
    return const BlePresentationState(BlePresentationKind.notConnected);
  }

  String? get _connectingTargetName {
    final id =
        _connectingDeviceId ?? (_pendingConnectLast ? _lastDeviceId : null);
    if (id == null) return null;
    for (final result in _devices) {
      if (result.device.remoteId.str == id) return bleScanResultName(result);
    }
    return _resolveLastDeviceName(id);
  }

  Widget _buildStatusCard(bool connected) {
    final presentation = _presentation(connected);
    final connecting = !connected && presentation.isBusy && !_scanning;
    final title = connected
        ? _connectedName()
        : connecting
        ? 'Connecting…'
        : _scanning
        ? 'Scanning…'
        : 'Not connected';
    final target = _connectingTargetName;
    final hint = connecting
        ? (target != null ? 'Connecting to $target' : 'Connecting to robot')
        : _scanning
        ? 'Keep your robot close to the phone.'
        : 'Turn on your robot, then tap Scan devices.';

    return CleanCard(
      radius: CleanRadius.xl,
      padding: const EdgeInsets.all(CleanSpace.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          BleStatusSummary(
            presentation: presentation,
            title: title,
            hint: hint,
            connected: connected,
            securityState: _securityState,
            animate: AmbientMotion.enabledFor(context),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              CleanSpace.sm,
              CleanSpace.lg,
              CleanSpace.sm,
              6,
            ),
            child: BleConnectionActions(
              connected: connected,
              securityState: _securityState,
              scanning: _scanning,
              scanSecondsLeft: _scanSecondsLeft,
              connecting: connecting,
              onScan: () => unawaited(_startScan()),
              onStop: () => unawaited(_stopScan()),
              onDisconnect: () => unawaited(_disconnect()),
              onEnterPin: () => unawaited(_enterPairingCode()),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Last device
  // ---------------------------------------------------------------------------

  Widget _buildLastDeviceRow({
    required bool connected,
    required String? connectedDeviceId,
  }) {
    final lastId = _lastDeviceId!;
    final name = _resolveLastDeviceName(lastId) ?? lastId;
    final isCurrent =
        connected && (connectedDeviceId == null || connectedDeviceId == lastId);
    return BleLastRobotRow(
      name: name,
      id: lastId,
      isCurrent: isCurrent,
      busy: _pendingConnectLast || _connectingDeviceId == lastId,
      canConnect: !_connecting && !_scanning && _connectingDeviceId == null,
      onConnect: _connectLastDevice,
      onForget: () => unawaited(_confirmForgetLastDevice(name, isCurrent)),
    );
  }
}
