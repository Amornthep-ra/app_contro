// lib/features/linesonic/linesonic_sensor_page.dart
import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/ble/ble_manager.dart';
import '../../core/ble/ble_protocol_line_assembler.dart';
import '../../core/ui/clean_palette.dart';
import '../../core/ui/clean_tokens.dart';
import '../../core/widgets/clean_widgets.dart';
import 'linesonic_chrome.dart';
import 'linesonic_protocol.dart';

class LineSonicSensorPage extends StatefulWidget {
  const LineSonicSensorPage({
    super.key,
    this.sendOverride,
    this.readTxOverride,
    this.dataOverride,
  });

  /// Replace the BLE write, the TX read and the notifications in tests.
  @visibleForTesting
  final Future<BleWriteResult> Function(String command)? sendOverride;
  @visibleForTesting
  final Future<List<int>> Function()? readTxOverride;
  @visibleForTesting
  final Stream<List<int>>? dataOverride;

  @override
  State<LineSonicSensorPage> createState() => _LineSonicSensorPageState();
}

class _LineSonicSensorPageState extends State<LineSonicSensorPage> {
  final List<int> _values = [];
  int? _sum;

  /// The values on screen are raw ADC (no SUM came with them).
  bool _rawAdc = true;
  final _rxLines = BleProtocolLineAssembler();

  /// Auto's timer, in ms (0.1 / 0.2 / 0.5 / 1 s).
  static const _intervals = [100, 200, 500, 1000];
  int _intervalMs = 200;
  bool _scrolled = false;
  bool _auto = false;
  Timer? _autoTimer;
  StreamSubscription<List<int>>? _dataSub;
  StreamSubscription<bool>? _connSub;
  DateTime _lastWarn = DateTime.fromMillisecondsSinceEpoch(0);
  final List<String> _logs = [];
  DateTime _lastRead = DateTime.fromMillisecondsSinceEpoch(0);
  int? _bleTrafficOwner;

  /// A read command is being written; Auto skips its tick meanwhile.
  bool _readInFlight = false;

  /// Auto reads in a row that did not go out; Auto stops at
  /// [_maxAutoFailures].
  int _autoFailures = 0;
  static const _maxAutoFailures = 3;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _bleTrafficOwner = BleManager.instance.claimTrafficMode(
      BleTrafficMode.textCommand,
      ownerName: 'linesonic_sensor',
    );
    _bindDataStream();
    _connSub = BleManager.instance.connectionStream.listen((_) {
      _bindDataStream();
    });
    _lifecycle = AppLifecycleListener(onStateChange: _onAppLifecycle);
  }

  /// Auto stops sending while the app is in the background (the BLE link
  /// and the battery stay free) and goes on when it is back.
  void _onAppLifecycle(AppLifecycleState state) {
    if (!_auto) return;
    switch (state) {
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
        if (_autoTimer == null) return;
        _autoTimer!.cancel();
        _autoTimer = null;
        _addLog('Auto paused (app in background)');
      case AppLifecycleState.resumed:
        if (_autoTimer != null) return;
        _startAutoTimer();
        _addLog('Auto resumed');
      case AppLifecycleState.inactive:
      case AppLifecycleState.detached:
        break;
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _autoTimer?.cancel();
    _dataSub?.cancel();
    _connSub?.cancel();
    final trafficOwner = _bleTrafficOwner;
    _bleTrafficOwner = null;
    if (trafficOwner != null) {
      BleManager.instance.releaseTrafficMode(trafficOwner);
    }
    super.dispose();
  }

  void _bindDataStream() {
    _dataSub?.cancel();
    // A line cut off by a disconnect must not prefix the next one.
    _rxLines.reset();
    final owner = _bleTrafficOwner;
    if (owner == null) return;
    final stream =
        widget.dataOverride ?? BleManager.instance.onData(owner: owner);
    if (stream == null) return;
    _dataSub = stream.listen(_handleData);
  }

  void _showBleBusy() {
    final now = DateTime.now();
    if (!mounted) return;
    if (now.difference(_lastWarn) <= const Duration(seconds: 2)) return;
    _lastWarn = now;
    ScaffoldMessenger.of(context).showSnackBar(
      cleanSnackBar('Bluetooth is busy. Go back, then open this page again.'),
    );
  }

  void _handleData(List<int> data) {
    for (final line in _rxLines.add(data)) {
      _parseLine(line);
    }
  }

  void _parseLine(String line) {
    _addLog('RX: $line');
    final reading = LineSonicProtocol.parseSensorLine(line);
    if (reading == null || !mounted) return;
    setState(() {
      _values
        ..clear()
        ..addAll(reading.values);
      _sum = reading.sum;
      _rawAdc = reading.isRawAdc;
    });
  }

  /// Shows [message] at most every 2 s, unless [always].
  /// Shows [message] at most every 2 s. [always] shows it now, in place of
  /// any message still on screen.
  void _warn(String message, {bool always = false}) {
    if (!mounted) return;
    final now = DateTime.now();
    if (!always && now.difference(_lastWarn) <= const Duration(seconds: 2)) {
      return;
    }
    _lastWarn = now;
    final messenger = ScaffoldMessenger.of(context);
    if (always) messenger.clearSnackBars();
    messenger.showSnackBar(cleanSnackBar(message));
  }

  void _autoTick() {
    // The previous read is still being written: skip rather than queue.
    if (_readInFlight) return;
    unawaited(_sendRead(fromAuto: true));
  }

  Future<void> _sendRead({bool fromAuto = false}) async {
    if (!BleManager.instance.isConnected) {
      if (_auto) _setAuto(false);
      final now = DateTime.now();
      if (!mounted) return;
      if (now.difference(_lastWarn) > const Duration(seconds: 2)) {
        _lastWarn = now;
        ScaffoldMessenger.of(context).showSnackBar(
          cleanSnackBar('Connect your robot first. Tap Bluetooth at the top.'),
        );
      }
      return;
    }

    final owner = _bleTrafficOwner;
    if (owner == null) {
      if (_auto) _setAuto(false);
      _showBleBusy();
      return;
    }
    _addLog('TX: ${LineSonicProtocol.sensorRead}');
    _readInFlight = true;
    final BleWriteResult result;
    try {
      final override = widget.sendOverride;
      result = override != null
          ? await override(LineSonicProtocol.sensorRead)
          : await BleManager.instance.send(
              LineSonicProtocol.sensorRead,
              owner: owner,
            );
    } finally {
      _readInFlight = false;
    }
    if (result != BleWriteResult.sent) {
      if (fromAuto && _auto && ++_autoFailures >= _maxAutoFailures) {
        _setAuto(false);
        _warn(
          'Auto stopped. The robot is not getting the reads.',
          always: true,
        );
      } else {
        _warn('Could not send to the robot. Try again.');
      }
      return;
    }
    if (fromAuto) _autoFailures = 0;
    // The reading comes as a notification. No read of TX afterwards: the
    // board writes "ACK" there right after the reading, so a read finds
    // that instead.
  }

  Future<void> _forceReadTx() async {
    if (!BleManager.instance.isConnected) {
      final now = DateTime.now();
      if (!mounted) return;
      if (now.difference(_lastWarn) > const Duration(seconds: 2)) {
        _lastWarn = now;
        ScaffoldMessenger.of(context).showSnackBar(
          cleanSnackBar('Connect your robot first. Tap Bluetooth at the top.'),
        );
      }
      return;
    }

    final now = DateTime.now();
    if (now.difference(_lastRead) < const Duration(milliseconds: 300)) {
      return;
    }
    _lastRead = now;

    try {
      final owner = _bleTrafficOwner;
      if (owner == null) {
        _showBleBusy();
        return;
      }
      final readTx = widget.readTxOverride;
      final data = readTx != null
          ? await readTx()
          : await BleManager.instance.readTx(owner: owner);
      if (data.isEmpty) {
        _addLog('READ: (empty)');
        return;
      }
      final text = String.fromCharCodes(data).trim();
      if (text.toUpperCase() == 'ACK') {
        _addLog('READ: ACK (the reply to a command, not a reading)');
        return;
      }
      _addLog('READ: $text');
      _parseLine(text);
    } catch (e) {
      _addLog('READ error: $e');
    }
  }

  void _startAutoTimer() {
    _autoTimer?.cancel();
    _autoTimer = Timer.periodic(
      Duration(milliseconds: _intervalMs),
      (_) => _autoTick(),
    );
  }

  void _setAuto(bool on) {
    _autoTimer?.cancel();
    _autoTimer = null;
    _auto = on;
    _autoFailures = 0;
    if (on) {
      _startAutoTimer();
      _addLog('Auto ON (${_intervalMs}ms)');
    } else {
      _addLog('Auto OFF');
    }
    if (mounted) setState(() {});
  }

  void _addLog(String msg) {
    final line = '[${DateTime.now().toIso8601String().substring(11, 19)}] $msg';
    if (!mounted) return;
    setState(() {
      _logs.add(line);
      if (_logs.length > 50) {
        _logs.removeRange(0, _logs.length - 50);
      }
    });
  }

  Widget _buildEmptyCard(String text) {
    return CleanCard(
      padding: const EdgeInsets.all(CleanSpace.lg),
      child: SizedBox(
        width: double.infinity,
        child: Text(text, style: CleanText.body),
      ),
    );
  }

  Widget _buildValues() {
    if (_values.isEmpty) {
      return _buildEmptyCard('No reading yet. Tap Read now.');
    }
    return Wrap(
      spacing: CleanSpace.sm,
      runSpacing: CleanSpace.sm,
      children: [
        for (var i = 0; i < _values.length; i++)
          _SensorTile(
            index: i + 1,
            value: _values[i],
            // Raw ADC numbers have no 0-100 level to draw.
            showLevel: !_rawAdc,
          ),
      ],
    );
  }

  Widget _buildLog() {
    if (_logs.isEmpty) {
      return _buildEmptyCard(
        'Nothing here yet. Messages to and from the robot show here.',
      );
    }
    return CleanCard(
      padding: const EdgeInsets.all(CleanSpace.md),
      child: SizedBox(
        width: double.infinity,
        child: Text(
          _logs.join('\n'),
          style: const TextStyle(
            fontSize: 12.5,
            height: 1.4,
            color: CleanPalette.inkSoft,
            fontFeatures: CleanText.tabular,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sum = _sum;
    return Scaffold(
      backgroundColor: CleanPalette.canvas,
      appBar: lineSonicAppBar(
        context: context,
        title: 'Read Sensor',
        scrolled: _scrolled,
      ),
      body: SafeArea(
        top: false,
        child: LineSonicBody(
          onScrolled: (value) {
            if (value != _scrolled) setState(() => _scrolled = value);
          },
          child: ListView(
            padding: lineSonicGutter(context),
            children: [
              CleanCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: CleanPrimaryButton(
                            label: 'Read now',
                            icon: Icons.download_rounded,
                            height: CleanSpace.minTap,
                            onPressed: _sendRead,
                          ),
                        ),
                        const SizedBox(width: CleanSpace.gap),
                        Expanded(
                          child: CleanSecondaryButton(
                            label: _auto ? 'Auto: on' : 'Auto: off',
                            icon: _auto
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            tone: _auto
                                ? CleanPalette.success
                                : CleanPalette.ink,
                            height: CleanSpace.minTap,
                            onPressed: () => _setAuto(!_auto),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: CleanSpace.md),
                    const LineSonicFieldLabel('Auto reads every'),
                    LineSonicSegments<int>(
                      label: 'Auto reads every',
                      values: _intervals,
                      labels: const ['0.1 s', '0.2 s', '0.5 s', '1 s'],
                      selected: _intervalMs,
                      onSelected: (value) {
                        if (value == _intervalMs) return;
                        setState(() => _intervalMs = value);
                        if (_auto) _setAuto(true);
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: CleanSpace.section),
              CleanSectionLabel(
                _rawAdc ? 'RAW NUMBERS' : 'LIGHT (0–100)',
                trailing: sum == null
                    ? null
                    : Text(
                        'SUM $sum',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: CleanPalette.ink,
                          fontFeatures: CleanText.tabular,
                        ),
                      ),
              ),
              _buildValues(),
              const SizedBox(height: CleanSpace.sm),
              Text(
                _rawAdc
                    ? 'Raw numbers from the sensors. CheckSum and the SUM '
                          'limit use light from 0 to 100 instead.'
                    : 'CheckSum and the SUM limit use these numbers.',
                style: CleanText.bodySmall,
              ),
              const SizedBox(height: CleanSpace.section),
              CleanSectionLabel(
                'LOG',
                trailing: CleanTextButton(
                  label: 'Read last reply',
                  onPressed: _forceReadTx,
                ),
              ),
              _buildLog(),
            ],
          ),
        ),
      ),
    );
  }
}

/// One sensor: its number, big, and on the 0-100 scale a level bar.
class _SensorTile extends StatelessWidget {
  const _SensorTile({
    required this.index,
    required this.value,
    required this.showLevel,
  });

  final int index;
  final int value;
  final bool showLevel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'S$index: $value',
      excludeSemantics: true,
      child: Container(
        constraints: const BoxConstraints(minWidth: 72),
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
        decoration: BoxDecoration(
          color: CleanPalette.surface,
          borderRadius: BorderRadius.circular(CleanRadius.sm),
          border: Border.all(color: CleanPalette.border),
        ),
        child: IntrinsicWidth(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'S$index',
                style: CleanText.bodySmall.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                '$value',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: CleanPalette.ink,
                  fontFeatures: CleanText.tabular,
                ),
              ),
              if (showLevel) ...[
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: (value / 100).clamp(0.0, 1.0),
                    minHeight: 6,
                    backgroundColor: CleanPalette.well,
                    color: CleanPalette.ink,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
