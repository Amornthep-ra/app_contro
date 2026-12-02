// lib/core/widgets/gamepad_controls_sheet.dart
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../ui/clean_palette.dart';
import '../ui/clean_tokens.dart';
import '../ui/pad_button_face.dart';
import 'clean_widgets.dart';

/// One control the layout editor can show or hide on the pad.
class GamepadControlChoice {
  const GamepadControlChoice({
    required this.id,
    required this.label,
    this.glyph,
    this.icon,
  }) : assert(glyph != null || icon != null);

  final String id;
  final String label;

  /// The button's symbol, drawn as on the pad.
  final PadGlyph? glyph;

  /// Used when there is no symbol (joysticks).
  final IconData? icon;
}

/// A titled group of controls, e.g. "Left pad" or "Joysticks".
class GamepadControlGroup {
  const GamepadControlGroup({required this.title, required this.choices});

  final String title;
  final List<GamepadControlChoice> choices;
}

/// Words of the Buttons sheet, shared with tests.
abstract final class GamepadControlsText {
  static const title = 'Buttons';
  static const hint = 'Tap to show or hide one. Undo brings it back.';
  static const done = 'Done';
  static const onPad = 'On pad';
  static const hidden = 'Hidden';
}

/// Below this screen height (a phone held sideways) the hint and the
/// header icon are left out, so more of the list shows.
const double _shortBelowHeight = 480;

/// Opens the layout editor's "Buttons" sheet, shared by 4 BTN, 8 BTN and
/// Joystick: tap a control to put it on the pad or take it off.
///
/// Changes apply at once ([onToggle]); Undo in the editor brings them back.
/// "Done" or a tap outside closes the sheet.
Future<void> showGamepadControlsSheet({
  required BuildContext context,
  required List<GamepadControlGroup> groups,
  required bool Function(String id) isActive,
  required void Function(String id) onToggle,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: CleanPalette.ink.withValues(alpha: 0.32),
    builder: (context) => GamepadControlsSheet(
      groups: groups,
      isActive: isActive,
      onToggle: onToggle,
    ),
  );
}

class GamepadControlsSheet extends StatefulWidget {
  const GamepadControlsSheet({
    super.key,
    required this.groups,
    required this.isActive,
    required this.onToggle,
  });

  final List<GamepadControlGroup> groups;
  final bool Function(String id) isActive;
  final void Function(String id) onToggle;

  @override
  State<GamepadControlsSheet> createState() => _GamepadControlsSheetState();
}

class _GamepadControlsSheetState extends State<GamepadControlsSheet> {
  void _toggle(String id) {
    widget.onToggle(id);
    // The page owns the state; repaint the tiles from it.
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final landscape = media.size.width > media.size.height;
    final short = media.size.height < _shortBelowHeight;
    // Large text: the icon gives its room to the words.
    final showIcon = !short && media.textScaler.scale(1) <= 1.3;
    // Same rule as the BLE status sheet: header and Done stay put, only the
    // list scrolls, and the sheet never runs off a short landscape screen.
    final maxHeight = math.max(
      0.0,
      math.min(
        media.size.height * (landscape ? 0.85 : 0.6),
        media.size.height - media.padding.vertical - 48,
      ),
    );

    final header = Row(
      children: [
        if (showIcon) ...[
          const CleanIconWell(icon: Icons.tune_rounded, size: 40),
          const SizedBox(width: CleanSpace.md),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                GamepadControlsText.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: CleanText.title,
              ),
              if (!short) ...[
                const SizedBox(height: CleanSpace.xxs),
                const Text(
                  GamepadControlsText.hint,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: CleanText.bodySmall,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: CleanSpace.md),
        CleanPrimaryButton(
          label: GamepadControlsText.done,
          icon: Icons.check_rounded,
          height: CleanSpace.minTap,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );

    final body = LayoutBuilder(
      builder: (context, constraints) {
        // Two columns when there is room, so 8 controls fit without much
        // scrolling on a 360-411 px tall landscape phone.
        const gap = CleanSpace.sm;
        final columns =
            constraints.maxWidth >=
                440 * MediaQuery.textScalerOf(context).scale(1)
            ? 2
            : 1;
        final tileWidth =
            (constraints.maxWidth - gap * (columns - 1)) / columns;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final group in widget.groups) ...[
              Padding(
                padding: const EdgeInsets.only(top: CleanSpace.md),
                child: CleanSectionLabel(group.title.toUpperCase()),
              ),
              Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final choice in group.choices)
                    SizedBox(
                      width: tileWidth,
                      child: _ChoiceTile(
                        choice: choice,
                        active: widget.isActive(choice.id),
                        onTap: () => _toggle(choice.id),
                      ),
                    ),
                ],
              ),
            ],
            const SizedBox(height: CleanSpace.xs),
          ],
        );
      },
    );

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(CleanSpace.md),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Material(
              color: CleanPalette.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(CleanRadius.xl),
                side: const BorderSide(color: CleanPalette.border),
              ),
              clipBehavior: Clip.antiAlias,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  CleanSpace.lg,
                  CleanSpace.sm,
                  CleanSpace.lg,
                  CleanSpace.md,
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: maxHeight),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          margin: const EdgeInsets.only(bottom: CleanSpace.sm),
                          decoration: BoxDecoration(
                            color: CleanPalette.border,
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ),
                      header,
                      const SizedBox(height: CleanSpace.sm),
                      const Divider(
                        height: 1,
                        thickness: 1,
                        color: CleanPalette.border,
                      ),
                      Flexible(
                        child: SingleChildScrollView(
                          // Own ink layer, so tile highlights scroll and
                          // clip with the list.
                          child: Material(
                            type: MaterialType.transparency,
                            child: body,
                          ),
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
    );
  }
}

/// A control in the sheet. On the pad: white with an ink border and an
/// ink "On pad" pill. Hidden: grey, the symbol faded, a grey "Hidden" pill.
class _ChoiceTile extends StatelessWidget {
  const _ChoiceTile({
    required this.choice,
    required this.active,
    required this.onTap,
  });

  final GamepadControlChoice choice;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final glyph = choice.glyph;
    final leading = SizedBox.square(
      dimension: 36,
      child: glyph != null
          ? Opacity(
              opacity: active ? 1 : 0.45,
              child: PadButtonFace(glyph: glyph),
            )
          : CleanIconWell(icon: choice.icon!, size: 36),
    );
    return Semantics(
      button: true,
      toggled: active,
      label: active ? '${choice.label}, on the pad' : '${choice.label}, hidden',
      excludeSemantics: true,
      child: Material(
        color: active ? CleanPalette.surface : CleanPalette.canvas,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(CleanRadius.md),
          side: BorderSide(
            color: active ? CleanPalette.ink : CleanPalette.border,
            width: active ? 1.5 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          splashColor: CleanPalette.ink.withValues(alpha: .06),
          highlightColor: CleanPalette.ink.withValues(alpha: .03),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 12, 8),
              child: Row(
                children: [
                  leading,
                  const SizedBox(width: CleanSpace.md),
                  Expanded(
                    child: Text(
                      choice.label,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: CleanText.headline.copyWith(
                        color: active ? CleanPalette.ink : CleanPalette.inkSoft,
                      ),
                    ),
                  ),
                  const SizedBox(width: CleanSpace.sm),
                  _StatePill(active: active),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StatePill extends StatelessWidget {
  const _StatePill({required this.active});

  final bool active;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: ShapeDecoration(
        color: active ? CleanPalette.ink : CleanPalette.well,
        shape: const StadiumBorder(),
      ),
      child: Text(
        active ? GamepadControlsText.onPad : GamepadControlsText.hidden,
        maxLines: 1,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          color: active ? Colors.white : CleanPalette.inkSoft,
        ),
      ),
    );
  }
}
