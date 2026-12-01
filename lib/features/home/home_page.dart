// lib/features/home/home_page.dart
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/ble/ble_connection_coordinator.dart';
import '../../core/ble/ble_manager.dart';
import '../../core/ble/ble_presentation_state.dart';
import '../../core/ui/ambient_motion.dart';
import '../../core/ui/clean_palette.dart';
import '../../core/ui/clean_tokens.dart';
import '../../core/ui/control_mode.dart';
import '../../core/ui/control_mode_preference.dart';
import '../../core/routes/app_routes.dart';
import '../../core/utils/orientation_utils.dart';
import '../../core/widgets/ble_connection_status.dart';
import '../../core/widgets/ble_robot_status.dart';
import '../../core/widgets/clean_chrome.dart';
import '../../core/widgets/clean_widgets.dart';
import '../../core/widgets/pairing_code_dialog.dart';
import '../../core/widgets/robot_scan_illustration.dart';
import '../../core/widgets/signal_bars.dart';
import '../bluetooth/bluetooth_ble_page.dart';
import '../gamepad/gamepad_page.dart';
import '../joystick/joystick/presentation/joystick.dart';
import '../linesonic/linesonic_page.dart';

const double _kToolbarHeight = 68;
const double _kPagePadding = CleanSpace.page;
const double _kContentMaxWidth = CleanSpace.contentMaxWidth;
const double _kSectionGap = CleanSpace.section;

class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    this.blePageBuilder,
    this.blePresentationState,
    this.animateBackground,
    this.readRssi,
    this.rssiPollInterval = const Duration(seconds: 3),
    this.pairingPromptLauncher = promptForBlePairingCode,
  });

  /// Opens the pairing code dialog (a test seam).
  final BlePairingPromptLauncher pairingPromptLauncher;

  final WidgetBuilder? blePageBuilder;
  final ValueListenable<BlePresentationState>? blePresentationState;

  /// Decorative motion (the entrance and the status orb). Null follows
  /// [AmbientMotion.enabledByDefault].
  final bool? animateBackground;

  /// Test seam: replaces [BleManager.readRssi].
  final Future<int?> Function()? readRssi;

  /// How often the connected line refreshes its signal while Home shows.
  final Duration rssiPollInterval;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage>
    with SingleTickerProviderStateMixin, RouteAware {
  ModalRoute<void>? _observedRoute;
  StreamSubscription<bool>? _connSub;
  StreamSubscription<BleConnectionCoordinatorState>? _coordinatorSub;
  Timer? _rssiTimer;

  /// Bumped whenever polling starts or stops, so a read still in flight
  /// from an earlier run is dropped.
  int _rssiGeneration = 0;
  late final AppLifecycleListener _lifecycle;
  bool _appResumed = true;
  bool _coveredByRoute = false;
  Future<PackageInfo>? _infoFuture;
  late ValueListenable<BlePresentationState> _blePresentationState;
  BlePresentationStateController? _ownedBlePresentationState;
  late final AnimationController _entrance;
  late final List<CurvedAnimation> _reveals;
  bool _entranceStarted = false;

  bool _openingPage = false;
  bool _scrolled = false;
  int? _rssi;
  String? _lastDeviceId;
  String? _lastDeviceName;

  /// Whether the connected board can be controlled yet (pair code, check).
  BleControlSecurityState _securityState = BleControlSecurityState.disconnected;
  bool _pairingDialogOpen = false;

  static final _guideUri = Uri.parse(
    'https://github.com/Amornthep-ra/PB-BLE-Example-All.git',
  );
  static final _tutorialVideoUri = Uri.parse('https://youtu.be/DPofZ1vu0lo');
  static final _facebookPageUri = Uri.parse(
    'https://www.facebook.com/PrinceBotAndElectronics',
  );
  static final _arduinoLibraryUri = Uri.parse(
    'https://github.com/Amornthep-ra/PB-BLE-And-Line-Follower.git',
  );

  @override
  void initState() {
    super.initState();
    unawaited(OrientationUtils.request(AppOrientation.portrait));
    _infoFuture = PackageInfo.fromPlatform();
    _entrance = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _reveals = List<CurvedAnimation>.generate(4, (index) {
      final start = index * 0.12;
      return CurvedAnimation(
        parent: _entrance,
        curve: Interval(start, start + 0.6, curve: Curves.easeOutCubic),
      );
    });
    final lifecycleState = WidgetsBinding.instance.lifecycleState;
    _appResumed =
        lifecycleState == null || lifecycleState == AppLifecycleState.resumed;
    _lifecycle = AppLifecycleListener(
      onStateChange: (state) {
        _appResumed = state == AppLifecycleState.resumed;
        _syncRssiPolling();
      },
    );
    _bindBlePresentationState();
    _bindLastDevice();
    _bindConnection();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route != _observedRoute) {
      appRouteObserver.unsubscribe(this);
      _observedRoute = route;
      if (route != null) appRouteObserver.subscribe(this, route);
    }
    if (_entranceStarted) return;
    _entranceStarted = true;
    if (_motionEnabled) {
      _entrance.forward();
    } else {
      _entrance.value = 1;
    }
  }

  /// Home is portrait whenever it is back on top. Covers control pages that
  /// replaced themselves when Settings switched modes: their push future
  /// completed early, so [_openLastControl] could not restore portrait.
  @override
  void didPopNext() {
    unawaited(OrientationUtils.request(AppOrientation.portrait));
    _coveredByRoute = false;
    _syncRssiPolling();
  }

  /// A page or sheet now covers Home: stop reading RSSI, so it never
  /// competes with control writes on the one BLE link.
  @override
  void didPushNext() {
    _coveredByRoute = true;
    _syncRssiPolling();
  }

  @override
  void dispose() {
    appRouteObserver.unsubscribe(this);
    _connSub?.cancel();
    _coordinatorSub?.cancel();
    _lifecycle.dispose();
    _rssiTimer?.cancel();
    _rssiGeneration++;
    _blePresentationState.removeListener(_onBlePresentationChanged);
    _ownedBlePresentationState?.dispose();
    for (final reveal in _reveals) {
      reveal.dispose();
    }
    _entrance.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(HomePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.blePresentationState != widget.blePresentationState) {
      _blePresentationState.removeListener(_onBlePresentationChanged);
      _ownedBlePresentationState?.dispose();
      _bindBlePresentationState();
    }
  }

  bool get _motionEnabled =>
      (widget.animateBackground ?? AmbientMotion.enabledByDefault) &&
      !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);

  void _bindBlePresentationState() {
    _ownedBlePresentationState = widget.blePresentationState == null
        ? BlePresentationStateController.production()
        : null;
    _blePresentationState =
        widget.blePresentationState ?? _ownedBlePresentationState!;
    _blePresentationState.addListener(_onBlePresentationChanged);
  }

  void _onBlePresentationChanged() {
    if (mounted) setState(() {});
  }

  void _bindConnection() {
    _connSub = BleManager.instance.connectionStream.listen((connected) {
      if (!mounted) return;
      _syncRssiPolling();
    });
    _syncRssiPolling();
  }

  /// The last device comes from the coordinator, which saves it on
  /// connect and clears it on Forget, from any page.
  void _bindLastDevice() {
    final coordinator = BleConnectionCoordinator.instance;
    _lastDeviceId = coordinator.state.lastDeviceId;
    _lastDeviceName = coordinator.state.lastDeviceName;
    _securityState = coordinator.state.securityState;
    _coordinatorSub = coordinator.stream.listen((state) {
      if (mounted) _applyCoordinatorState(state);
    });
    unawaited(coordinator.loadSavedDevice());
  }

  void _applyCoordinatorState(BleConnectionCoordinatorState state) {
    if (state.lastDeviceId == _lastDeviceId &&
        state.lastDeviceName == _lastDeviceName &&
        state.securityState == _securityState) {
      return;
    }
    setState(() {
      _lastDeviceId = state.lastDeviceId;
      _lastDeviceName = state.lastDeviceName;
      _securityState = state.securityState;
    });
  }

  /// Ready to control, or a board without the secure protocol.
  bool get _controlUnlocked =>
      _securityState == BleControlSecurityState.ready ||
      _securityState == BleControlSecurityState.disconnected;

  Future<void> _enterPairCode() async {
    if (_pairingDialogOpen) return;
    _pairingDialogOpen = true;
    try {
      await widget.pairingPromptLauncher(context: context);
    } finally {
      _pairingDialogOpen = false;
      // Also when the dialog was removed without a pop.
      if (mounted && ModalRoute.of(context)?.isCurrent == true) {
        _coveredByRoute = false;
        _syncRssiPolling();
      }
    }
  }

  /// Reads RSSI only while connected, with Home on top and the app in the
  /// foreground. The last value stays on screen while Home is covered; it
  /// is cleared on disconnect.
  void _syncRssiPolling() {
    final connected = BleManager.instance.isConnected;
    final shouldPoll = connected && !_coveredByRoute && _appResumed;
    if (shouldPoll) {
      if (_rssiTimer == null) _startRssiPolling();
    } else {
      _stopRssiPolling(clear: !connected);
    }
  }

  void _startRssiPolling() {
    _rssiTimer?.cancel();
    final generation = ++_rssiGeneration;
    unawaited(_pollRssi(generation));
    _rssiTimer = Timer.periodic(widget.rssiPollInterval, (_) {
      unawaited(_pollRssi(generation));
    });
  }

  void _stopRssiPolling({required bool clear}) {
    if (_rssiTimer != null) {
      _rssiTimer!.cancel();
      _rssiTimer = null;
      _rssiGeneration++;
    }
    if (!clear || _rssi == null || !mounted) return;
    setState(() => _rssi = null);
  }

  Future<void> _pollRssi(int generation) async {
    final value = await (widget.readRssi ?? BleManager.instance.readRssi)();
    if (!mounted || generation != _rssiGeneration) return;
    setState(() => _rssi = value);
  }

  /// Scan devices opens the Bluetooth page scanning, and it comes back here
  /// once the robot is ready; Manage connection opens it as it is.
  Future<void> _openBlePage({bool scan = false}) async {
    // Same guard as the tiles: a second tap must not push a second page.
    if (_openingPage) return;
    setState(() => _openingPage = true);
    try {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder:
              widget.blePageBuilder ??
              (_) => BluetoothBlePage(scanOnOpen: scan, popOnConnect: scan),
        ),
      );
    } finally {
      await OrientationUtils.request(AppOrientation.portrait);
      if (mounted) setState(() => _openingPage = false);
    }
  }

  Future<void> _openPage(Widget page) async {
    if (_openingPage) return;
    setState(() => _openingPage = true);
    try {
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
    } finally {
      await OrientationUtils.request(AppOrientation.portrait);
      if (mounted) {
        setState(() => _openingPage = false);
      }
    }
  }

  Future<void> _openLastControl() async {
    if (_openingPage) return;
    setState(() => _openingPage = true);
    var modeSwitched = false;
    try {
      final mode = await ControlModePreference.load();
      if (!mounted) return;
      final page = switch (mode) {
        ControlMode.fourButton => const GamepadPage(
          variant: GamepadVariant.four,
        ),
        ControlMode.eightButton => const GamepadPage(
          variant: GamepadVariant.eight,
        ),
        ControlMode.joystick => const JoystickPage(),
      };
      modeSwitched =
          await Navigator.of(
            context,
          ).push<bool>(MaterialPageRoute(builder: (_) => page)) ??
          false;
    } finally {
      if (!modeSwitched) {
        await OrientationUtils.request(AppOrientation.portrait);
      }
      if (mounted) {
        setState(() => _openingPage = false);
      }
    }
  }

  Future<void> _connectLastDevice() async {
    if (!_hasLastDevice) return;
    _showSnack('Reconnecting to ${_lastDeviceLabel ?? 'the last device'}…');
    await BleConnectionCoordinator.instance.autoConnectLastDevice(
      timeout: const Duration(seconds: 8),
      source: 'home_reconnect',
      userInitiated: true,
    );
  }

  Future<void> _openExternal(Uri uri, String failureMessage) async {
    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!opened) _showSnack(failureMessage);
    } catch (_) {
      _showSnack(failureMessage);
    }
  }

  void _showSnack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(cleanSnackBar(msg));
  }

  bool get _hasLastDevice => _lastDeviceId != null && _lastDeviceId!.isNotEmpty;

  String? get _lastDeviceLabel {
    final name = _lastDeviceName;
    if (name != null && name.isNotEmpty) return name;
    return _hasLastDevice ? _lastDeviceId : null;
  }

  String _connectedName() {
    final name = BleManager.instance.currentDeviceName;
    if (name != null && name.isNotEmpty) return name;
    final id = BleManager.instance.currentDeviceId;
    if (id != null && id.isNotEmpty) return id;
    return _lastDeviceLabel ?? 'Unknown device';
  }

  bool _handleScroll(ScrollNotification notification) {
    if (notification.depth != 0) return false;
    final scrolled = notification.metrics.pixels > 4;
    if (scrolled != _scrolled) setState(() => _scrolled = scrolled);
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final topInset = media.padding.top + _kToolbarHeight + 2;
    final presentation = _blePresentationState.value;

    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: CleanPalette.canvas,
      appBar: AppBar(
        toolbarHeight: _kToolbarHeight,
        title: const PbBrandHeader(),
        centerTitle: false,
        titleSpacing: _kPagePadding,
        automaticallyImplyLeading: false,
        actions: [
          BleStatusPill(presentation: presentation),
          const SizedBox(width: _kPagePadding),
        ],
        elevation: 0,
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        flexibleSpace: CleanBarBackground(visible: _scrolled),
        systemOverlayStyle: Theme.of(context).brightness == Brightness.dark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
      ),
      body: ColoredBox(
        color: CleanPalette.canvas,
        child: NotificationListener<ScrollNotification>(
          onNotification: _handleScroll,
          child: CustomScrollView(
            slivers: [
              SliverPadding(
                padding: EdgeInsets.fromLTRB(
                  _kPagePadding,
                  topInset,
                  _kPagePadding,
                  12 + media.padding.bottom,
                ),
                sliver: SliverToBoxAdapter(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: _kContentMaxWidth,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _Reveal(
                            animation: _reveals[0],
                            child: _buildConnectionCard(presentation),
                          ),
                          const SizedBox(height: _kSectionGap),
                          _Reveal(
                            animation: _reveals[1],
                            child: _buildControlModes(),
                          ),
                          const SizedBox(height: _kSectionGap),
                          _Reveal(
                            animation: _reveals[2],
                            child: _buildResources(),
                          ),
                          const SizedBox(height: 14),
                          _Reveal(
                            animation: _reveals[3],
                            child: _buildVersionInfo(),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Connection card
  // ---------------------------------------------------------------------------

  String? _connectionHint(BlePresentationState presentation) {
    final last = _lastDeviceLabel;
    return switch (presentation.kind) {
      BlePresentationKind.notConnected =>
        last != null
            ? 'Last robot: $last'
            : 'Turn on your robot, then tap Scan devices.',
      BlePresentationKind.bluetoothOff =>
        'Turn on Bluetooth to find your robot.',
      BlePresentationKind.permissionNeeded => 'Allow Bluetooth to continue.',
      BlePresentationKind.unavailable =>
        'This phone does not support Bluetooth LE.',
      BlePresentationKind.reconnectFailed =>
        last != null
            ? "Can't find $last. Is it on?"
            : "Can't find your robot. Is it on?",
      BlePresentationKind.scanning => 'Keep your robot close to the phone.',
      BlePresentationKind.connecting ||
      BlePresentationKind.reconnecting => last,
      _ => null,
    };
  }

  Widget _buildConnectionCard(BlePresentationState presentation) {
    final connected = presentation.isConnected;
    final failure = presentation.tone == BlePresentationTone.failure;
    final name = connected ? _connectedName() : null;
    final hint = connected ? null : _connectionHint(presentation);
    final canReconnect =
        !connected &&
        _hasLastDevice &&
        (presentation.kind == BlePresentationKind.notConnected ||
            presentation.kind == BlePresentationKind.reconnectFailed);

    final status = Semantics(
      container: true,
      liveRegion: true,
      label: connected
          ? [
              '${presentation.semanticLabel}, $name',
              if (!_controlUnlocked) bleSecurityLineStyle(_securityState).$1,
            ].join(', ')
          : presentation.semanticLabel,
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            connected ? name! : presentation.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: CleanText.display.copyWith(
              color: failure ? CleanPalette.danger : CleanPalette.ink,
            ),
          ),
          if (connected) ...[
            const SizedBox(height: 6),
            // Linked is not the same as usable: say when the board still
            // needs its PIN or is being checked.
            if (_controlUnlocked)
              BleConnectedLine(rssi: _rssi)
            else
              Row(
                children: [
                  Flexible(child: BleSecurityLine(state: _securityState)),
                  const SizedBox(width: 8),
                  SignalBars(rssi: _rssi),
                ],
              ),
          ] else if (hint != null) ...[
            const SizedBox(height: 4),
            Text(
              hint,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: CleanText.body,
            ),
          ],
        ],
      ),
    );

    final scan = CleanPrimaryButton(
      label: 'Scan devices',
      icon: Icons.bluetooth_searching_rounded,
      onPressed: _openingPage ? null : () => _openBlePage(scan: true),
    );

    return CleanCard(
      radius: CleanRadius.xl,
      padding: const EdgeInsets.all(CleanSpace.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          RobotScanIllustration(
            mood: robotScanMoodFor(presentation.kind),
            animate: _motionEnabled,
            height: 132,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 14, 8, 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (connected)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: status),
                      const SizedBox(width: 8),
                      CleanIconButton(
                        icon: Icons.tune_rounded,
                        tooltip: 'Manage connection',
                        onPressed: _openingPage ? null : _openBlePage,
                      ),
                    ],
                  )
                else
                  status,
                if (!connected) ...[
                  const SizedBox(height: 16),
                  if (canReconnect)
                    Row(
                      children: [
                        Expanded(
                          flex: 4,
                          child: CleanSecondaryButton(
                            label: 'Reconnect',
                            icon: Icons.refresh_rounded,
                            onPressed: _openingPage ? null : _connectLastDevice,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(flex: 5, child: scan),
                      ],
                    )
                  else
                    scan,
                ] else if (requiresBlePairingCode(_securityState)) ...[
                  const SizedBox(height: 16),
                  CleanPrimaryButton(
                    label: 'Enter PIN',
                    icon: Icons.key_rounded,
                    onPressed: _openingPage ? null : _enterPairCode,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Control modes
  // ---------------------------------------------------------------------------

  Widget _buildControlModes() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const CleanSectionLabel('CONTROL MODES'),
        CleanNavRow(
          icon: Icons.sports_esports_outlined,
          title: 'Controller',
          subtitle: 'Gamepad and joystick',
          enabled: !_openingPage,
          onTap: _openLastControl,
        ),
        const SizedBox(height: 10),
        CleanNavRow(
          icon: Icons.show_chart_rounded,
          title: 'LineSonic',
          subtitle: 'PID tuning and live sensors',
          enabled: !_openingPage,
          onTap: () => _openPage(const LineSonicPage()),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Resources (external links)
  // ---------------------------------------------------------------------------

  Widget _buildResources() {
    final guide = CleanLinkTile(
      semanticsKey: const ValueKey('home-guide-action'),
      icon: Icons.menu_book_outlined,
      title: 'Guide',
      subtitle: 'Examples on GitHub',
      enabled: !_openingPage,
      onTap: () => _openExternal(_guideUri, 'Unable to open the guide.'),
    );
    final tutorial = CleanLinkTile(
      semanticsKey: const ValueKey('home-tutorial-action'),
      icon: Icons.play_circle_outline_rounded,
      title: 'How to use',
      subtitle: 'Watch on YouTube',
      enabled: !_openingPage,
      onTap: () => _openExternal(
        _tutorialVideoUri,
        'Unable to open the tutorial video.',
      ),
    );
    final library = CleanLinkTile(
      semanticsKey: const ValueKey('home-arduino-library-action'),
      icon: Icons.memory_rounded,
      title: 'Arduino library',
      subtitle: 'Download from GitHub',
      enabled: !_openingPage,
      onTap: () =>
          _openExternal(_arduinoLibraryUri, 'Unable to open the library link.'),
    );
    final contact = CleanLinkTile(
      semanticsKey: const ValueKey('home-contact-action'),
      icon: Icons.chat_bubble_outline_rounded,
      title: 'Contact',
      subtitle: 'Follow us on Facebook',
      enabled: !_openingPage,
      onTap: () => _openExternal(_facebookPageUri, 'Unable to open Facebook.'),
    );

    Widget pair(Widget a, Widget b) => IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: a),
          const SizedBox(width: 10),
          Expanded(child: b),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const CleanSectionLabel('RESOURCES'),
        pair(guide, tutorial),
        const SizedBox(height: 10),
        pair(library, contact),
      ],
    );
  }

  Widget _buildVersionInfo() {
    return FutureBuilder<PackageInfo>(
      future: _infoFuture,
      builder: (context, snapshot) {
        final version = snapshot.data?.version;
        return SizedBox(
          height: 20,
          child: version == null
              ? null
              : Center(
                  child: Text(
                    'PB CONTROLLER · v$version',
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      color: CleanPalette.inkMuted,
                      fontSize: 12,
                      letterSpacing: 1,
                    ),
                  ),
                ),
        );
      },
    );
  }
}

class _Reveal extends StatelessWidget {
  const _Reveal({required this.animation, required this.child});

  final Animation<double> animation;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: animation,
      alwaysIncludeSemantics: true,
      child: AnimatedBuilder(
        animation: animation,
        child: child,
        builder: (context, child) => Transform.translate(
          offset: Offset(0, 18 * (1 - animation.value)),
          child: child,
        ),
      ),
    );
  }
}
