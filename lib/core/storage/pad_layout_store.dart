import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../widgets/gamepad_edit_shared.dart';
import 'control_preset_store.dart';

/// The controls on a pad and where they are. A control missing from
/// [layout] sits at its default spot.
typedef SavedPad = ({
  Map<String, GamepadButtonLayout> layout,
  Set<String> active,
});

/// Controls whose ids are stored together in one list.
@immutable
class PadStoreGroup {
  const PadStoreGroup({
    required this.prefsKey,
    required this.presetKey,
    required this.ids,
    Set<String>? defaultIds,
  }) : defaultIds = defaultIds ?? ids;

  /// SharedPreferences key of the ids on the pad.
  final String prefsKey;

  /// Key of the same list inside a Saved layout.
  final String presetKey;

  /// Every control of the group, and the ones on a pad nobody has changed.
  final Set<String> ids;
  final Set<String> defaultIds;
}

/// Loads and saves one pad's layout and its Saved layouts.
///
/// Users' layouts live under these keys in this format: changing either
/// loses them (see test/pad_layout_storage_test.dart).
class PadLayoutStore {
  const PadLayoutStore({
    required this.layoutKey,
    required this.groups,
    required this.presets,
    required this.minSize,
    required this.maxSize,
    required this.defaultSize,
    this.oldHalfKeys,
    this.allowed,
  });

  /// SharedPreferences key of the positions.
  final String layoutKey;
  final List<PadStoreGroup> groups;
  final ControlPresetStore presets;

  /// Sizes a stored control may have, and the one used when it has none.
  final double minSize;
  final double maxSize;
  final double defaultSize;

  /// Left / right half layouts saved before [layoutKey] existed; read when
  /// [layoutKey] is missing.
  final (String left, String right)? oldHalfKeys;

  /// Drops controls that cannot be on the pad together.
  final Set<String> Function(Set<String> active)? allowed;

  Future<SavedPad> load() async {
    final prefs = await SharedPreferences.getInstance();
    String? read(String key) {
      final raw = prefs.getString(key);
      return raw == null || raw.isEmpty ? null : raw;
    }

    final raw = read(layoutKey);
    return (
      layout: raw != null ? _decode(raw) : _oldHalves(read),
      active: _active((group) {
        final ids = read(group.prefsKey);
        return ids == null ? group.defaultIds : decodeGamepadIdList(ids);
      }),
    );
  }

  /// Saves [layout] and the controls [ids] that are on the pad.
  Future<void> save(
    Map<String, GamepadButtonLayout> layout,
    List<String> ids,
  ) async {
    // Read now: the pad may change before the phone answers.
    final texts = {
      layoutKey: jsonEncode(encodeGamepadLayout(layout)),
      for (final group in groups)
        group.prefsKey: jsonEncode(_idsOf(group, ids)),
    };
    final prefs = await SharedPreferences.getInstance();
    // All at once: a save and a clear must not mix.
    await Future.wait([
      for (final MapEntry(:key, :value) in texts.entries)
        prefs.setString(key, value),
    ]);
  }

  /// Forgets the saved pad, so the default one comes back. Saved layouts
  /// stay.
  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    final keys = [
      layoutKey,
      '${layoutKey}_start_stop', // from older versions
      ?oldHalfKeys?.$1,
      ?oldHalfKeys?.$2,
      for (final group in groups) group.prefsKey,
    ];
    await Future.wait(keys.map(prefs.remove));
  }

  /// Saves the pad in Saved layouts [slot], with [extra] values of the page.
  Future<void> savePreset(
    int slot,
    Map<String, GamepadButtonLayout> layout,
    List<String> ids, {
    String? name,
    Map<String, Object> extra = const {},
  }) => presets.save(slot, {
    'layout': encodeGamepadLayout(layout),
    for (final group in groups) group.presetKey: _idsOf(group, ids),
    ...extra,
  }, name: name);

  /// The pad in Saved layouts [slot] and everything stored with it; null
  /// when the slot is empty. What it does not say stays as it is [now].
  Future<({SavedPad pad, Map<String, Object?> data})?> loadPreset(
    int slot, {
    required SavedPad Function() now,
  }) async {
    final data = await presets.load(slot);
    if (data == null) return null;
    final current = now();
    final layout = data['layout'];
    return (
      pad: (
        layout: layout is Map ? _decode(jsonEncode(layout)) : current.layout,
        active: _active(
          (group) => switch (data[group.presetKey]) {
            final List ids => ids.map((id) => id.toString()),
            _ => current.active,
          },
        ),
      ),
      data: data,
    );
  }

  static List<String> _idsOf(PadStoreGroup group, List<String> ids) =>
      ids.where(group.ids.contains).toList();

  /// The controls on the pad: each group keeps to its own, and an empty pad
  /// becomes the default one.
  Set<String> _active(Iterable<String> Function(PadStoreGroup group) idsOf) {
    final ids = {
      for (final group in groups) ...idsOf(group).where(group.ids.contains),
    };
    final active = allowed?.call(ids) ?? ids;
    return active.isNotEmpty
        ? active
        : {for (final group in groups) ...group.defaultIds};
  }

  Map<String, GamepadButtonLayout> _decode(String raw) => decodeGamepadLayout(
    raw,
    minSize: (_) => minSize,
    maxSize: (_) => maxSize,
    defaultSize: defaultSize,
  );

  Map<String, GamepadButtonLayout> _oldHalves(
    String? Function(String key) read,
  ) {
    final keys = oldHalfKeys;
    if (keys == null) return {};
    return {
      for (final (key, left) in [(keys.$1, 0.0), (keys.$2, 0.5)])
        if (read(key) case final raw?)
          for (final MapEntry(key: id, value: at) in _decode(raw).entries)
            id: GamepadButtonLayout(left + at.cx / 2, at.cy, at.size),
    };
  }
}
