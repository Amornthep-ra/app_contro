import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ui/gamepad_components.dart';
import 'clean_chrome.dart';
import 'control_preset_dialog.dart';
import 'layout_name_dialog.dart';

/// Name shown for a saved layout that has no name of its own (saved by an
/// older version of the app).
String defaultControlPresetName(int slot) => 'Layout $slot';

final RegExp _presetAllowedPattern = RegExp(r'^[A-Za-z0-9 _-]+$');
final RegExp _presetRequiredChars = RegExp(r'[A-Za-z0-9]');

/// Error text for a preset name the user typed, or null when it is fine.
String? validateControlPresetName(String raw) {
  final value = raw.trim();
  if (value.isEmpty) {
    return 'Type a name.';
  }
  if (!_presetAllowedPattern.hasMatch(value)) {
    return 'Use only letters, numbers, spaces, - and _.';
  }
  if (!_presetRequiredChars.hasMatch(value)) {
    return 'Add a letter or number.';
  }
  return null;
}

/// The `name` stored in a saved preset's JSON, or null if it has none.
String? readControlPresetName(String raw) {
  try {
    final obj = jsonDecode(raw);
    if (obj is! Map) return null;
    final name = obj['name'];
    if (name is String && name.trim().isNotEmpty) return name.trim();
  } catch (_) {}
  return null;
}

/// Opens the preset dialog of a control page whose presets are stored in
/// SharedPreferences under [presetKey]. Saving asks for a name first;
/// Delete asks first, then removes the stored preset. The page saves and
/// loads its own data.
Future<void> showControlPresetSheet({
  required BuildContext context,
  required String Function(int slot) presetKey,
  required Future<void> Function(int slot, String name) onSave,
  required Future<void> Function(int slot) onLoad,
}) async {
  final prefs = await SharedPreferences.getInstance();
  if (!context.mounted) return;
  ControlPresetSlot makeSlot(int slot) {
    final raw = prefs.getString(presetKey(slot)) ?? '';
    return ControlPresetSlot(
      slot: slot,
      name: readControlPresetName(raw) ?? defaultControlPresetName(slot),
      hasData: raw.isNotEmpty,
    );
  }

  await showControlPresetDialog(
    context: context,
    slots: List<ControlPresetSlot>.generate(
      controlPresetSlotCount,
      (index) => makeSlot(index + 1),
    ),
    onSave: (slot) async {
      gamepadBuzz();
      final name = await showLayoutNameDialog(
        context: context,
        currentName: slot.hasData ? slot.name : null,
        validator: validateControlPresetName,
      );
      if (name == null) return null;
      await onSave(slot.slot, name);
      final trimmed = name.trim();
      return ControlPresetSlot(
        slot: slot.slot,
        name: trimmed.isEmpty ? defaultControlPresetName(slot.slot) : trimmed,
        hasData: true,
      );
    },
    onLoad: (slot) async {
      gamepadBuzz();
      await onLoad(slot.slot);
    },
    onClear: (slot) async {
      final sure = await showCleanConfirmDialog(
        context: context,
        title: 'Delete this layout?',
        message: '"${slot.name}" will be deleted. You cannot get it back.',
        confirmLabel: ControlPresetText.delete,
        icon: Icons.delete_outline_rounded,
        destructive: true,
      );
      if (!sure) return slot;
      gamepadBuzz();
      await prefs.remove(presetKey(slot.slot));
      return ControlPresetSlot(
        slot: slot.slot,
        name: defaultControlPresetName(slot.slot),
        hasData: false,
      );
    },
  );
}
