// lib/core/widgets/clean_widgets.dart
import 'package:flutter/material.dart';

import '../ui/clean_palette.dart';
import '../ui/clean_tokens.dart';

/// A white card with a hairline border, no shadow. Tappable when [onTap]
/// is set (the ink splash is clipped to the card).
class CleanCard extends StatelessWidget {
  const CleanCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(CleanSpace.lg),
    this.radius = CleanRadius.lg,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: const BorderSide(color: CleanPalette.border),
    );
    return Material(
      color: CleanPalette.surface,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        splashColor: CleanPalette.ink.withValues(alpha: .06),
        highlightColor: CleanPalette.ink.withValues(alpha: .03),
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// The one main action of a card: a navy pill.
class CleanPrimaryButton extends StatelessWidget {
  const CleanPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.busy = false,
    this.height = 52,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool busy;
  final double height;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !busy;
    return _CleanButton(
      label: label,
      icon: icon,
      busy: busy,
      height: height,
      onPressed: enabled ? onPressed : null,
      background: enabled || busy
          ? CleanPalette.ink
          : CleanPalette.ink.withValues(alpha: .35),
      foreground: Colors.white,
      border: null,
    );
  }
}

/// A quieter action beside a [CleanPrimaryButton]: white with a hairline.
/// [tone] colours the label and icon, e.g. [CleanPalette.danger] for
/// Disconnect or Stop.
class CleanSecondaryButton extends StatelessWidget {
  const CleanSecondaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.busy = false,
    this.tone = CleanPalette.ink,
    this.height = 52,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool busy;
  final Color tone;
  final double height;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !busy;
    return _CleanButton(
      label: label,
      icon: icon,
      busy: busy,
      height: height,
      onPressed: enabled ? onPressed : null,
      background: CleanPalette.surface,
      foreground: enabled || busy ? tone : CleanPalette.inkMuted,
      border: CleanPalette.border,
    );
  }
}

class _CleanButton extends StatelessWidget {
  const _CleanButton({
    required this.label,
    required this.icon,
    required this.busy,
    required this.height,
    required this.onPressed,
    required this.background,
    required this.foreground,
    required this.border,
  });

  final String label;
  final IconData? icon;
  final bool busy;
  final double height;
  final VoidCallback? onPressed;
  final Color background;
  final Color foreground;
  final Color? border;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: onPressed != null,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: background,
        shape: StadiumBorder(
          side: border == null ? BorderSide.none : BorderSide(color: border!),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          splashColor: foreground.withValues(alpha: .12),
          highlightColor: foreground.withValues(alpha: .06),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: height),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
              // In a row that gives no width (a footer), the button takes
              // its natural width; otherwise the label shrinks to fit.
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final text = Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: CleanText.button.copyWith(color: foreground),
                  );
                  final bounded = constraints.hasBoundedWidth;
                  return Row(
                    mainAxisSize: bounded ? MainAxisSize.max : MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (busy)
                        SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: foreground,
                          ),
                        )
                      else if (icon != null)
                        Icon(icon, size: 19, color: foreground),
                      if (busy || icon != null) const SizedBox(width: 10),
                      if (bounded) Flexible(child: text) else text,
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A text-only action (footer links such as Diagnostics or Copy), 48 px
/// tall.
class CleanTextButton extends StatelessWidget {
  const CleanTextButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.tone = CleanPalette.ink,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final Color tone;

  @override
  Widget build(BuildContext context) {
    final style = TextButton.styleFrom(
      foregroundColor: tone,
      minimumSize: const Size(CleanSpace.minTap, CleanSpace.minTap),
      padding: const EdgeInsets.symmetric(horizontal: CleanSpace.md),
      shape: const StadiumBorder(),
    );
    // The label keeps its own style: ButtonStyle.textStyle would replace
    // the theme's font.
    final text = Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
    );
    if (icon == null) {
      return TextButton(onPressed: onPressed, style: style, child: text);
    }
    return TextButton.icon(
      onPressed: onPressed,
      style: style,
      icon: Icon(icon, size: 19),
      label: text,
    );
  }
}

/// A round icon-only button: a 44 px grey disc in a 48 px target, with a
/// tooltip (also its screen-reader label).
class CleanIconButton extends StatelessWidget {
  const CleanIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.tone = CleanPalette.ink,
    this.filled = true,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final Color tone;

  /// False draws only the icon (no grey disc), e.g. a ⋯ menu in a row.
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        enabled: enabled,
        label: tooltip,
        excludeSemantics: true,
        child: SizedBox.square(
          dimension: CleanSpace.minTap,
          child: Center(
            child: Material(
              color: filled ? CleanPalette.well : Colors.transparent,
              shape: const CircleBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onPressed,
                child: SizedBox.square(
                  dimension: 44,
                  child: Icon(
                    icon,
                    size: 21,
                    color: enabled ? tone : CleanPalette.inkMuted,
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

/// A small uppercase label above a group of cards, with an optional count
/// or widget at its end.
class CleanSectionLabel extends StatelessWidget {
  const CleanSectionLabel(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final label = Semantics(
      header: true,
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: CleanText.label,
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(left: CleanSpace.xs, bottom: 10),
      child: trailing == null
          ? label
          : Row(
              children: [
                Flexible(child: label),
                const SizedBox(width: CleanSpace.sm),
                trailing!,
              ],
            ),
    );
  }
}

/// A grey rounded square holding one icon (mode rows, robot rows).
class CleanIconWell extends StatelessWidget {
  const CleanIconWell({
    super.key,
    required this.icon,
    this.size = 48,
    this.tone = CleanPalette.ink,
    this.background = CleanPalette.well,
  });

  final IconData icon;
  final double size;
  final Color tone;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(size * .27),
      ),
      child: Icon(icon, size: size * .5, color: tone),
    );
  }
}

/// A small rounded label: "Paired", "Last used", a count.
class CleanChip extends StatelessWidget {
  const CleanChip({
    super.key,
    required this.label,
    this.icon,
    this.tone = CleanPalette.inkSoft,
  });

  final String label;
  final IconData? icon;
  final Color tone;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: ShapeDecoration(
        color: tone.withValues(alpha: .08),
        shape: const StadiumBorder(),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 15, color: tone),
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: tone,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A white pill with a coloured dot (ONLINE / SEARCHING / OFFLINE). Screen
/// readers skip it: the page says the same in full.
class CleanStatusPill extends StatelessWidget {
  const CleanStatusPill({super.key, required this.label, required this.dot});

  final String label;
  final Color dot;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: const ShapeDecoration(
            color: CleanPalette.surface,
            shape: StadiumBorder(side: BorderSide(color: CleanPalette.border)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
              ),
              const SizedBox(width: 7),
              Text(
                label,
                style: CleanText.caption.copyWith(color: CleanPalette.ink),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A card-shaped row: icon well, title, subtitle and a chevron. The whole
/// row is one button for screen readers.
class CleanNavRow extends StatelessWidget {
  const CleanNavRow({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.enabled = true,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: enabled,
      label: '$title. $subtitle',
      excludeSemantics: true,
      child: CleanCard(
        padding: const EdgeInsets.fromLTRB(10, 10, 14, 10),
        onTap: enabled ? onTap : null,
        child: Row(
          children: [
            CleanIconWell(icon: icon),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(title, style: CleanText.headline),
                  const SizedBox(height: CleanSpace.xxs),
                  Text(subtitle, style: CleanText.bodySmall),
                ],
              ),
            ),
            const SizedBox(width: CleanSpace.sm),
            const Icon(
              Icons.chevron_right_rounded,
              size: 24,
              color: CleanPalette.inkMuted,
            ),
          ],
        ),
      ),
    );
  }
}

/// A tile that opens a link outside the app: icon, ↗, title, subtitle.
class CleanLinkTile extends StatelessWidget {
  const CleanLinkTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.enabled = true,
    this.semanticsKey,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool enabled;

  /// Key on the tile's button semantics (tests find tiles by it).
  final Key? semanticsKey;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      key: semanticsKey,
      button: true,
      enabled: enabled,
      label: '$title. $subtitle',
      excludeSemantics: true,
      child: CleanCard(
        padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
        onTap: enabled ? onTap : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, size: 24, color: CleanPalette.ink),
                const Spacer(),
                const Icon(
                  Icons.arrow_outward_rounded,
                  size: 18,
                  color: CleanPalette.inkMuted,
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(title, style: CleanText.headline.copyWith(fontSize: 15)),
            const SizedBox(height: CleanSpace.xxs),
            Text(subtitle, style: CleanText.bodySmall),
          ],
        ),
      ),
    );
  }
}

/// A hairline between rows inside a card.
class CleanDivider extends StatelessWidget {
  const CleanDivider({super.key, this.indent = 0});

  final double indent;

  @override
  Widget build(BuildContext context) => Divider(
    height: 1,
    thickness: 1,
    indent: indent,
    endIndent: CleanSpace.lg,
    color: CleanPalette.border,
  );
}

/// A floating snack bar in the clean style, with an optional [action]
/// (e.g. Undo) in white.
SnackBar cleanSnackBar(
  String message, {
  String? actionLabel,
  VoidCallback? onAction,
}) => SnackBar(
  // An action (Undo) does not keep it up for good: it times out as usual.
  persist: false,
  action: actionLabel == null || onAction == null
      ? null
      : SnackBarAction(
          label: actionLabel,
          textColor: Colors.white,
          onPressed: onAction,
        ),
  content: Text(
    message,
    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
  ),
  backgroundColor: CleanPalette.ink.withValues(alpha: 0.94),
  behavior: SnackBarBehavior.floating,
  margin: const EdgeInsets.fromLTRB(
    CleanSpace.page,
    0,
    CleanSpace.page,
    CleanSpace.page,
  ),
  shape: RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(CleanRadius.md),
  ),
);
