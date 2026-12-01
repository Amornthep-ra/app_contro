import 'dart:async';

import 'package:flutter/material.dart';
import 'gamepad_control_toolbar.dart';

import 'app_back_button.dart';
import 'gamepad_app_bar.dart';
import '../ui/app_assets.dart';
import '../ui/clean_palette.dart';
import '../ui/clean_tokens.dart';

Color _opacity(Color color, double opacity) =>
    color.withAlpha((opacity * 255).round());

OverlayEntry? _activeGamepadTopNotice;

/// What a control-page notice is about:
/// - [info]: what to do next ("Tap Start to drive."), ink ▶;
/// - [ble]: a Bluetooth step ("Tap Stop first, then open Bluetooth."), ink;
/// - [warning]: the layout editor refused a move, amber;
/// - [error]: Start could not run (no robot, Bluetooth off…), red;
/// - [success]: something worked, green.
enum GamepadNoticeStyle { info, ble, warning, error, success }

(IconData, Color) _noticeIcon(GamepadNoticeStyle style) => switch (style) {
  GamepadNoticeStyle.info => (Icons.play_arrow_rounded, CleanPalette.ink),
  GamepadNoticeStyle.ble => (Icons.bluetooth_rounded, CleanPalette.ink),
  GamepadNoticeStyle.warning => (
    Icons.warning_amber_rounded,
    CleanPalette.warning,
  ),
  GamepadNoticeStyle.error => (
    Icons.error_outline_rounded,
    CleanPalette.danger,
  ),
  GamepadNoticeStyle.success => (
    Icons.check_circle_outline_rounded,
    CleanPalette.success,
  ),
};

/// How long a notice stays when the caller does not say: 3 s, or 5 s for a
/// message long enough to wrap, so it can be read to the end.
@visibleForTesting
Duration gamepadNoticeDuration(String message) => message.length > 48
    ? const Duration(seconds: 5)
    : const Duration(seconds: 3);

/// Bottom of the page's control toolbar (one or two rows of controls; it
/// can reach below the app bar's own box), else of its app bar, in global
/// coordinates; null when [context] has neither below it.
double? _toolbarBottom(BuildContext context) {
  double? bottomOf(Element element) {
    final box = element.findRenderObject();
    if (box is RenderBox && box.hasSize && box.attached) {
      return box.localToGlobal(Offset(0, box.size.height)).dy;
    }
    return null;
  }

  double? rows;
  double? appBar;
  void visit(Element element) {
    if (rows != null) return;
    final widget = element.widget;
    if (widget is GamepadControlRows) {
      rows = bottomOf(element);
      return;
    }
    if (appBar == null && widget is PreferredSizeWidget && widget is! TabBar) {
      appBar = bottomOf(element);
    }
    element.visitChildren(visit);
  }

  if (context is Element) context.visitChildren(visit);
  return rows ?? appBar;
}

/// Shows [message] in a white card just under the control toolbar, over
/// the pad. It never takes touches, replaces the notice already showing,
/// and leaves after [duration] (default: [gamepadNoticeDuration]).
void showGamepadTopNotice(
  BuildContext context, {
  required String message,
  Duration? duration,
  GamepadNoticeStyle style = GamepadNoticeStyle.warning,
}) {
  final overlay = Overlay.of(context, rootOverlay: true);
  final media = MediaQuery.of(context);
  // 8 px under the toolbar, wherever it ends (it wraps to two rows on
  // narrow screens); 60 px below the safe area when there is no toolbar.
  final top =
      (_toolbarBottom(context) ?? media.padding.top + 52) + CleanSpace.sm;
  _activeGamepadTopNotice?.remove();
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _GamepadNotice(
      top: top,
      message: message,
      style: style,
      duration: duration ?? gamepadNoticeDuration(message),
      animate: !(media.disableAnimations),
      onDone: () {
        if (!identical(_activeGamepadTopNotice, entry)) return;
        entry.remove();
        _activeGamepadTopNotice = null;
      },
    ),
  );
  _activeGamepadTopNotice = entry;
  overlay.insert(entry);
}

class _GamepadNotice extends StatefulWidget {
  const _GamepadNotice({
    required this.top,
    required this.message,
    required this.style,
    required this.duration,
    required this.animate,
    required this.onDone,
  });

  final double top;
  final String message;
  final GamepadNoticeStyle style;
  final Duration duration;
  final bool animate;
  final VoidCallback onDone;

  @override
  State<_GamepadNotice> createState() => _GamepadNoticeState();
}

class _GamepadNoticeState extends State<_GamepadNotice>
    with SingleTickerProviderStateMixin {
  late final AnimationController _show = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
    value: widget.animate ? 0 : 1,
  );
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    if (widget.animate) _show.forward();
    _timer = Timer(widget.duration, () async {
      if (!mounted) return;
      if (widget.animate) await _show.reverse();
      widget.onDone();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _show.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final (icon, tone) = _noticeIcon(widget.style);
    final curved = CurvedAnimation(parent: _show, curve: Curves.easeOutCubic);
    return Positioned(
      top: widget.top,
      left: CleanSpace.lg,
      right: CleanSpace.lg,
      child: IgnorePointer(
        child: FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, -0.25),
              end: Offset.zero,
            ).animate(curved),
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Material(
                  type: MaterialType.transparency,
                  child: DecoratedBox(
                    key: const ValueKey('gamepad-notice'),
                    // White card, hairline, and a soft shadow outside it so
                    // it reads apart from the pad buttons behind it.
                    decoration: BoxDecoration(
                      color: CleanPalette.surface,
                      borderRadius: BorderRadius.circular(CleanRadius.md),
                      border: Border.all(color: CleanPalette.border),
                      boxShadow: [
                        BoxShadow(
                          color: CleanPalette.ink.withValues(alpha: .10),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(10, 10, 16, 10),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: tone.withValues(alpha: .10),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(icon, color: tone, size: 19),
                          ),
                          const SizedBox(width: 10),
                          Flexible(
                            child: Text(
                              widget.message,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: CleanPalette.ink,
                                fontSize: 14,
                                height: 1.3,
                                fontWeight: FontWeight.w600,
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
        ),
      ),
    );
  }
}

class GamepadGlassTopPill extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final Key? pillKey;
  final EdgeInsets padding;

  const GamepadGlassTopPill({
    super.key,
    required this.child,
    this.onTap,
    this.pillKey,
    this.padding = const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final metrics = GamepadAppBarMetrics.forWidth(
      MediaQuery.of(context).size.width,
    );

    final radius = BorderRadius.circular(999);
    final overlay = WidgetStateProperty.resolveWith<Color?>((states) {
      if (states.contains(WidgetState.pressed)) {
        return _opacity(const Color(0xFFA66BDC), isDark ? 0.28 : 0.20);
      }
      if (states.contains(WidgetState.hovered) ||
          states.contains(WidgetState.focused)) {
        return _opacity(const Color(0xFFA66BDC), isDark ? 0.18 : 0.12);
      }
      return null;
    });

    return SizedBox(
      width: metrics.labelButtonWidth,
      height: metrics.tapTargetExtent,
      child: Center(
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTap: onTap,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: radius,
              boxShadow: [
                BoxShadow(
                  color: _opacity(
                    const Color(0xFF9B6BCC),
                    isDark ? 0.22 : 0.18,
                  ),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              borderRadius: radius,
              clipBehavior: Clip.antiAlias,
              child: Ink(
                key: const ValueKey('gamepad-visual-control-surface'),
                width: metrics.labelButtonWidth,
                height: metrics.controlHeight,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: isDark
                        ? [
                            const Color(0xFF31234A).withAlpha(242),
                            const Color(0xFF181426).withAlpha(242),
                          ]
                        : [
                            Colors.white.withAlpha(240),
                            const Color(0xFFF4E9FF).withAlpha(232),
                          ],
                  ),
                  borderRadius: radius,
                  border: Border.all(
                    color: _opacity(
                      isDark
                          ? const Color(0xFFD7B7FF)
                          : const Color(0xFFD8BCEF),
                      isDark ? 0.50 : 0.78,
                    ),
                  ),
                ),
                child: InkWell(
                  key: pillKey,
                  borderRadius: radius,
                  overlayColor: overlay,
                  splashColor: _opacity(
                    const Color(0xFFA66BDC),
                    isDark ? 0.38 : 0.30,
                  ),
                  highlightColor: Colors.transparent,
                  onTap: onTap,
                  child: Padding(padding: padding, child: child),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Start / Emergency Stop: a capsule with a word and a shape, so the state
/// reads without relying on colour alone. ▶ Start (green) before driving,
/// ■ Stop (red) while driving, a spinner while Start connects. 44 px tall
/// in a 48 px target; it fills the width its toolbar slot gives it.
class GamepadStartStopControlButton extends StatelessWidget {
  static const Color startColor = CleanPalette.success;
  static const Color emergencyStopColor = CleanPalette.danger;

  /// Kept for callers that still size the button by one number: the
  /// height of the tap target.
  final double diameter;
  final bool isStarted;
  final bool isBusy;
  final VoidCallback? onPressed;

  /// False on narrow toolbars: a 48 px circle with only ▶ / ■.
  final bool showLabel;

  const GamepadStartStopControlButton({
    super.key,
    this.diameter = 48,
    required this.isStarted,
    this.isBusy = false,
    required this.onPressed,
    this.showLabel = true,
  });

  @override
  Widget build(BuildContext context) {
    final label = isBusy
        ? 'Starting control'
        : isStarted
        ? 'Emergency Stop'
        : 'Start control';
    final enabled = onPressed != null && !isBusy;
    final Color background;
    final Color foreground;
    if (isStarted) {
      background = emergencyStopColor;
      foreground = Colors.white;
    } else if (enabled || isBusy) {
      background = startColor;
      foreground = Colors.white;
    } else {
      // Start not possible yet (e.g. the layout is still loading).
      background = CleanPalette.well;
      foreground = CleanPalette.inkMuted;
    }
    final text = isStarted ? 'Stop' : 'Start';
    final height = diameter < 48 ? 48.0 : diameter;

    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      child: Tooltip(
        message: label,
        // No Hero: every control page has this button in the same spot,
        // and a shared Hero made it fly over the page transition instead
        // of leaving with its page.
        child: SizedBox(
          height: height,
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: showLabel ? 88 : 44),
              child: Material(
                color: background,
                shape: const StadiumBorder(),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: enabled ? onPressed : null,
                  splashColor: Colors.white.withValues(alpha: .18),
                  highlightColor: Colors.white.withValues(alpha: .08),
                  child: SizedBox(
                    height: height - 4,
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: showLabel ? 14 : 13,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox.square(
                            dimension: 18,
                            child: isBusy
                                ? CircularProgressIndicator(
                                    strokeWidth: 2.2,
                                    color: foreground,
                                  )
                                : Icon(
                                    isStarted
                                        ? Icons.stop_rounded
                                        : Icons.play_arrow_rounded,
                                    size: 18,
                                    color: foreground,
                                  ),
                          ),
                          if (showLabel) const SizedBox(width: 6),
                          if (showLabel)
                            Flexible(
                              child: Text(
                                text,
                                maxLines: 1,
                                overflow: TextOverflow.fade,
                                softWrap: false,
                                style: GamepadControlLayout.startStopTextStyle(
                                  context,
                                ).copyWith(color: foreground),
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
      ),
    );
  }
}

class GamepadActionPill extends StatelessWidget {
  final String label;
  final IconData icon;
  final String? iconAsset;
  final Color accent;
  final VoidCallback? onTap;
  final Key? pillKey;
  final bool iconOnly;
  final bool compact;

  const GamepadActionPill({
    super.key,
    required this.label,
    required this.icon,
    this.iconAsset,
    required this.accent,
    required this.onTap,
    this.pillKey,
    this.iconOnly = false,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    if (GamepadControlScope.of(context) != null && iconOnly) {
      return GamepadControlIcon(
        showTooltip: false,
        label: label,
        asset: iconAsset ?? '',
        fallback: icon,
        onTap: onTap,
      );
    }
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final enabled = onTap != null;
    final horizontalPadding = compact
        ? (iconOnly ? 8.0 : 10.0)
        : (iconOnly ? 10.0 : 12.0);
    const iconSize = 18.0;
    final iconOnlySize = iconAsset == null ? 18.0 : 28.0;
    const fontSize = 12.0;
    final gap = compact ? 5.0 : 6.0;
    final textColor =
        Color.lerp(
          accent,
          isDark ? Colors.white : theme.colorScheme.onSurface,
          0.4,
        ) ??
        Colors.white;

    final content = iconOnly
        ? _buildIcon(iconOnlySize, accent)
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildIcon(iconSize, accent),
              SizedBox(width: gap),
              Text(
                label,
                style: TextStyle(
                  fontSize: fontSize,
                  fontWeight: FontWeight.w800,
                  color: textColor,
                ),
              ),
            ],
          );
    final button = GamepadGlassTopPill(
      pillKey: pillKey,
      onTap: onTap,
      padding: EdgeInsets.symmetric(horizontal: horizontalPadding, vertical: 0),
      child: content,
    );

    return Opacity(opacity: enabled ? 1 : 0.46, child: button);
  }

  Widget _buildIcon(double size, Color color) {
    if (iconAsset == null) return Icon(icon, size: size, color: color);
    return Image.asset(
      iconAsset!,
      width: size,
      height: size,
      fit: BoxFit.contain,
      errorBuilder: (context, error, stackTrace) =>
          Icon(icon, size: size, color: color),
    );
  }
}

class GamepadOverflowAction {
  const GamepadOverflowAction({
    required this.label,
    required this.icon,
    required this.accent,
    required this.onTap,
    this.active = false,
  });

  final String label;
  final IconData icon;
  final Color accent;
  final VoidCallback? onTap;
  final bool active;
}

class GamepadEditMoreButton extends StatelessWidget {
  const GamepadEditMoreButton({super.key, required this.actions});

  final List<GamepadOverflowAction> actions;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'More edit actions',
      child: Semantics(
        button: true,
        label: 'More edit actions',
        child: PopupMenuButton<int>(
          key: const ValueKey('gamepad-edit-more'),
          tooltip: 'More edit actions',
          onSelected: (index) => actions[index].onTap?.call(),
          itemBuilder: (context) => [
            for (int index = 0; index < actions.length; index++)
              PopupMenuItem<int>(
                value: index,
                enabled: actions[index].onTap != null,
                child: Row(
                  children: [
                    Icon(
                      actions[index].active
                          ? Icons.check_circle_rounded
                          : actions[index].icon,
                      size: 18,
                      color: actions[index].accent,
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        actions[index].label,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
          child: SizedBox(
            width: GamepadAppBarMetrics.minimumTapTargetExtent,
            height: GamepadAppBarMetrics.minimumTapTargetExtent,
            child: Center(
              child: GamepadGlassTopPill(
                child: Icon(
                  Icons.more_horiz_rounded,
                  size: 18,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class GamepadAppBarActionItem {
  final Key? key;
  final String label;
  final IconData icon;
  final String? iconAsset;
  final Color accent;
  final VoidCallback? onTap;
  final bool iconOnly;
  final bool compact;
  final bool compactOnNarrow;

  const GamepadAppBarActionItem({
    this.key,
    required this.label,
    required this.icon,
    this.iconAsset,
    required this.accent,
    required this.onTap,
    this.iconOnly = false,
    this.compact = false,
    this.compactOnNarrow = true,
  });
}

class GamepadModeSelector extends StatelessWidget {
  final bool precisionSelected;
  final VoidCallback? onPrecisionTap;
  final VoidCallback? onPresetTap;

  const GamepadModeSelector({
    super.key,
    required this.precisionSelected,
    required this.onPrecisionTap,
    required this.onPresetTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Semantics(
      label: 'Gamepad control mode',
      child: Container(
        height: 32,
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest.withAlpha(210),
          border: Border.all(color: scheme.outlineVariant.withAlpha(175)),
          borderRadius: BorderRadius.circular(9),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _ModeSegment(
              label: '8 BTN',
              tooltip: '8-button control',
              icon: Icons.grid_view_rounded,
              selected: precisionSelected,
              color: const Color(0xFF06B6D4),
              onTap: onPrecisionTap,
            ),
            _ModeSegment(
              label: '4 BTN',
              tooltip: '4-button control',
              icon: Icons.gamepad_rounded,
              selected: !precisionSelected,
              color: const Color(0xFF84CC16),
              onTap: onPresetTap,
            ),
          ],
        ),
      ),
    );
  }
}

class _ModeSegment extends StatelessWidget {
  final String label;
  final String tooltip;
  final IconData icon;
  final bool selected;
  final Color color;
  final VoidCallback? onTap;

  const _ModeSegment({
    required this.label,
    required this.tooltip,
    required this.icon,
    required this.selected,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(7),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            curve: Curves.easeOut,
            padding: const EdgeInsets.symmetric(horizontal: 7),
            decoration: BoxDecoration(
              color: selected ? color.withAlpha(58) : Colors.transparent,
              border: Border.all(
                color: selected ? color.withAlpha(175) : Colors.transparent,
              ),
              borderRadius: BorderRadius.circular(7),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: 14,
                  color: selected ? color : scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 4),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: selected ? color : scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class GamepadAppBarActionGroup extends StatelessWidget {
  final List<GamepadAppBarActionItem> items;
  final double gap;
  final double compactBreakpoint;

  const GamepadAppBarActionGroup({
    super.key,
    required this.items,
    required this.gap,
    this.compactBreakpoint = 720,
  });

  @override
  Widget build(BuildContext context) {
    final isNarrow = MediaQuery.of(context).size.width < compactBreakpoint;
    final children = <Widget>[
      for (final item in items)
        Tooltip(
          message: item.label,
          child: GamepadActionPill(
            pillKey: item.key,
            label: item.label,
            icon: item.icon,
            iconAsset: item.iconAsset,
            accent: item.accent,
            onTap: item.onTap,
            iconOnly: item.iconOnly || (isNarrow && item.compactOnNarrow),
            compact: item.compact || isNarrow,
          ),
        ),
    ];

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (int i = 0; i < children.length; i++) ...[
          children[i],
          if (i != children.length - 1) SizedBox(width: gap),
        ],
      ],
    );
  }
}

class GamepadAppBarBackButton extends StatelessWidget {
  final Key? buttonKey;
  final VoidCallback onPressed;
  final GamepadAppBarMetrics? metrics;

  const GamepadAppBarBackButton({
    super.key,
    this.buttonKey,
    required this.onPressed,
    this.metrics,
  });

  @override
  Widget build(BuildContext context) {
    if (GamepadControlScope.of(context) != null) {
      return GamepadControlIcon(
        key: buttonKey,
        label: 'Back',
        asset: AppAssets.controlBack,
        fallback: Icons.arrow_back_rounded,
        onTap: onPressed,
      );
    }
    final resolvedMetrics =
        metrics ??
        GamepadAppBarMetrics.forWidth(MediaQuery.of(context).size.width);

    return AppBackButton(
      buttonKey: buttonKey,
      width: resolvedMetrics.iconButtonExtent,
      height: resolvedMetrics.tapTargetExtent,
      iconSize: resolvedMetrics.iconSize,
      borderRadius: BorderRadius.circular(resolvedMetrics.iconButtonExtent / 2),
      onPressed: onPressed,
      child: GamepadGlassTopPill(
        padding: EdgeInsets.zero,
        child: Image.asset(
          AppAssets.controlBack,
          width: 28,
          height: 28,
          fit: BoxFit.contain,
          errorBuilder: (context, error, stackTrace) =>
              const Icon(Icons.chevron_left_rounded, size: 24),
        ),
      ),
    );
  }
}

class GamepadSpeedTogglePill extends StatelessWidget {
  final Key? pillKey;
  final bool expanded;
  final VoidCallback onTap;
  final Color accent;
  final String label;
  final String? iconAsset;

  const GamepadSpeedTogglePill({
    super.key,
    this.pillKey,
    required this.expanded,
    required this.onTap,
    required this.accent,
    this.label = 'SPD',
    this.iconAsset,
  });

  @override
  Widget build(BuildContext context) {
    if (GamepadControlScope.of(context) != null) {
      return GamepadControlPill(
        selected: expanded,
        accent: const Color(0xFFA66BDC),
        key: pillKey,
        label: label,
        onTap: onTap,
        semanticLabel: label.startsWith('Speed') ? label : 'Speed: $label',
        trailing: Icon(
          expanded ? Icons.expand_less : Icons.expand_more,
          size: 16,
        ),
      );
    }
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final textColor =
        Color.lerp(
          accent,
          isDark ? Colors.white : theme.colorScheme.onSurface,
          0.35,
        ) ??
        Colors.white;
    final displayLabel = label
        .replaceFirst('DRV ', 'D')
        .replaceFirst('TRN ', 'T')
        .replaceFirst(' / ', '  ');
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Expanded(
          child: Text(
            displayLabel,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.fade,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11,
              height: 1,
              fontWeight: FontWeight.w800,
              color: textColor,
            ),
          ),
        ),
        const SizedBox(width: 2),
        Icon(
          expanded ? Icons.expand_less : Icons.expand_more,
          size: 16,
          color: textColor,
        ),
      ],
    );
    return Semantics(
      button: true,
      label: 'Speed, $label',
      excludeSemantics: true,
      child: Tooltip(
        message: 'Speed: $label',
        child: GamepadGlassTopPill(
          pillKey: pillKey,
          onTap: onTap,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: content,
        ),
      ),
    );
  }
}

class GamepadToolIconPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color accent;
  final VoidCallback? onTap;
  final Key? pillKey;
  final bool active;

  const GamepadToolIconPill({
    super.key,
    required this.icon,
    required this.label,
    required this.accent,
    required this.onTap,
    this.pillKey,
    this.active = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final enabled = onTap != null;
    final fallback = isDark
        ? Colors.white38
        : theme.colorScheme.onSurface.withAlpha((0.35 * 255).round());
    final iconColor = enabled
        ? (active
              ? accent
              : (Color.lerp(
                      accent,
                      isDark ? Colors.white : theme.colorScheme.onSurface,
                      0.28,
                    ) ??
                    accent))
        : fallback;
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      child: Tooltip(
        message: label,
        // The pill draws at the short visual height, but the whole 48 px
        // slot around it takes the tap, so a tap just above or below the
        // pill still works. Taps on the pill itself keep its ripple.
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Opacity(
            opacity: enabled ? 1 : 0.5,
            child: GamepadGlassTopPill(
              pillKey: pillKey,
              onTap: onTap,
              padding: EdgeInsets.zero,
              child: Icon(icon, size: 18, color: iconColor),
            ),
          ),
        ),
      ),
    );
  }
}

class GamepadSizeToolPill extends StatelessWidget {
  final Key? pillKey;
  final bool enabled;
  final VoidCallback? onDecrease;
  final VoidCallback? onIncrease;

  const GamepadSizeToolPill({
    super.key,
    this.pillKey,
    required this.enabled,
    this.onDecrease,
    this.onIncrease,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    const accent = Color(0xFF38BDF8);
    final fallback = isDark
        ? Colors.white38
        : theme.colorScheme.onSurface.withAlpha((0.35 * 255).round());
    final color = enabled
        ? (Color.lerp(
                accent,
                isDark ? Colors.white : theme.colorScheme.onSurface,
                0.32,
              ) ??
              accent)
        : fallback;

    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: GamepadGlassTopPill(
        pillKey: pillKey,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Size',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
            const SizedBox(width: 6),
            InkWell(
              customBorder: const CircleBorder(),
              onTap: enabled ? onDecrease : null,
              child: Padding(
                padding: const EdgeInsets.all(1),
                child: Icon(Icons.remove, size: 14, color: color),
              ),
            ),
            const SizedBox(width: 2),
            InkWell(
              customBorder: const CircleBorder(),
              onTap: enabled ? onIncrease : null,
              child: Padding(
                padding: const EdgeInsets.all(1),
                child: Icon(Icons.add, size: 14, color: color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
