// lib/core/widgets/clean_widgets.dart
import 'package:flutter/material.dart';

import '../ui/clean_palette.dart';

/// A white card with a hairline border, no shadow. Tappable when [onTap]
/// is set (the ink splash is clipped to the card).
class CleanCard extends StatelessWidget {
  const CleanCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = 20,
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
      background: enabled
          ? CleanPalette.ink
          : CleanPalette.ink.withValues(alpha: .35),
      foreground: Colors.white,
      border: null,
    );
  }
}

/// A quieter action beside a [CleanPrimaryButton]: white with a hairline.
class CleanSecondaryButton extends StatelessWidget {
  const CleanSecondaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.height = 52,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final double height;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return _CleanButton(
      label: label,
      icon: icon,
      busy: false,
      height: height,
      onPressed: onPressed,
      background: CleanPalette.surface,
      foreground: enabled ? CleanPalette.ink : CleanPalette.inkMuted,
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
              child: Row(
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
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: foreground,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w600,
                        letterSpacing: .1,
                      ),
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
}

/// A small uppercase label above a group of cards.
class CleanSectionLabel extends StatelessWidget {
  const CleanSectionLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 10),
      child: Semantics(
        header: true,
        child: Text(
          text,
          style: const TextStyle(
            color: CleanPalette.inkSoft,
            fontSize: 12,
            fontWeight: FontWeight.w600,
            letterSpacing: 1.4,
          ),
        ),
      ),
    );
  }
}
