import 'dart:async';

import 'package:flutter/material.dart';

import '../ui/clean_palette.dart';
import '../ui/gamepad_components.dart';
import 'clean_chrome.dart';
import 'gamepad_app_bar.dart';
import 'gamepad_edit_shared.dart';

/// The one-row layout editor toolbar of the control pages, in groups:
/// [Done] | [Buttons] | [Lock − +] | [Grid] | [Undo Redo] | [Reset Delete].
///
/// Clean style: Done is an ink capsule with its word, the other tools are
/// 44 px white discs (48 px slots) with ink icons; only Delete is red.
class GamepadEditToolbar extends StatelessWidget {
  /// Key of the Buttons tool (tests and per-mode menus find it by this).
  final Key buttonsKey;

  /// Whether a control is selected, and whether that one is locked.
  final bool hasSelection;
  final bool selectedLocked;

  final bool showGrid;
  final bool canUndo;
  final bool canRedo;

  /// Buzz on every tool. When false only Buttons buzzes (4 BTN).
  final bool buzzOnTap;

  final VoidCallback onDone;
  final VoidCallback onButtons;
  final VoidCallback onToggleLock;
  final ValueChanged<double> onChangeSize;
  final VoidCallback onToggleGrid;
  final VoidCallback onUndo;
  final VoidCallback onRedo;
  final VoidCallback onReset;
  final VoidCallback onDelete;

  /// Size step of the -/+ tools (factor of the control's base size).
  static const sizeStep = 0.05;

  /// Number of tools (the app bar sizes itself from it).
  static const toolCount = 10;

  /// Gaps inside a group and between groups, roomy first, then tight.
  static const roomyGaps = (inside: 6.0, between: 16.0);
  static const tightGaps = (inside: 4.0, between: 10.0);

  const GamepadEditToolbar({
    super.key,
    required this.buttonsKey,
    required this.hasSelection,
    required this.selectedLocked,
    required this.showGrid,
    required this.canUndo,
    required this.canRedo,
    required this.buzzOnTap,
    required this.onDone,
    required this.onButtons,
    required this.onToggleLock,
    required this.onChangeSize,
    required this.onToggleGrid,
    required this.onUndo,
    required this.onRedo,
    required this.onReset,
    required this.onDelete,
  });

  /// Reset puts every button back where it started, so it asks first
  /// (Undo can still bring the old layout back).
  Future<void> _confirmReset(BuildContext context) async {
    final confirmed = await showCleanConfirmDialog(
      context: context,
      title: resetTitle,
      message: resetMessage,
      confirmLabel: 'Reset',
      icon: Icons.restart_alt,
      destructive: true,
    );
    if (confirmed && context.mounted) onReset();
  }

  static const resetTitle = 'Put everything back?';
  static const resetMessage = 'Everything goes back to where it started.';

  @override
  Widget build(BuildContext context) {
    final sizeEnabled = hasSelection && !selectedLocked;
    VoidCallback tap(VoidCallback action) {
      if (!buzzOnTap) return action;
      return () {
        gamepadBuzz();
        action();
      };
    }

    GamepadEditToolButton tool(
      IconData icon,
      String label,
      VoidCallback? onTap, {
      Key? key,
      bool active = false,
      bool danger = false,
    }) => GamepadEditToolButton(
      key: key,
      icon: icon,
      label: label,
      onTap: onTap,
      active: active,
      danger: danger,
    );

    final groups = <List<Widget>>[
      // Done is filled in below: it may drop its word on narrow screens.
      const [],
      [
        // Show or hide controls, e.g. bring back one that was deleted
        // without resetting the whole layout.
        tool(Icons.videogame_asset_outlined, 'Buttons', () {
          gamepadBuzz();
          onButtons();
        }, key: buttonsKey),
      ],
      [
        tool(
          selectedLocked ? Icons.lock_rounded : Icons.lock_open_rounded,
          gamepadEditLockLabel(locked: selectedLocked),
          hasSelection ? tap(onToggleLock) : null,
          active: selectedLocked,
        ),
        tool(
          Icons.remove,
          'Decrease size',
          sizeEnabled ? tap(() => onChangeSize(-sizeStep)) : null,
        ),
        tool(
          Icons.add,
          'Increase size',
          sizeEnabled ? tap(() => onChangeSize(sizeStep)) : null,
        ),
      ],
      [
        tool(
          showGrid ? Icons.grid_on_rounded : Icons.grid_off_rounded,
          'Grid',
          tap(onToggleGrid),
          active: showGrid,
        ),
      ],
      [
        tool(Icons.undo_rounded, 'Undo', canUndo ? tap(onUndo) : null),
        tool(Icons.redo_rounded, 'Redo', canRedo ? tap(onRedo) : null),
      ],
      [
        tool(
          Icons.restart_alt,
          'Reset',
          tap(() => unawaited(_confirmReset(context))),
        ),
        tool(
          Icons.delete_outline,
          'Delete',
          hasSelection ? tap(onDelete) : null,
          danger: true,
        ),
      ],
    ];

    final textScale = MediaQuery.textScalerOf(context).scale(1);
    return LayoutBuilder(
      builder: (context, constraints) {
        // Same height as before, so the editor's pad keeps the driving
        // pad's size (see gamepadEditorTopInset).
        final slotHeight = GamepadToolbarLayout.calculate(
          width: constraints.maxWidth,
          itemCount: toolCount,
          textScaleFactor: textScale,
          singleRow: true,
        ).itemHeight;
        final available = constraints.maxWidth - 24;
        final doneWide = GamepadEditDoneButton.wideWidth(context);
        double widthFor(double doneWidth, ({double inside, double between}) g) {
          var total = doneWidth + (groups.length - 1) * g.between;
          for (final group in groups.skip(1)) {
            total += group.length * kMinInteractiveDimension;
            total += (group.length - 1) * g.inside;
          }
          return total;
        }

        var gaps = roomyGaps;
        var showWord = true;
        if (widthFor(doneWide, roomyGaps) > available) {
          gaps = tightGaps;
          showWord = widthFor(doneWide, tightGaps) <= available;
        }
        final doneWidth = showWord ? doneWide : kMinInteractiveDimension;

        var index = 0;
        Widget slot(double width, Widget child) => SizedBox(
          key: ValueKey('gamepad-toolbar-slot-${index++}'),
          width: width,
          height: slotHeight,
          child: Center(child: child),
        );

        final children = <Widget>[];
        for (var g = 0; g < groups.length; g++) {
          if (g > 0) children.add(SizedBox(width: gaps.between));
          if (g == 0) {
            children.add(
              slot(
                doneWidth,
                GamepadEditDoneButton(showLabel: showWord, onTap: tap(onDone)),
              ),
            );
            continue;
          }
          final group = groups[g];
          for (var i = 0; i < group.length; i++) {
            if (i > 0) children.add(SizedBox(width: gaps.inside));
            children.add(slot(kMinInteractiveDimension, group[i]));
          }
        }
        return Center(
          child: Row(mainAxisSize: MainAxisSize.min, children: children),
        );
      },
    );
  }
}

/// Done in the layout editor: an ink capsule "✓ Done" (or a 48 px ✓ circle
/// when the toolbar is narrow). The whole slot takes the tap.
class GamepadEditDoneButton extends StatelessWidget {
  const GamepadEditDoneButton({
    super.key,
    required this.onTap,
    this.showLabel = true,
  });

  final VoidCallback onTap;
  final bool showLabel;

  static const label = 'Done';

  static TextStyle textStyle(BuildContext context) =>
      (Theme.of(context).textTheme.bodyMedium ?? const TextStyle()).copyWith(
        fontSize: 14,
        fontWeight: FontWeight.w700,
        height: 1,
        letterSpacing: 0,
        color: Colors.white,
      );

  /// Width of the capsule with its word: 14 px padding, ✓ (18), 6 px gap.
  static double wideWidth(BuildContext context) {
    final painter = TextPainter(
      text: TextSpan(text: label, style: textStyle(context)),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
      maxLines: 1,
    )..layout();
    final width = 14 + 18 + 6 + painter.width + 14;
    painter.dispose();
    return width.ceilToDouble();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Tooltip(
        message: label,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: SizedBox(
            height: kMinInteractiveDimension,
            child: Center(
              child: Material(
                color: CleanPalette.ink,
                shape: const StadiumBorder(),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: onTap,
                  splashColor: Colors.white.withValues(alpha: .18),
                  highlightColor: Colors.white.withValues(alpha: .08),
                  child: SizedBox(
                    height: 44,
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: showLabel ? 14 : 13,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.done_rounded,
                            size: 18,
                            color: Colors.white,
                          ),
                          if (showLabel) ...[
                            const SizedBox(width: 6),
                            MediaQuery.withClampedTextScaling(
                              maxScaleFactor: 1.3,
                              child: Text(
                                label,
                                maxLines: 1,
                                softWrap: false,
                                style: textStyle(context),
                              ),
                            ),
                          ],
                        ],
                      ),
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

/// One round tool of the layout editor: a 44 px white disc with a hairline
/// and an ink icon, inside a 48 px target that takes taps over its whole
/// slot. [active] (Grid on, locked) = ink ring on a grey disc; disabled =
/// grey icon; [danger] = red icon (Delete).
class GamepadEditToolButton extends StatelessWidget {
  const GamepadEditToolButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = false,
    this.danger = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool active;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final iconColor = !enabled
        ? CleanPalette.inkMuted
        : danger
        ? CleanPalette.danger
        : CleanPalette.ink;
    return Semantics(
      button: true,
      enabled: enabled,
      toggled: active ? true : null,
      label: label,
      excludeSemantics: true,
      child: Tooltip(
        message: label,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: SizedBox.square(
            dimension: kMinInteractiveDimension,
            child: Center(
              child: Material(
                key: const ValueKey('gamepad-edit-tool-surface'),
                color: active && enabled
                    ? CleanPalette.well
                    : CleanPalette.surface,
                shape: CircleBorder(
                  side: BorderSide(
                    color: active && enabled
                        ? CleanPalette.ink
                        : CleanPalette.border,
                    width: active && enabled ? 1.5 : 1,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: onTap,
                  overlayColor: WidgetStateProperty.resolveWith((states) {
                    if (states.contains(WidgetState.pressed)) {
                      return CleanPalette.ink.withValues(alpha: .08);
                    }
                    return null;
                  }),
                  child: SizedBox.square(
                    dimension: 44,
                    child: Icon(icon, size: 22, color: iconColor),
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
