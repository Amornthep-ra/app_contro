import 'package:flutter/material.dart';

import '../storage/control_preset_store.dart';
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

/// Opens the preset dialog of a control page whose presets are kept in
/// [store]. Saving asks for a name first;
/// Delete asks first, then removes the stored preset. The page saves and
/// loads its own data.
Future<void> showControlPresetSheet({
  required BuildContext context,
  required ControlPresetStore store,
  required Future<void> Function(int slot, String name) onSave,
  required Future<void> Function(int slot) onLoad,
}) async {
  final saved = await store.slots();
  if (!context.mounted) return;

  await showControlPresetDialog(
    context: context,
    slots: [
      for (final (index, (:used, :name)) in saved.indexed)
        ControlPresetSlot(
          slot: index + 1,
          name: name ?? defaultControlPresetName(index + 1),
          hasData: used,
        ),
    ],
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
      await store.delete(slot.slot);
      return ControlPresetSlot(
        slot: slot.slot,
        name: defaultControlPresetName(slot.slot),
        hasData: false,
      );
    },
  );
}
