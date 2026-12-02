import 'dart:async';

import 'package:flutter/material.dart';

import '../ui/clean_palette.dart';
import '../ui/clean_tokens.dart';
import 'clean_widgets.dart';

const int controlPresetSlotCount = 5;

class ControlPresetSlot {
  const ControlPresetSlot({
    required this.slot,
    required this.name,
    required this.hasData,
  });

  final int slot;
  final String name;
  final bool hasData;
}

typedef ControlPresetSave =
    FutureOr<ControlPresetSlot?> Function(ControlPresetSlot slot);
typedef ControlPresetLoad = FutureOr<void> Function(ControlPresetSlot slot);
typedef ControlPresetClear =
    FutureOr<ControlPresetSlot> Function(ControlPresetSlot slot);

/// Words of the Saved layouts dialog, shared with tests.
abstract final class ControlPresetText {
  static const title = 'Saved layouts';
  static const hint = 'Save your buttons. Use them again later.';
  static const empty = 'Empty';
  static const use = 'Use';
  static const save = 'Save';
  static const saveHere = 'Save here';
  static const delete = 'Delete';
  static const close = 'Close';
}

/// Below this dialog height (a phone held sideways) the hint under the
/// title is left out so more rows show.
const double _shortBelowHeight = 480;

/// A row keeps its name and buttons on one line from this width (at text
/// scale 1); narrower rows put the buttons under the name.
const double _oneLineFromWidth = 440;

Future<void> showControlPresetDialog({
  required BuildContext context,
  required List<ControlPresetSlot> slots,
  required ControlPresetSave onSave,
  required ControlPresetLoad onLoad,
  required ControlPresetClear onClear,
  String title = ControlPresetText.title,
  String hint = ControlPresetText.hint,
  Future<bool> Function(ControlPresetSlot slot)? confirmUse,
}) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: false,
    barrierLabel: ControlPresetText.close,
    barrierColor: CleanPalette.ink.withValues(alpha: 0.32),
    transitionDuration: const Duration(milliseconds: 180),
    // showGeneralDialog has no Material, so text would fall back to the
    // framework's monospace error style; this gives it the app's theme font.
    pageBuilder: (context, _, __) => Material(
      type: MaterialType.transparency,
      child: _ControlPresetDialog(
        title: title,
        hint: hint,
        confirmUse: confirmUse,
        slots: slots,
        onSave: onSave,
        onLoad: onLoad,
        onClear: onClear,
      ),
    ),
    transitionBuilder: (context, animation, _, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.96, end: 1).animate(curved),
          child: child,
        ),
      );
    },
  );
}

enum _SlotAction { use, save, delete }

class _ControlPresetDialog extends StatefulWidget {
  const _ControlPresetDialog({
    required this.title,
    required this.hint,
    required this.confirmUse,
    required this.slots,
    required this.onSave,
    required this.onLoad,
    required this.onClear,
  });

  final String title;
  final String hint;

  /// Asked before Use; false keeps the dialog open and loads nothing.
  final Future<bool> Function(ControlPresetSlot slot)? confirmUse;
  final List<ControlPresetSlot> slots;
  final ControlPresetSave onSave;
  final ControlPresetLoad onLoad;
  final ControlPresetClear onClear;

  @override
  State<_ControlPresetDialog> createState() => _ControlPresetDialogState();
}

class _ControlPresetDialogState extends State<_ControlPresetDialog> {
  late Map<int, ControlPresetSlot> _slots;
  final Map<int, _SlotAction> _busy = <int, _SlotAction>{};

  /// A confirmUse question is open.
  bool _confirming = false;

  @override
  void initState() {
    super.initState();
    _slots = {for (final slot in widget.slots) slot.slot: slot};
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final short = constraints.maxHeight < _shortBelowHeight;
          final margin = short ? CleanSpace.sm : CleanSpace.lg;
          return Center(
            child: Padding(
              padding: EdgeInsets.all(margin),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: CleanSpace.contentMaxWidth,
                ),
                child: Material(
                  color: CleanPalette.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(CleanRadius.xl),
                    side: const BorderSide(color: CleanPalette.border),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      CleanSpace.lg,
                      short ? CleanSpace.sm : CleanSpace.lg,
                      CleanSpace.sm,
                      short ? CleanSpace.xs : CleanSpace.sm,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _DialogHeader(
                          title: widget.title,
                          hint: widget.hint,
                          showHint: !short,
                          onClose: () => Navigator.of(context).pop(),
                        ),
                        SizedBox(height: short ? CleanSpace.xs : CleanSpace.sm),
                        const Divider(
                          height: 1,
                          thickness: 1,
                          color: CleanPalette.border,
                        ),
                        Flexible(child: _buildList()),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildList() {
    final rows = <Widget>[];
    for (final listed in widget.slots) {
      final slot = _slots[listed.slot];
      if (slot == null) continue;
      if (rows.isNotEmpty) rows.add(const _RowDivider());
      rows.add(
        _PresetRow(
          slot: slot,
          busy: _busy[slot.slot],
          onUse: () => _run(slot, _SlotAction.use),
          onSave: () => _run(slot, _SlotAction.save),
          onDelete: () => _run(slot, _SlotAction.delete),
        ),
      );
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.only(right: CleanSpace.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: rows,
      ),
    );
  }

  Future<void> _run(ControlPresetSlot slot, _SlotAction action) async {
    // One action at a time in the whole dialog: two quick Use taps would
    // each pop, and the second would close the control page under it.
    if (_busy.isNotEmpty || _confirming) return;
    final confirmUse = widget.confirmUse;
    if (action == _SlotAction.use && confirmUse != null) {
      // Asked before Use spins. Two taps in one frame would otherwise open
      // two questions, and Use's pop would close the wrong one.
      _confirming = true;
      try {
        if (!await confirmUse(slot) || !mounted) return;
      } finally {
        _confirming = false;
      }
    }
    setState(() => _busy[slot.slot] = action);
    try {
      switch (action) {
        case _SlotAction.use:
          await widget.onLoad(slot);
          if (mounted) Navigator.of(context).pop();
        case _SlotAction.save:
          final updated = await widget.onSave(slot);
          if (updated != null && mounted) {
            setState(() => _slots[slot.slot] = updated);
          }
        case _SlotAction.delete:
          final updated = await widget.onClear(slot);
          if (mounted) setState(() => _slots[slot.slot] = updated);
      }
    } finally {
      if (mounted) setState(() => _busy.remove(slot.slot));
    }
  }
}

class _DialogHeader extends StatelessWidget {
  const _DialogHeader({
    required this.title,
    required this.hint,
    required this.showHint,
    required this.onClose,
  });

  final String title;
  final String hint;
  final bool showHint;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const CleanIconWell(icon: Icons.bookmarks_outlined, size: 40),
        const SizedBox(width: CleanSpace.md),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: CleanText.title),
              if (showHint) ...[
                const SizedBox(height: CleanSpace.xxs),
                Text(hint, style: CleanText.bodySmall),
              ],
            ],
          ),
        ),
        const SizedBox(width: CleanSpace.xs),
        CleanTextButton(
          label: ControlPresetText.close,
          icon: Icons.close_rounded,
          onPressed: onClose,
        ),
      ],
    );
  }
}

class _RowDivider extends StatelessWidget {
  const _RowDivider();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.only(left: 44),
      child: Divider(height: 1, thickness: 1, color: CleanPalette.border),
    );
  }
}

class _PresetRow extends StatelessWidget {
  const _PresetRow({
    required this.slot,
    required this.busy,
    required this.onUse,
    required this.onSave,
    required this.onDelete,
  });

  final ControlPresetSlot slot;
  final _SlotAction? busy;
  final VoidCallback onUse;
  final VoidCallback onSave;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final saved = slot.hasData;
    final idle = busy == null;
    final name = Text(
      saved ? slot.name : ControlPresetText.empty,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: saved
          ? CleanText.headline
          : CleanText.headline.copyWith(
              color: CleanPalette.inkMuted,
              fontWeight: FontWeight.w500,
            ),
    );
    final actions = <Widget>[
      if (saved)
        _RowButton(
          label: ControlPresetText.use,
          primary: true,
          // Save and Delete open a question first, so only Use spins.
          busy: busy == _SlotAction.use,
          onPressed: idle ? onUse : null,
        ),
      _RowButton(
        label: saved ? ControlPresetText.saveHere : ControlPresetText.save,
        primary: !saved,
        busy: false,
        onPressed: idle ? onSave : null,
      ),
      if (saved)
        _RowButton(
          label: ControlPresetText.delete,
          tone: CleanPalette.danger,
          busy: false,
          onPressed: idle ? onDelete : null,
        ),
    ];
    final number = _SlotNumber(slot.slot, saved: saved);
    return LayoutBuilder(
      builder: (context, constraints) {
        final scale = MediaQuery.textScalerOf(context).scale(1);
        final oneLine =
            constraints.maxWidth >= _oneLineFromWidth * scale.clamp(1, 3);
        if (oneLine) {
          return ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 60),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: CleanSpace.xs),
              child: Row(
                children: [
                  number,
                  const SizedBox(width: CleanSpace.md),
                  Expanded(child: name),
                  const SizedBox(width: CleanSpace.sm),
                  for (final (i, button) in actions.indexed) ...[
                    if (i > 0) const SizedBox(width: CleanSpace.sm),
                    button,
                  ],
                ],
              ),
            ),
          );
        }
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: CleanSpace.md),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              number,
              const SizedBox(width: CleanSpace.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 32),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: name,
                      ),
                    ),
                    const SizedBox(height: CleanSpace.xs),
                    Wrap(
                      spacing: CleanSpace.sm,
                      runSpacing: CleanSpace.sm,
                      children: actions,
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// The slot's number in a round well: ink when something is saved there.
class _SlotNumber extends StatelessWidget {
  const _SlotNumber(this.number, {required this.saved});

  final int number;
  final bool saved;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 32,
      height: 32,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: saved ? CleanPalette.ink : CleanPalette.well,
      ),
      child: Text(
        '$number',
        textScaler: TextScaler.noScaling,
        style: TextStyle(
          color: saved ? Colors.white : CleanPalette.inkSoft,
          fontSize: 14,
          fontWeight: FontWeight.w700,
          fontFeatures: CleanText.tabular,
        ),
      ),
    );
  }
}

/// A word-only pill in a 48 px target: ink for the main action of the row,
/// white with a hairline otherwise.
class _RowButton extends StatelessWidget {
  const _RowButton({
    required this.label,
    required this.onPressed,
    required this.busy,
    this.primary = false,
    this.tone = CleanPalette.ink,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool busy;
  final bool primary;
  final Color tone;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final background = primary
        ? (enabled || busy
              ? CleanPalette.ink
              : CleanPalette.ink.withValues(alpha: .35))
        : CleanPalette.surface;
    final foreground = primary
        ? Colors.white
        : (enabled || busy ? tone : CleanPalette.inkMuted);
    final text = Text(
      label,
      maxLines: 1,
      style: CleanText.button.copyWith(color: foreground, fontSize: 15),
    );
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      // The whole 48 px slot takes taps; the pill drawn inside is 40 px.
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onPressed,
          customBorder: const StadiumBorder(),
          splashColor: foreground.withValues(alpha: .12),
          highlightColor: foreground.withValues(alpha: .06),
          child: SizedBox(
            height: CleanSpace.minTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: CleanSpace.xs),
              child: Ink(
                decoration: ShapeDecoration(
                  color: background,
                  shape: StadiumBorder(
                    side: primary
                        ? BorderSide.none
                        : const BorderSide(color: CleanPalette.border),
                  ),
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 64),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    // The word keeps its width while the spinner shows.
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Opacity(opacity: busy ? 0 : 1, child: text),
                        if (busy)
                          SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: foreground,
                            ),
                          ),
                      ],
                    ),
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
