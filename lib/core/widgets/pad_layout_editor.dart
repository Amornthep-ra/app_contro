import 'package:flutter/widgets.dart';

import '../ui/gamepad_edit_metrics.dart';
import 'gamepad_edit_shared.dart';
import 'pad_edit_rules.dart';

/// The controls on one pad and where they are, with everything the layout
/// editor does to them: select, lock, resize, add, remove, undo.
///
/// It only holds the state. The page calls these inside its `setState`,
/// saves the result under its own keys and shows the warnings; nothing here
/// talks to the robot or to storage.
class PadLayoutEditor {
  PadLayoutEditor({
    required this.rules,
    required this.defaultLayout,
    required this.defaultActive,
    List<String> Function(Set<String> active)? order,
  }) : active = Set.of(defaultActive),
       _order = order ?? ((active) => active.toList());

  final PadEditRules rules;

  /// Where controls [ids] go on a pad nobody has changed.
  final Map<String, GamepadButtonLayout> Function(Size panel, List<String> ids)
  defaultLayout;

  /// The controls on a pad nobody has changed.
  final Set<String> defaultActive;

  /// The order controls are drawn and placed in.
  final List<String> Function(Set<String> active) _order;

  /// The controls on the pad now.
  Set<String> active;

  /// Where they are. A control that is missing sits at its default spot.
  Map<String, GamepadButtonLayout> layout = {};

  final Set<String> locked = {};
  String? selectedId;

  /// The pad's size when it was last drawn.
  Size? panel;

  final _history = GamepadEditHistory<_PadSnapshot>();

  bool get canUndo => _history.canUndo;
  bool get canRedo => _history.canRedo;
  bool get selectedLocked => locked.contains(selectedId);

  /// [active] in drawing order.
  List<String> get ids => _order(active);

  /// Replaces what is on the pad, e.g. with a saved layout.
  void show(Map<String, GamepadButtonLayout> layout, Set<String> active) {
    this.active = active;
    this.layout = layout..removeWhere((id, _) => !active.contains(id));
    locked.clear();
    selectedId = null;
  }

  _PadSnapshot get _snapshot => _PadSnapshot(
    layout: cloneGamepadLayout(layout),
    active: Set.of(active),
    locked: Set.of(locked),
    selectedId: selectedId,
  );

  void _restore(_PadSnapshot snapshot) {
    active = Set.of(snapshot.active);
    layout = cloneGamepadLayout(snapshot.layout)
      ..removeWhere((id, _) => !active.contains(id));
    locked
      ..clear()
      ..addAll(snapshot.locked.where(layout.containsKey));
    selectedId = active.contains(snapshot.selectedId)
        ? snapshot.selectedId
        : null;
  }

  /// Remembers the pad as it is, for [undo]. Call before a change.
  void remember() => _history.push(_snapshot);

  void undo() {
    if (canUndo) _restore(_history.undo(_snapshot));
  }

  void redo() {
    if (canRedo) _restore(_history.redo(_snapshot));
  }

  /// Locks the selected control where it is, or lets it move again.
  /// Remembers the pad first.
  void toggleSelectedLock() {
    final id = selectedId;
    if (id == null) return;
    remember();
    if (!locked.remove(id)) locked.add(id);
  }

  /// Makes the selected control [delta] bigger or smaller; null when none
  /// is selected or it is locked. Remembers the pad first.
  PadResizeResult? resizeSelected(double delta) {
    final id = selectedId;
    final panel = this.panel;
    if (id == null || selectedLocked || panel == null) return null;
    if (layout[id] == null) return null;
    final (result, next) = rules.resize(id, delta, panel, layout);
    if (next != null) {
      remember();
      layout = {...layout, id: next};
    }
    return result;
  }

  /// Puts [id] on the pad at the free spot nearest to its default one, so
  /// it never lands on a control that was moved there.
  void add(String id) {
    final panel = this.panel;
    if (panel == null) {
      active.add(id);
      return;
    }
    // Default spots depend on which controls are on the pad: keep the ones
    // already there where they are.
    final before = defaultLayout(panel, ids);
    layout = {
      for (final other in ids)
        if (before[other] != null) other: before[other]!,
      ...layout,
    };
    active.add(id);
    final wanted = defaultLayout(panel, ids)[id];
    if (wanted != null) {
      layout[id] = rules.freeSpot(id, wanted, panel, layout);
    }
  }

  void remove(String id) {
    active.remove(id);
    layout.remove(id);
    locked.remove(id);
    if (selectedId == id) selectedId = null;
  }

  /// Puts [id] where [old] was, and takes [old] off the pad.
  void replace(String old, String id) {
    final panel = this.panel;
    final spot =
        layout[old] ?? (panel == null ? null : defaultLayout(panel, ids)[old]);
    final wasSelected = selectedId == old;
    remove(old);
    active.add(id);
    if (spot != null) layout[id] = spot;
    if (wasSelected) selectedId = id;
  }

  /// Back to the pad nobody has changed.
  void reset() => show({}, Set.of(defaultActive));

  /// What to draw on a pad of [size]: every control, moved into place where
  /// a layout from another screen would put it past the edge or on another
  /// one. Controls in [order] keep their spots before later ones, and ones
  /// the user placed before the rest.
  Map<String, GamepadButtonLayout> fitted(Size size, {List<String>? order}) {
    final ids = this.ids;
    return rules.fit(
      size,
      GamepadEditMetrics.savedFirst(order ?? ids, layout.containsKey),
      {...defaultLayout(size, ids), ...layout},
    );
  }
}

@immutable
class _PadSnapshot {
  const _PadSnapshot({
    required this.layout,
    required this.active,
    required this.locked,
    required this.selectedId,
  });

  final Map<String, GamepadButtonLayout> layout;
  final Set<String> active;
  final Set<String> locked;
  final String? selectedId;
}
