// lib/features/linesonic/linesonic_pid_page.dart
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/ble/ble_manager.dart';
import '../../core/ui/clean_palette.dart';
import '../../core/ui/clean_tokens.dart';
import '../../core/widgets/clean_chrome.dart';
import '../../core/widgets/clean_widgets.dart';
import '../../core/widgets/control_preset_dialog.dart';
import '../../core/widgets/control_preset_slots.dart';
import '../../core/widgets/layout_name_dialog.dart';
import 'linesonic_chrome.dart';
import 'linesonic_protocol.dart';

enum _StepMode { time, checksum }

class _StepData {
  _StepData({
    required this.id,
    required this.mode,
    required String kp,
    required String kd,
    required String speed,
    required String value,
    required String afterMs,
    required String afterSpeed,
    required String stopMs,
    required String holdMs,
    required String holdThreshold,
    required this.lineColor,
    required this.holdMode,
    required this.continueAfter,
    required this.stopBetween,
    this.collapsed = false,
    bool? showOptions,
  }) : kpCtrl = TextEditingController(text: kp),
       kdCtrl = TextEditingController(text: kd),
       speedCtrl = TextEditingController(text: speed),
       valueCtrl = TextEditingController(text: value),
       afterMsCtrl = TextEditingController(text: afterMs),
       afterSpeedCtrl = TextEditingController(text: afterSpeed),
       stopMsCtrl = TextEditingController(text: stopMs),
       holdMsCtrl = TextEditingController(text: holdMs),
       holdThresholdCtrl = TextEditingController(text: holdThreshold),
       showOptions = showOptions ?? (mode != null);

  final int id;
  _StepMode? mode;
  final TextEditingController kpCtrl;
  final TextEditingController kdCtrl;
  final TextEditingController speedCtrl;
  final TextEditingController valueCtrl;
  final TextEditingController afterMsCtrl;
  final TextEditingController afterSpeedCtrl;
  final TextEditingController stopMsCtrl;
  final TextEditingController holdMsCtrl;
  final TextEditingController holdThresholdCtrl;
  int lineColor;
  int holdMode; // 0=off, 1=all black, 2=all white
  bool continueAfter;
  bool stopBetween;
  bool collapsed;
  bool showOptions;

  Map<String, dynamic> toJson() => {
    'mode': mode == null
        ? ''
        : (mode == _StepMode.checksum ? 'CHECKSUM' : 'TIME'),
    'kp': kpCtrl.text.trim().isEmpty ? '0' : kpCtrl.text.trim(),
    'kd': kdCtrl.text.trim().isEmpty ? '0' : kdCtrl.text.trim(),
    'speed': speedCtrl.text.trim().isEmpty ? '0' : speedCtrl.text.trim(),
    'value': valueCtrl.text.trim().isEmpty ? '0' : valueCtrl.text.trim(),
    'continueAfter': continueAfter,
    'afterMs': afterMsCtrl.text.trim().isEmpty ? '0' : afterMsCtrl.text.trim(),
    'afterSpeed': afterSpeedCtrl.text.trim().isEmpty
        ? '0'
        : afterSpeedCtrl.text.trim(),
    'stopBetween': stopBetween,
    'stopMs': stopMsCtrl.text.trim().isEmpty ? '0' : stopMsCtrl.text.trim(),
    'holdMode': holdMode,
    'holdMs': holdMsCtrl.text.trim().isEmpty ? '0' : holdMsCtrl.text.trim(),
    'holdThreshold': holdThresholdCtrl.text.trim().isEmpty
        ? '0'
        : holdThresholdCtrl.text.trim(),
    'lineColor': lineColor,
    'collapsed': collapsed,
    'showOptions': showOptions,
  };

  /// A step as saved by [toJson]. Values of an unexpected type fall back to
  /// defaults instead of throwing, so one odd field cannot lose all steps.
  factory _StepData.fromJson(int id, Map<String, dynamic> json) {
    final modeRaw = _jsonText(json['mode'], '').toUpperCase();
    final mode = switch (modeRaw) {
      'CHECKSUM' => _StepMode.checksum,
      'TIME' => _StepMode.time,
      _ => null,
    };
    return _StepData(
      id: id,
      mode: mode,
      kp: _jsonText(json['kp']),
      kd: _jsonText(json['kd']),
      speed: _jsonText(json['speed']),
      value: _jsonText(json['value']),
      afterMs: _jsonText(json['afterMs']),
      afterSpeed: _jsonText(json['afterSpeed']),
      stopMs: _jsonText(json['stopMs']),
      holdMs: _jsonText(json['holdMs']),
      holdThreshold: _jsonText(json['holdThreshold']),
      lineColor: _jsonInt(json['lineColor'], max: 1),
      holdMode: _jsonInt(json['holdMode'], max: 2),
      continueAfter: _jsonBool(json['continueAfter'], false),
      stopBetween: _jsonBool(json['stopBetween'], false),
      collapsed: _jsonBool(json['collapsed'], false),
      showOptions: _jsonBool(json['showOptions'], mode != null),
    );
  }

  void dispose() {
    kpCtrl.dispose();
    kdCtrl.dispose();
    speedCtrl.dispose();
    valueCtrl.dispose();
    afterMsCtrl.dispose();
    afterSpeedCtrl.dispose();
    stopMsCtrl.dispose();
    holdMsCtrl.dispose();
    holdThresholdCtrl.dispose();
  }
}

/// A saved field as text: numbers are accepted too (older or hand-edited
/// data), anything else is [fallback].
String _jsonText(Object? value, [String fallback = '0']) => switch (value) {
  final String text => text,
  final num number => number.toString(),
  _ => fallback,
};

/// A saved choice index in 0..[max]; text and decimals are accepted.
int _jsonInt(Object? value, {required int max}) {
  final parsed = switch (value) {
    final num number => number.toInt(),
    final String text => int.tryParse(text.trim()),
    _ => null,
  };
  return (parsed ?? 0).clamp(0, max);
}

bool _jsonBool(Object? value, bool fallback) =>
    value is bool ? value : fallback;

/// The step objects in a saved list; anything else in it is skipped.
List<Map<String, dynamic>> _jsonSteps(Object? value) => value is List
    ? [
        for (final item in value)
          if (item is Map) Map<String, dynamic>.from(item),
      ]
    : const [];

class _PresetSlot {
  _PresetSlot({required this.name, required this.steps});

  String name;
  List<Map<String, dynamic>> steps;

  bool get isEmpty => steps.isEmpty;

  Map<String, dynamic> toJson() => {'name': name, 'steps': steps};

  static _PresetSlot fromJson(Map<String, dynamic> json) => _PresetSlot(
    name: _jsonText(json['name'], ''),
    steps: _jsonSteps(json['steps']),
  );
}

class LineSonicPidPage extends StatefulWidget {
  const LineSonicPidPage({super.key, this.sendOverride});

  /// Replaces the BLE write in tests.
  @visibleForTesting
  final Future<BleWriteResult> Function(String command)? sendOverride;

  @override
  State<LineSonicPidPage> createState() => _LineSonicPidPageState();
}

class _LineSonicPidPageState extends State<LineSonicPidPage> {
  static const _prefsStepsKey = 'linesonic_steps_v2';
  static const _prefsPresetsKey = 'linesonic_presets_v1';
  static const _presetCount = 10;

  final List<_StepData> _steps = [];

  /// Deleted steps whose Undo is still on screen; disposed when it closes
  /// (or with the page).
  final Set<_StepData> _pendingDeleted = {};

  /// Next step id. It only goes up, so a step put back by Undo never
  /// shares its id with a step added meanwhile.
  int _nextStepId = 1;

  /// This page's own snack bars: they go with the page (an Undo left on
  /// the LineSonic menu would do nothing).
  final _messengerKey = GlobalKey<ScaffoldMessengerState>();

  ScaffoldMessengerState get _messenger =>
      _messengerKey.currentState ?? ScaffoldMessenger.of(context);
  final List<_PresetSlot> _presets = List.generate(
    _presetCount,
    (i) => _PresetSlot(name: 'Preset ${i + 1}', steps: []),
  );

  /// The preset last used or saved here; null when none.
  int? _presetInUse;

  /// [_stepsContent] when [_presetInUse] was used or saved: a difference
  /// means the steps were changed since.
  String? _presetInUseSteps;

  /// The steps differ from [_presetInUseSteps] (the Presets row says "with
  /// changes").
  bool _presetChanged = false;

  /// Rebuilds the Presets row only when its words change (a typed digit
  /// does not rebuild the page otherwise).
  void _refreshPresetChanged() {
    if (_presetInUse == null || !mounted) return;
    final changed = _stepsContent() != _presetInUseSteps;
    if (changed != _presetChanged) setState(() => _presetChanged = changed);
  }

  /// The steps' settings, without how their cards are shown (open or
  /// closed), so folding a card is not a change.
  String _stepsContent() => jsonEncode([
    for (final step in _steps)
      step.toJson()
        ..remove('collapsed')
        ..remove('showOptions'),
  ]);
  bool _scrolled = false;

  DateTime _lastSend = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _lastSeqSend = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _lastPdSend = DateTime.fromMillisecondsSinceEpoch(0);
  bool _sending = false;
  Timer? _autosaveTimer;
  Future<void> _saveQueue = Future<void>.value();
  int _saveGeneration = 0;
  bool _stepsDirty = false;
  bool _leavingPage = false;

  /// Saved steps and presets are in. Until then editing is off and nothing
  /// is saved, so loading cannot drop edits or saving overwrite old data.
  bool _loaded = false;

  /// Set when reading the saved data threw: the page still opens with a
  /// step, but saves nothing, so what is stored is not overwritten.
  bool _savingDisabled = false;
  int? _bleTrafficOwner;

  /// [LineSonicProtocol.sequenceShape] of the last Send All this page made
  /// on the current link; null when the board may hold other steps (none
  /// sent yet, Reset, or the link dropped).
  String? _boardShape;
  StreamSubscription<bool>? _connectionSub;

  @override
  void initState() {
    super.initState();
    _bleTrafficOwner = BleManager.instance.claimTrafficMode(
      BleTrafficMode.textCommand,
      ownerName: 'linesonic_pid',
    );
    _connectionSub = BleManager.instance.connectionStream.listen((connected) {
      if (!connected) _boardShape = null;
    });
    _initAsync();
  }

  Future<void> _initAsync() async {
    var presetsRead = true;
    var stepsRead = true;
    var failed = false;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted || _leavingPage) return;
      // Each is read on its own: one unreadable entry does not stop the
      // other.
      presetsRead = await _loadPresets(prefs);
      stepsRead = await _loadSteps(prefs);
    } catch (error) {
      failed = true;
      debugPrint('PID steps load failed: $error');
    }
    if (!mounted || _leavingPage) return;
    if (_steps.isEmpty) {
      _steps.add(_newStep());
    }
    setState(() {
      _savingDisabled = failed;
      _loaded = true;
    });
    if (failed) {
      _showSnack(
        'Your saved steps could not be opened. Changes here will not be saved.',
      );
      return;
    }
    final unreadable = [if (!stepsRead) 'steps', if (!presetsRead) 'presets'];
    if (unreadable.isNotEmpty) {
      _showSnack(
        'Your saved ${unreadable.join(' and ')} could not be opened. '
        'A copy was kept.',
      );
    }
  }

  /// Decodes the list saved under [key]; null when there is none. When it
  /// cannot be read, keeps the text under `<key>_unreadable` (before
  /// anything is saved over it) and reports false.
  Future<(List<Object?>?, bool)> _readSavedList(
    SharedPreferences prefs,
    String key,
  ) async {
    final raw = prefs.getString(key);
    if (raw == null || raw.trim().isEmpty) return (null, true);
    try {
      final data = jsonDecode(raw);
      if (data is List) return (data, true);
    } on FormatException {
      // Kept below.
    }
    await prefs.setString('${key}_unreadable', raw);
    return (null, false);
  }

  @override
  void dispose() {
    _connectionSub?.cancel();
    _autosaveTimer?.cancel();
    _leavingPage = true;
    unawaited(_flushSteps());
    for (final s in _steps) {
      s.dispose();
    }
    for (final s in _pendingDeleted) {
      s.dispose();
    }
    _pendingDeleted.clear();
    final trafficOwner = _bleTrafficOwner;
    _bleTrafficOwner = null;
    if (trafficOwner != null) {
      BleManager.instance.releaseTrafficMode(trafficOwner);
    }
    super.dispose();
  }

  void _scheduleAutoSave() {
    _refreshPresetChanged();
    if (!_loaded || _savingDisabled) return;
    _stepsDirty = true;
    _autosaveTimer?.cancel();
    _autosaveTimer = Timer(
      const Duration(milliseconds: 400),
      () => unawaited(_flushSteps()),
    );
  }

  void _onSpeedChanged() {
    setState(() {});
    _scheduleAutoSave();
  }

  Future<void> _flushSteps() {
    _autosaveTimer?.cancel();
    if (!_stepsDirty) return _saveQueue;
    final snapshot = jsonEncode(_steps.map((e) => e.toJson()).toList());
    final generation = ++_saveGeneration;
    _stepsDirty = false;
    _saveQueue = _saveQueue
        .then((_) async {
          final prefs = await SharedPreferences.getInstance();
          if (!await prefs.setString(_prefsStepsKey, snapshot)) {
            throw StateError('PID steps could not be saved');
          }
        })
        .catchError((Object error, StackTrace stack) {
          if (generation == _saveGeneration) _stepsDirty = true;
          debugPrint('PID autosave failed: $error');
        });
    return _saveQueue;
  }

  Future<void> _exitPage() async {
    if (_leavingPage) return;
    _leavingPage = true;
    await _flushSteps();
    if (!mounted) return;
    if (_stepsDirty) {
      _leavingPage = false;
      _showSnack('Could not save your changes. Try again.');
      return;
    }
    Navigator.of(context).pop();
  }

  /// False when the saved steps could not be read (a copy is kept).
  Future<bool> _loadSteps(SharedPreferences prefs) async {
    final (data, readable) = await _readSavedList(prefs, _prefsStepsKey);
    if (data == null) return readable;
    for (final s in _steps) {
      s.dispose();
    }
    _steps.clear();
    for (final item in _jsonSteps(data)) {
      _steps.add(_StepData.fromJson(_nextStepId++, item));
    }
    return true;
  }

  Future<void> _savePresetsToPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    final data = _presets.map((e) => e.toJson()).toList();
    await prefs.setString(_prefsPresetsKey, jsonEncode(data));
  }

  /// False when the saved presets could not be read (a copy is kept).
  Future<bool> _loadPresets(SharedPreferences prefs) async {
    final (data, readable) = await _readSavedList(prefs, _prefsPresetsKey);
    if (data == null) return readable;
    for (var i = 0; i < _presetCount && i < data.length; i++) {
      final item = data[i];
      if (item is! Map) continue;
      _presets[i] = _PresetSlot.fromJson(Map<String, dynamic>.from(item));
      if (_presets[i].name.trim().isEmpty) {
        _presets[i].name = 'Preset ${i + 1}';
      }
    }
    return true;
  }

  _StepData _newStep({
    _StepMode? mode,
    String kp = '0',
    String kd = '0',
    String speed = '0',
    String value = '0',
    String afterMs = '0',
    String afterSpeed = '0',
    String stopMs = '0',
    String holdMs = '0',
    String holdThreshold = '0',
    int lineColor = 0,
    int holdMode = 0,
    bool continueAfter = false,
    bool stopBetween = false,
  }) {
    return _StepData(
      id: _nextStepId++,
      mode: mode,
      kp: kp,
      kd: kd,
      speed: speed,
      value: value,
      afterMs: afterMs,
      afterSpeed: afterSpeed,
      stopMs: stopMs,
      holdMs: holdMs,
      holdThreshold: holdThreshold,
      lineColor: lineColor,
      holdMode: holdMode,
      continueAfter: continueAfter,
      stopBetween: stopBetween,
      showOptions: mode != null,
    );
  }

  String _numOrZero(String raw) {
    final v = raw.trim();
    return v.isEmpty ? '0' : v;
  }

  /// Shortest gap between two commands to the board.
  static const _minCommandGap = Duration(milliseconds: 200);

  void _setSending(bool sending) {
    if (!mounted) {
      _sending = sending;
      return;
    }
    setState(() => _sending = sending);
  }

  /// Sends [msg] and returns whether it went out. The send buttons are
  /// disabled meanwhile; a press right after the last command waits out
  /// [_minCommandGap] instead of being dropped.
  Future<bool> _sendCommand(String msg, {String? toast}) async {
    if (_sending) return false;
    _setSending(true);
    try {
      final wait = _minCommandGap - DateTime.now().difference(_lastSend);
      if (wait > Duration.zero) await Future<void>.delayed(wait);
      if (!mounted) return false;
      final override = widget.sendOverride;
      if (override == null && !BleManager.instance.isConnected) {
        _showSnack('Connect your robot first. Tap Bluetooth at the top.');
        return false;
      }
      final owner = _bleTrafficOwner;
      if (owner == null) {
        _showSnack('Bluetooth is busy. Go back, then open this page again.');
        return false;
      }
      _lastSend = DateTime.now();
      final result = override != null
          ? await override(msg)
          : await BleManager.instance.send(msg, owner: owner);
      if (result != BleWriteResult.sent) {
        _showSnack('Could not send to the robot. Try again.');
        return false;
      }
      if (toast != null) _showSnack(toast);
      return true;
    } finally {
      _setSending(false);
    }
  }

  LineSonicStepInput _inputOf(_StepData s) => LineSonicStepInput(
    mode: switch (s.mode) {
      _StepMode.time => LineSonicStepMode.time,
      _StepMode.checksum => LineSonicStepMode.checksum,
      null => null,
    },
    value: s.valueCtrl.text,
    kp: s.kpCtrl.text,
    kd: s.kdCtrl.text,
    speed: s.speedCtrl.text,
    afterMs: s.afterMsCtrl.text,
    afterSpeed: s.afterSpeedCtrl.text,
    stopMs: s.stopMsCtrl.text,
    holdMs: s.holdMsCtrl.text,
    holdThreshold: s.holdThresholdCtrl.text,
    lineColor: s.lineColor,
    holdMode: s.holdMode,
    continueAfter: s.continueAfter,
    stopBetween: s.stopBetween,
  );

  void _showSnack(String message) {
    if (!mounted) return;
    _messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(cleanSnackBar(message));
  }

  /// The steps as numbers, or null after telling the user what to fix.
  List<LineSonicStep>? _checkedSteps() {
    final result = LineSonicProtocol.checkSteps(_steps.map(_inputOf).toList());
    if (result.tooManySteps) {
      _showSnack(
        'The board runs at most ${LineSonicProtocol.maxSteps} steps. '
        'Remove ${_steps.length - LineSonicProtocol.maxSteps}.',
      );
      return null;
    }
    if (result.errors.isNotEmpty) {
      final more = result.errors.length - 1;
      _showSnack('${result.errors.first}${more > 0 ? ' (+$more more)' : ''}');
      return null;
    }
    return result.steps;
  }

  /// False after telling the user, when [payload] would be split over
  /// several BLE writes: the board reads each write on its own.
  bool _fitsOneWrite(
    List<LineSonicStep> steps,
    String Function(List<LineSonicStep> steps) build,
  ) {
    final payload = build(steps);
    final manager = BleManager.instance;
    // Not connected: _sendCommand says so.
    if (!manager.isConnected) return true;
    final payloadSize = manager.payloadSize;
    if (LineSonicProtocol.fitsInOneWrite(payload, payloadSize: payloadSize)) {
      return true;
    }
    final fit = LineSonicProtocol.stepsThatFit(
      steps,
      payloadSize: payloadSize,
      build: build,
    );
    _showSnack(
      'Too many steps to send at once. This phone can send $fit of '
      '${steps.length}.',
    );
    return false;
  }

  Future<void> _sendSequence() async {
    final now = DateTime.now();
    if (now.difference(_lastSeqSend) < const Duration(seconds: 3)) {
      if (!mounted) return;
      _showSnack('Wait 3 seconds, then send again.');
      return;
    }

    if (_steps.isEmpty) {
      if (!mounted) return;
      _showSnack('Add a step first.');
      return;
    }

    final steps = _checkedSteps();
    if (steps == null) return;
    if (!_fitsOneWrite(steps, LineSonicProtocol.sequence)) return;
    if (await _sendCommand(
      LineSonicProtocol.sequence(steps),
      toast: 'Sent all steps.',
    )) {
      _lastSeqSend = DateTime.now();
      _boardShape = LineSonicProtocol.sequenceShape(steps);
    }
  }

  Future<void> _sendSequencePd() async {
    final now = DateTime.now();
    if (now.difference(_lastPdSend) < const Duration(seconds: 1)) {
      if (!mounted) return;
      _showSnack('Wait 1 second, then send again.');
      return;
    }

    if (_steps.isEmpty) {
      if (!mounted) return;
      _showSnack('Add a step first.');
      return;
    }

    // The board applies SEQPD= by index to the steps it already has, and
    // ignores it without any: only send it over the steps of the last Send
    // All.
    final boardShape = _boardShape;
    if (boardShape == null) {
      _showSnack('Tap Send all first. The robot has no steps from this page.');
      return;
    }
    final result = LineSonicProtocol.checkSteps(_steps.map(_inputOf).toList());
    final pdErrors = result.errors.where(
      (e) =>
          e.field == LineSonicField.kp ||
          e.field == LineSonicField.kd ||
          e.field == LineSonicField.speed,
    );
    if (pdErrors.isNotEmpty) {
      final more = pdErrors.length - 1;
      _showSnack('${pdErrors.first}${more > 0 ? ' (+$more more)' : ''}');
      return;
    }
    final steps = result.steps;
    if (!result.ok || LineSonicProtocol.sequenceShape(steps) != boardShape) {
      _showSnack('The steps changed. Tap Send all first.');
      return;
    }
    if (!_fitsOneWrite(steps, LineSonicProtocol.sequencePd)) return;
    if (await _sendCommand(
      LineSonicProtocol.sequencePd(steps),
      toast: 'Sent PD and speed.',
    )) {
      _lastPdSend = DateTime.now();
    }
  }

  Future<void> _sendSW1() async {
    await _sendCommand(LineSonicProtocol.sw1, toast: 'Sent SW1.');
  }

  Future<void> _sendReset() async {
    // The board restarts and forgets its steps.
    if (await _sendCommand(LineSonicProtocol.reset, toast: 'Sent Reset.')) {
      _boardShape = null;
    }
  }

  void _duplicateStep(int index) {
    final s = _steps[index];
    setState(() {
      _steps.insert(
        index + 1,
        _newStep(
          mode: s.mode,
          kp: _numOrZero(s.kpCtrl.text),
          kd: _numOrZero(s.kdCtrl.text),
          speed: _numOrZero(s.speedCtrl.text),
          value: _numOrZero(s.valueCtrl.text),
          afterMs: _numOrZero(s.afterMsCtrl.text),
          afterSpeed: _numOrZero(s.afterSpeedCtrl.text),
          stopMs: _numOrZero(s.stopMsCtrl.text),
          holdMs: _numOrZero(s.holdMsCtrl.text),
          holdThreshold: _numOrZero(s.holdThresholdCtrl.text),
          lineColor: s.lineColor,
          holdMode: s.holdMode,
          continueAfter: s.continueAfter,
          stopBetween: s.stopBetween,
        ),
      );
      _scheduleAutoSave();
    });
  }

  /// Removes a step; "Undo" on the snack bar puts the same step back where
  /// it was. Its fields are disposed only once the snack bar has closed.
  void _deleteStep(int index) {
    final removed = _steps[index];
    setState(() {
      _steps.removeAt(index);
      _scheduleAutoSave();
    });
    _pendingDeleted.add(removed);
    var restored = false;
    final messenger = _messenger..hideCurrentSnackBar();
    messenger
        .showSnackBar(
          cleanSnackBar(
            'Step ${index + 1} deleted.',
            actionLabel: 'Undo',
            onAction: () {
              if (!mounted || !_pendingDeleted.remove(removed)) return;
              restored = true;
              setState(() {
                _steps.insert(index.clamp(0, _steps.length), removed);
                _scheduleAutoSave();
              });
            },
          ),
        )
        .closed
        .then((_) {
          if (!restored && _pendingDeleted.remove(removed)) {
            removed.dispose();
          }
        });
  }

  ControlPresetSlot _slotOf(int index) => ControlPresetSlot(
    slot: index + 1,
    name: _presets[index].name,
    hasData: !_presets[index].isEmpty,
  );

  /// The Presets dialog (the Saved layouts dialog with its own words):
  /// Use / Save here / Delete for each of the [_presetCount] slots.
  Future<void> _openPresets() async {
    if (!_loaded) return;
    HapticFeedback.selectionClick();
    await showControlPresetDialog(
      context: context,
      title: 'Presets',
      hint: 'Save your steps. Use them again later.',
      slots: [for (var i = 0; i < _presetCount; i++) _slotOf(i)],
      onSave: (slot) async {
        final index = slot.slot - 1;
        return await _savePreset(index) ? _slotOf(index) : null;
      },
      confirmUse: (slot) => showCleanConfirmDialog(
        context: context,
        title: 'Use "${slot.name}"?',
        message: 'Its steps take the place of the steps on screen.',
        confirmLabel: 'Use',
        icon: Icons.bookmarks_outlined,
      ),
      onLoad: (slot) => _loadPreset(slot.slot - 1),
      onClear: (slot) async {
        final index = slot.slot - 1;
        final delete = await showCleanConfirmDialog(
          context: context,
          title: 'Delete "${slot.name}"?',
          message: 'Its saved steps are deleted. The steps on screen stay.',
          confirmLabel: 'Delete',
          icon: Icons.delete_outline_rounded,
          destructive: true,
        );
        if (delete && mounted) await _deletePreset(index);
        return _slotOf(index);
      },
    );
  }

  /// Saves the steps on screen in preset [index] under a name the user
  /// types. False when nothing was saved.
  Future<bool> _savePreset(int index) async {
    if (_savingDisabled) {
      _showSnack('Saving is off. Your saved steps could not be opened.');
      return false;
    }
    final current = _presets[index];
    final name = await showLayoutNameDialog(
      context: context,
      title: 'Name this preset',
      hint: 'For example: Track A',
      currentName: current.isEmpty ? null : current.name,
      validator: validateControlPresetName,
    );
    if (name == null || !mounted) return false;
    if (!current.isEmpty) {
      final replace = await showCleanConfirmDialog(
        context: context,
        title: 'Replace "${current.name}"?',
        message:
            'Preset ${index + 1} already has steps. '
            'Save the steps on screen over them?',
        confirmLabel: 'Replace',
        icon: Icons.save_outlined,
      );
      if (!replace || !mounted) return false;
    }
    final trimmed = name.trim();
    setState(() {
      _presets[index] = _PresetSlot(
        name: trimmed.isEmpty ? 'Preset ${index + 1}' : trimmed,
        steps: _steps.map((e) => e.toJson()).toList(),
      );
      _presetInUse = index;
      _presetInUseSteps = _stepsContent();
      _presetChanged = false;
    });
    await _savePresetsToPrefs();
    return true;
  }

  /// Replaces the steps on screen with preset [index] (the Presets dialog
  /// has asked first).
  Future<void> _loadPreset(int index) async {
    final preset = _presets[index];
    if (preset.isEmpty || !mounted) return;
    // An Undo still on screen belongs to the steps being replaced: it
    // closes, and its step is let go.
    _messenger.hideCurrentSnackBar();
    setState(() {
      for (final s in _steps) {
        s.dispose();
      }
      _steps.clear();
      for (final item in preset.steps) {
        _steps.add(_StepData.fromJson(_nextStepId++, item));
      }
      _presetInUse = index;
      _presetInUseSteps = _stepsContent();
      _presetChanged = false;
      _scheduleAutoSave();
    });
  }

  Future<void> _deletePreset(int index) async {
    setState(() {
      _presets[index] = _PresetSlot(name: 'Preset ${index + 1}', steps: []);
      if (_presetInUse == index) _presetInUse = null;
    });
    await _savePresetsToPrefs();
  }

  void _addStep() {
    setState(() {
      _steps.add(_newStep());
      _scheduleAutoSave();
    });
  }

  void _moveStep(int index, int to) {
    setState(() {
      final item = _steps.removeAt(index);
      _steps.insert(to, item);
      _scheduleAutoSave();
    });
  }

  /// Send all and Send PD + speed, always on screen below the steps.
  Widget _buildSendBar(BuildContext context) {
    final media = MediaQuery.of(context);
    // Large text on a phone: one button per row, so the words fit.
    final stacked = media.textScaler.scale(1) > 1.3 && media.size.width < 600;
    final canSend = _loaded && !_sending;
    // On a phone the words need the room the icons would take.
    final icons = media.size.width >= 600;
    final pd = CleanSecondaryButton(
      label: 'Send PD + speed',
      icon: icons ? Icons.tune_rounded : null,
      height: CleanSpace.minTap,
      onPressed: canSend ? _sendSequencePd : null,
    );
    final all = CleanPrimaryButton(
      label: 'Send all',
      icon: icons ? Icons.send_rounded : null,
      height: CleanSpace.minTap,
      onPressed: canSend ? _sendSequence : null,
    );
    final gutter = lineSonicGutter(context);
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: CleanPalette.surface,
        border: Border(top: BorderSide(color: CleanPalette.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            gutter.left,
            CleanSpace.sm,
            gutter.right,
            CleanSpace.sm,
          ),
          child: stacked
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    all,
                    const SizedBox(height: CleanSpace.sm),
                    pd,
                  ],
                )
              : Row(
                  children: [
                    Expanded(child: pd),
                    const SizedBox(width: CleanSpace.gap),
                    Expanded(child: all),
                  ],
                ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final gutter = lineSonicGutter(context);
    final inUse = _presetInUse;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) unawaited(_exitPage());
      },
      child: ScaffoldMessenger(
        key: _messengerKey,
        child: Scaffold(
          backgroundColor: CleanPalette.canvas,
          appBar: lineSonicAppBar(
            context: context,
            title: 'PID Tuning',
            scrolled: _scrolled,
          ),
          bottomNavigationBar: _buildSendBar(context),
          body: SafeArea(
            top: false,
            bottom: false,
            child: LineSonicBody(
              onScrolled: (value) {
                if (value != _scrolled) setState(() => _scrolled = value);
              },
              child: CustomScrollView(
                slivers: [
                  SliverPadding(
                    padding: gutter.copyWith(bottom: 0),
                    sliver: SliverList.list(
                      children: [
                        const CleanSectionLabel('PRESETS'),
                        CleanNavRow(
                          icon: Icons.bookmarks_outlined,
                          title: 'Presets',
                          subtitle: inUse == null
                              ? 'Save your steps. Use them again later.'
                              : !_presetChanged
                              ? 'Using "${_presets[inUse].name}"'
                              : 'From "${_presets[inUse].name}", with changes',
                          enabled: _loaded,
                          onTap: _openPresets,
                        ),
                        const SizedBox(height: CleanSpace.section),
                        CleanSectionLabel(
                          'STEPS',
                          trailing: Text(
                            '${_steps.length} of ${LineSonicProtocol.maxSteps}',
                            style: CleanText.label,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SliverPadding(
                    padding: EdgeInsets.symmetric(horizontal: gutter.left),
                    sliver: SliverReorderableList(
                      itemCount: _steps.length,
                      onReorderItem: (oldIndex, newIndex) =>
                          _moveStep(oldIndex, newIndex),
                      itemBuilder: (context, index) => Padding(
                        key: ValueKey(_steps[index].id),
                        padding: const EdgeInsets.only(bottom: CleanSpace.gap),
                        child: _buildStepCard(context, index),
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: gutter.copyWith(top: 0),
                    sliver: SliverList.list(
                      children: [
                        CleanSecondaryButton(
                          label: 'Add step',
                          icon: Icons.add_rounded,
                          onPressed: _loaded ? _addStep : null,
                        ),
                        const SizedBox(height: CleanSpace.section),
                        const CleanSectionLabel('BOARD'),
                        Row(
                          children: [
                            Expanded(
                              child: CleanSecondaryButton(
                                label: 'SW1',
                                icon: Icons.touch_app_outlined,
                                onPressed: _sending ? null : _sendSW1,
                              ),
                            ),
                            const SizedBox(width: CleanSpace.gap),
                            Expanded(
                              child: CleanSecondaryButton(
                                label: 'Reset board',
                                icon: Icons.restart_alt_rounded,
                                tone: CleanPalette.danger,
                                onPressed: _sending ? null : _sendReset,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// One step: a white card (its fill stays inside its border). The chip
  /// says how the step ends: Time blue, CheckSum amber, not set grey.
  Widget _buildStepCard(BuildContext context, int index) {
    final step = _steps[index];
    final mode = step.mode;
    final tone = switch (mode) {
      _StepMode.time => CleanPalette.accent,
      _StepMode.checksum => CleanPalette.warning,
      null => CleanPalette.inkSoft,
    };
    final modeLabel = switch (mode) {
      _StepMode.time => ' · Time',
      _StepMode.checksum => ' · CheckSum',
      null => '',
    };
    final collapsed = step.collapsed;
    void toggle() => setState(() {
      step.collapsed = !step.collapsed;
      _scheduleAutoSave();
    });

    final header = Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Semantics(
          button: true,
          label:
              'Step ${index + 1}$modeLabel. '
              '${collapsed ? 'Show' : 'Hide'} its settings.',
          excludeSemantics: true,
          child: InkWell(
            onTap: toggle,
            borderRadius: BorderRadius.circular(999),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: CleanSpace.minTap),
              child: Align(
                widthFactor: 1,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: ShapeDecoration(
                    color: tone.withValues(alpha: .12),
                    shape: const StadiumBorder(),
                  ),
                  child: Text(
                    'Step ${index + 1}$modeLabel',
                    style: TextStyle(
                      color: tone,
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CleanIconButton(
              icon: Icons.keyboard_arrow_up_rounded,
              tooltip: 'Move up',
              filled: false,
              onPressed: index == 0 ? null : () => _moveStep(index, index - 1),
            ),
            CleanIconButton(
              icon: Icons.keyboard_arrow_down_rounded,
              tooltip: 'Move down',
              filled: false,
              onPressed: index == _steps.length - 1
                  ? null
                  : () => _moveStep(index, index + 1),
            ),
            _StepMenu(
              onDuplicate: () => _duplicateStep(index),
              onDelete: () => _deleteStep(index),
            ),
            CleanIconButton(
              icon: collapsed
                  ? Icons.expand_more_rounded
                  : Icons.expand_less_rounded,
              tooltip: collapsed ? 'Show' : 'Hide',
              filled: false,
              onPressed: toggle,
            ),
          ],
        ),
      ],
    );

    return CleanCard(
      padding: const EdgeInsets.fromLTRB(
        CleanSpace.md,
        CleanSpace.xs,
        CleanSpace.xs,
        CleanSpace.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          Padding(
            padding: const EdgeInsets.only(right: CleanSpace.sm),
            child: collapsed
                ? Text(
                    'KP ${_numOrZero(step.kpCtrl.text)}   ·   '
                    'KD ${_numOrZero(step.kdCtrl.text)}   ·   '
                    'Speed ${_numOrZero(step.speedCtrl.text)}',
                    style: CleanText.body.copyWith(
                      fontFeatures: CleanText.tabular,
                    ),
                  )
                : _buildStepSettings(context, step, tone),
          ),
        ],
      ),
    );
  }

  Widget _buildStepSettings(BuildContext context, _StepData step, Color tone) {
    final narrow = MediaQuery.sizeOf(context).width < 380;
    final kp = _NumberField(
      label: 'KP',
      controller: step.kpCtrl,
      onChanged: _scheduleAutoSave,
    );
    final kd = _NumberField(
      label: 'KD',
      controller: step.kdCtrl,
      onChanged: _scheduleAutoSave,
    );
    final speed = _NumberField(
      label: 'Speed',
      controller: step.speedCtrl,
      onChanged: _onSpeedChanged,
    );
    final mode = step.mode;
    const gap = SizedBox(width: CleanSpace.gap);
    const rowGap = SizedBox(height: CleanSpace.md);

    Widget pair(Widget a, Widget b) => Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(child: a),
        gap,
        Expanded(child: b),
      ],
    );

    Widget dimmed(bool on, Widget child) => IgnorePointer(
      ignoring: !on,
      child: Opacity(opacity: on ? 1 : .45, child: child),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (narrow) ...[
          pair(kp, kd),
          rowGap,
          speed,
        ] else
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(child: kp),
              gap,
              Expanded(child: kd),
              gap,
              Expanded(child: speed),
            ],
          ),
        const SizedBox(height: CleanSpace.sm),
        _SpeedChips(controller: step.speedCtrl, onChanged: _onSpeedChanged),
        rowGap,
        const LineSonicFieldLabel('Line color'),
        LineSonicSegments<int>(
          label: 'Line color',
          values: const [0, 1],
          labels: const ['Black', 'White'],
          selected: step.lineColor,
          onSelected: (value) => setState(() {
            step.lineColor = value;
            _scheduleAutoSave();
          }),
        ),
        rowGap,
        const LineSonicFieldLabel('Step ends after'),
        LineSonicSegments<_StepMode>(
          label: 'Step ends after',
          values: const [_StepMode.time, _StepMode.checksum],
          labels: const ['Time', 'CheckSum'],
          selected: mode,
          selectedColor: tone,
          onSelected: (value) => setState(() {
            if (step.mode != value) {
              step.mode = value;
              step.valueCtrl.text = '0';
            }
            step.showOptions = true;
            _scheduleAutoSave();
          }),
        ),
        if (mode != null) ...[
          rowGap,
          _NumberField(
            label: mode == _StepMode.time ? 'Time (ms)' : 'CheckSum target',
            controller: step.valueCtrl,
            onChanged: _scheduleAutoSave,
          ),
          rowGap,
          const LineSonicFieldLabel('Go straight on'),
          LineSonicSegments<int>(
            label: 'Go straight on',
            values: const [0, 1, 2],
            labels: const ['Off', 'All black', 'All white'],
            selected: step.holdMode,
            onSelected: (value) => setState(() {
              step.holdMode = value;
              _scheduleAutoSave();
            }),
          ),
          const SizedBox(height: CleanSpace.sm),
          dimmed(
            step.holdMode != 0,
            pair(
              _NumberField(
                label: 'Straight (ms)',
                controller: step.holdMsCtrl,
                onChanged: _scheduleAutoSave,
              ),
              _NumberField(
                label: 'SUM limit',
                controller: step.holdThresholdCtrl,
                onChanged: _scheduleAutoSave,
              ),
            ),
          ),
          const SizedBox(height: CleanSpace.sm),
          _SwitchRow(
            label: 'Keep following the line after',
            value: step.continueAfter,
            onChanged: (value) => setState(() {
              step.continueAfter = value;
              _scheduleAutoSave();
            }),
          ),
          dimmed(
            step.continueAfter,
            pair(
              _NumberField(
                label: 'For (ms)',
                controller: step.afterMsCtrl,
                onChanged: _scheduleAutoSave,
              ),
              _NumberField(
                label: 'At speed',
                controller: step.afterSpeedCtrl,
                onChanged: _scheduleAutoSave,
              ),
            ),
          ),
          const SizedBox(height: CleanSpace.sm),
          _SwitchRow(
            label: 'Stop before the next step',
            value: step.stopBetween,
            onChanged: (value) => setState(() {
              step.stopBetween = value;
              _scheduleAutoSave();
            }),
          ),
          dimmed(
            step.stopBetween,
            _NumberField(
              label: 'Stop (ms)',
              controller: step.stopMsCtrl,
              onChanged: _scheduleAutoSave,
            ),
          ),
        ],
      ],
    );
  }
}

enum _StepAction { duplicate, delete }

/// ⋯ on a step: Duplicate and Delete.
class _StepMenu extends StatelessWidget {
  const _StepMenu({required this.onDuplicate, required this.onDelete});

  final VoidCallback onDuplicate;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<_StepAction>(
      tooltip: 'More',
      icon: const Icon(Icons.more_horiz_rounded, color: CleanPalette.ink),
      color: CleanPalette.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(CleanRadius.md),
        side: const BorderSide(color: CleanPalette.border),
      ),
      onSelected: (action) => switch (action) {
        _StepAction.duplicate => onDuplicate(),
        _StepAction.delete => onDelete(),
      },
      itemBuilder: (_) => const [
        PopupMenuItem(
          value: _StepAction.duplicate,
          child: _MenuRow(icon: Icons.copy_all_outlined, label: 'Duplicate'),
        ),
        PopupMenuItem(
          value: _StepAction.delete,
          child: _MenuRow(
            icon: Icons.delete_outline_rounded,
            label: 'Delete',
            tone: CleanPalette.danger,
          ),
        ),
      ],
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({
    required this.icon,
    required this.label,
    this.tone = CleanPalette.ink,
  });

  final IconData icon;
  final String label;
  final Color tone;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 20, color: tone),
        const SizedBox(width: CleanSpace.md),
        Text(
          label,
          style: CleanText.body.copyWith(
            color: tone,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

/// A switch with its words, 48 px high.
class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: InkWell(
        onTap: () => onChanged(!value),
        borderRadius: BorderRadius.circular(CleanRadius.sm),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: CleanSpace.minTap),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: CleanText.body.copyWith(
                    color: CleanPalette.ink,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Switch(
                value: value,
                onChanged: onChanged,
                activeThumbColor: Colors.white,
                activeTrackColor: CleanPalette.ink,
                inactiveThumbColor: CleanPalette.inkMuted,
                inactiveTrackColor: CleanPalette.well,
                trackOutlineColor: const WidgetStatePropertyAll(
                  Colors.transparent,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A number with its label above: 48 px high, the whole text selected on
/// tap so a new number replaces it.
class _NumberField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final VoidCallback onChanged;

  const _NumberField({
    required this.label,
    required this.controller,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(CleanRadius.sm),
          borderSide: BorderSide(color: color, width: width),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        LineSonicFieldLabel(label),
        TextField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          // Digits (also Thai) and a decimal point or comma; never ; or
          // spaces, which would break the SEQ= fields.
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9๐-๙.,]')),
          ],
          onTap: () {
            controller.selection = TextSelection(
              baseOffset: 0,
              extentOffset: controller.text.length,
            );
          },
          onChanged: (_) => onChanged(),
          onEditingComplete: () {
            if (controller.text.trim().isEmpty) {
              controller.text = '0';
            }
            FocusScope.of(context).unfocus();
            onChanged();
          },
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w600,
            color: CleanPalette.ink,
            fontFeatures: CleanText.tabular,
          ),
          cursorColor: CleanPalette.ink,
          decoration: InputDecoration(
            semanticCounterText: label,
            filled: true,
            fillColor: CleanPalette.canvas,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 13,
            ),
            border: border(CleanPalette.border),
            enabledBorder: border(CleanPalette.border),
            focusedBorder: border(CleanPalette.ink, 1.5),
          ),
        ),
      ],
    );
  }
}

/// Speed shortcuts 0, 10 … 100: a pill each, in a 48 px target.
class _SpeedChips extends StatelessWidget {
  final TextEditingController controller;
  final VoidCallback onChanged;

  const _SpeedChips({required this.controller, required this.onChanged});

  static const _values = [0, 10, 20, 30, 40, 50, 60, 70, 80, 90, 100];

  @override
  Widget build(BuildContext context) {
    final current = controller.text.trim();
    return Wrap(
      children: [
        for (final value in _values)
          _chip('$value', selected: current == '$value'),
      ],
    );
  }

  Widget _chip(String text, {required bool selected}) {
    return Semantics(
      button: true,
      selected: selected,
      label: 'Speed $text',
      excludeSemantics: true,
      child: InkWell(
        onTap: () {
          controller.text = text;
          onChanged();
        },
        customBorder: const StadiumBorder(),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: CleanSpace.minTap,
            minHeight: CleanSpace.minTap,
          ),
          child: Padding(
            padding: const EdgeInsets.all(3),
            child: Container(
              constraints: const BoxConstraints(minWidth: 42, minHeight: 40),
              padding: const EdgeInsets.symmetric(horizontal: 6),
              decoration: ShapeDecoration(
                color: selected ? CleanPalette.ink : CleanPalette.well,
                shape: const StadiumBorder(),
              ),
              child: Center(
                widthFactor: 1,
                heightFactor: 1,
                child: Text(
                  text,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: selected ? Colors.white : CleanPalette.ink,
                    fontFeatures: CleanText.tabular,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
