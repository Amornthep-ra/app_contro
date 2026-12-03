import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// How many Saved layouts each pad has.
const int controlPresetSlotCount = 5;

/// The saved layout presets of one control page, kept in SharedPreferences
/// under `<prefix>_preset_<slot>` (slots 1 to [controlPresetSlotCount]).
///
/// Each preset is a JSON object; the page decides what it holds. An
/// optional `name` is stored with it.
class ControlPresetStore {
  const ControlPresetStore(this.prefix);

  /// Key prefix of the page: `gp4`, `gp8` or `joy`.
  final String prefix;

  String keyFor(int slot) {
    RangeError.checkValueInInterval(slot, 1, controlPresetSlotCount, 'slot');
    return '${prefix}_preset_$slot';
  }

  /// Saves [data] in [slot], with [name] when it is not blank.
  Future<void> save(int slot, Map<String, Object> data, {String? name}) async {
    final stored = <String, Object>{...data};
    final trimmed = (name ?? '').trim();
    if (trimmed.isNotEmpty) stored['name'] = trimmed;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(keyFor(slot), jsonEncode(stored));
  }

  /// The preset in [slot], or null when the slot is empty or what is
  /// stored there is not a JSON object.
  Future<Map<String, Object?>?> load(int slot) async {
    final prefs = await SharedPreferences.getInstance();
    return _decode(prefs.getString(keyFor(slot)) ?? '');
  }

  /// Every slot, first to last: whether something is stored there, and its
  /// name (null when it has none).
  Future<List<({bool used, String? name})>> slots() async {
    final prefs = await SharedPreferences.getInstance();
    return [
      for (var slot = 1; slot <= controlPresetSlotCount; slot++)
        _describe(prefs.getString(keyFor(slot)) ?? ''),
    ];
  }

  Future<void> delete(int slot) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(keyFor(slot));
  }

  static ({bool used, String? name}) _describe(String raw) {
    final name = switch (_decode(raw)?['name']) {
      final String name when name.trim().isNotEmpty => name.trim(),
      _ => null,
    };
    return (used: raw.isNotEmpty, name: name);
  }

  static Map<String, Object?>? _decode(String raw) {
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map ? Map<String, Object?>.from(decoded) : null;
    } on FormatException {
      return null;
    }
  }
}
