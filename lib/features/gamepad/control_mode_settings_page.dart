import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/ui/clean_palette.dart';
import '../../core/ui/clean_tokens.dart';
import '../../core/ui/control_mode.dart';
import '../../core/ui/control_mode_preference.dart';
import '../../core/widgets/clean_chrome.dart';
import '../../core/widgets/clean_widgets.dart';

PageRouteBuilder<ControlModeSettingsResult> controlModeSettingsRoute({
  required ControlMode mode,
  required FutureOr<void> Function() onManageLayouts,
}) {
  return PageRouteBuilder<ControlModeSettingsResult>(
    transitionDuration: const Duration(milliseconds: 160),
    reverseTransitionDuration: Duration.zero,
    pageBuilder: (_, _, _) =>
        ControlModeSettingsPage(mode: mode, onManageLayouts: onManageLayouts),
    transitionsBuilder: (_, animation, _, child) => FadeTransition(
      opacity: CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
      child: child,
    ),
  );
}

/// The control pages' Settings: which mode to drive with (Gamepad in its
/// "4 buttons" / "8 buttons" layout, or Joystick) and that mode's layout
/// tools. Closing it (Back) switches to the mode picked.
class ControlModeSettingsPage extends StatefulWidget {
  const ControlModeSettingsPage({
    super.key,
    required this.mode,
    required this.onManageLayouts,
  });

  final ControlMode mode;
  final FutureOr<void> Function() onManageLayouts;

  @override
  State<ControlModeSettingsPage> createState() =>
      _ControlModeSettingsPageState();
}

class _ControlModeSettingsPageState extends State<ControlModeSettingsPage> {
  late ControlMode _selectedMode;

  /// The Gamepad layout offered under the Gamepad row: the open one, or
  /// the one used last when Joystick is open.
  late ControlMode _gamepadMode;
  bool _scrolled = false;

  @override
  void initState() {
    super.initState();
    _selectedMode = widget.mode;
    _gamepadMode = isGamepadMode(widget.mode)
        ? widget.mode
        : ControlMode.fourButton;
    if (!isGamepadMode(widget.mode)) unawaited(_loadLastGamepad());
  }

  Future<void> _loadLastGamepad() async {
    final mode = await ControlModePreference.loadLastGamepad();
    if (!mounted || isGamepadMode(_selectedMode)) return;
    setState(() => _gamepadMode = mode);
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final compact = size.height < 650 || size.width < 900;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _closeSettings(context);
      },
      child: Scaffold(
        backgroundColor: CleanPalette.canvas,
        appBar: cleanAppBar(
          context: context,
          title: const CleanPageTitle(_SettingsLabels.settings),
          scrolled: _scrolled,
          showBack: true,
          toolbarHeight: compact ? 56 : 64,
        ),
        body: SafeArea(
          top: false,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final horizontalPadding = compact
                  ? CleanSpace.lg
                  : CleanSpace.page;
              final safeContentWidth =
                  constraints.maxWidth - (horizontalPadding * 2);
              final textScale = MediaQuery.textScalerOf(context).scale(1);
              final twoColumn = safeContentWidth >= 600 && textScale <= 1.3;
              final layoutFirst =
                  !twoColumn &&
                  (textScale > 1.3 ||
                      constraints.maxWidth > constraints.maxHeight);
              return NotificationListener<ScrollNotification>(
                onNotification: (notification) {
                  final scrolled = notification.metrics.pixels > 0;
                  if (scrolled != _scrolled) {
                    setState(() => _scrolled = scrolled);
                  }
                  return false;
                },
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                    horizontalPadding,
                    CleanSpace.xs,
                    horizontalPadding,
                    CleanSpace.page,
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 960),
                      child: _ResponsiveSettingsSections(
                        twoColumn: twoColumn,
                        layoutFirst: layoutFirst,
                        gap: CleanSpace.section,
                        sections: [
                          _buildModeSection(),
                          _buildLayoutSection(context),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildModeSection() {
    return Column(
      key: const ValueKey('control-mode-section'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const CleanSectionLabel(
          _SettingsLabels.controlMode,
          // An unseen chip, so this label is as tall as Layout's (which
          // names the mode in a chip) and the two columns' cards start level.
          trailing: ExcludeSemantics(
            child: Opacity(opacity: 0, child: CleanChip(label: ' ')),
          ),
        ),
        CleanCard(
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _ModeRow(
                icon: Icons.sports_esports_rounded,
                title: _SettingsLabels.gamepad,
                subtitle: _SettingsLabels.gamepadHint,
                selected: isGamepadMode(_selectedMode),
                onTap: () => _selectMode(_gamepadMode),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  CleanSpace.md,
                  0,
                  CleanSpace.md,
                  CleanSpace.md,
                ),
                child: _GamepadLayoutChoice(
                  key: const ValueKey('gamepad-layout-choice'),
                  value: _gamepadMode,
                  active: isGamepadMode(_selectedMode),
                  onChanged: _selectMode,
                ),
              ),
              const CleanDivider(indent: CleanSpace.lg),
              _ModeRow(
                icon: Icons.control_camera_rounded,
                title: _SettingsLabels.joystick,
                subtitle: _SettingsLabels.joystickHint,
                selected: _selectedMode == ControlMode.joystick,
                onTap: () => _selectMode(ControlMode.joystick),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLayoutSection(BuildContext context) {
    return Column(
      key: const ValueKey('layout-section'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Edit layout and Saved layouts act on the mode picked.
        CleanSectionLabel(
          _SettingsLabels.layout,
          trailing: Flexible(
            child: CleanChip(label: controlModeName(_selectedMode)),
          ),
        ),
        CleanNavRow(
          icon: Icons.dashboard_customize_outlined,
          title: _SettingsLabels.editLayout,
          subtitle: _SettingsLabels.editLayoutHint,
          onTap: () => _openEditLayout(context),
        ),
        const SizedBox(height: CleanSpace.gap),
        CleanNavRow(
          icon: Icons.bookmarks_outlined,
          title: _SettingsLabels.savedLayouts,
          subtitle: _SettingsLabels.savedLayoutsHint,
          onTap: () => _openSavedLayouts(context),
        ),
      ],
    );
  }

  void _selectMode(ControlMode mode) {
    if (_selectedMode == mode) return;
    HapticFeedback.selectionClick();
    setState(() {
      _selectedMode = mode;
      if (isGamepadMode(mode)) _gamepadMode = mode;
    });
    unawaited(ControlModePreference.save(mode));
  }

  void _closeSettings(BuildContext context) {
    Navigator.of(context).pop(ControlModeSettingsResult(_selectedMode));
  }

  /// Saved layouts of the current mode open over Settings; for another
  /// mode, Settings closes, the mode switches and they open there.
  Future<void> _openSavedLayouts(BuildContext context) async {
    if (_selectedMode == widget.mode) {
      await _runCallback(widget.onManageLayouts);
      return;
    }
    HapticFeedback.selectionClick();
    Navigator.of(context).pop(
      ControlModeSettingsResult(
        _selectedMode,
        open: ControlModeOpen.savedLayouts,
      ),
    );
  }

  Future<void> _runCallback(FutureOr<void> Function() callback) async {
    HapticFeedback.selectionClick();
    await callback();
  }

  void _openEditLayout(BuildContext context) {
    HapticFeedback.selectionClick();
    Navigator.of(context).pop(
      ControlModeSettingsResult(
        _selectedMode,
        open: ControlModeOpen.layoutEditor,
      ),
    );
  }
}

class _ResponsiveSettingsSections extends StatelessWidget {
  const _ResponsiveSettingsSections({
    required this.twoColumn,
    required this.layoutFirst,
    required this.gap,
    required this.sections,
  });

  final bool twoColumn;
  final bool layoutFirst;
  final double gap;
  final List<Widget> sections;

  @override
  Widget build(BuildContext context) {
    final mode = sections.first;
    final layout = sections.last;
    if (twoColumn) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: mode),
          const SizedBox(width: CleanSpace.lg),
          Expanded(child: layout),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (layoutFirst) layout else mode,
        SizedBox(height: gap),
        if (layoutFirst) mode else layout,
      ],
    );
  }
}

/// A control mode in the Control mode card: icon, name, a short hint and a
/// round mark when it is the one picked.
class _ModeRow extends StatelessWidget {
  const _ModeRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final label = selected
        ? '$title, ${_SettingsLabels.selected}. $subtitle'
        : '$title. $subtitle';
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        splashColor: CleanPalette.ink.withValues(alpha: .06),
        highlightColor: CleanPalette.ink.withValues(alpha: .03),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 64),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              CleanSpace.md,
              CleanSpace.md,
              CleanSpace.lg,
              CleanSpace.md,
            ),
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
                _SelectionMark(selected: selected),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A 24 px ring that fills with ink and a tick when picked.
class _SelectionMark extends StatelessWidget {
  const _SelectionMark({required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: selected ? CleanPalette.ink : Colors.transparent,
        border: Border.all(
          color: selected ? CleanPalette.ink : CleanPalette.border,
          width: 2,
        ),
      ),
      child: selected
          ? const Icon(Icons.check_rounded, size: 16, color: Colors.white)
          : null,
    );
  }
}

/// "4 buttons" / "8 buttons" under the Gamepad row, styled like the Speed
/// panel's Lo / Med / Hi. Picking one also picks Gamepad. While Joystick is
/// picked, the layout Gamepad would open stays raised in white.
class _GamepadLayoutChoice extends StatelessWidget {
  const _GamepadLayoutChoice({
    super.key,
    required this.value,
    required this.active,
    required this.onChanged,
  });

  final ControlMode value;
  final bool active;
  final ValueChanged<ControlMode> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: CleanPalette.well,
        borderRadius: BorderRadius.circular(14),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final mode in const [
              ControlMode.fourButton,
              ControlMode.eightButton,
            ])
              Expanded(child: _segment(mode)),
          ],
        ),
      ),
    );
  }

  /// The whole 48 px half of the bar takes the tap; the pill drawn inside
  /// it is 42 px, like Lo / Med / Hi.
  Widget _segment(ControlMode mode) {
    final chosen = value == mode;
    final selected = active && chosen;
    final label = gamepadLayoutName(mode);
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => onChanged(mode),
          splashColor: CleanPalette.ink.withValues(alpha: .06),
          highlightColor: CleanPalette.ink.withValues(alpha: .03),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: CleanSpace.minTap),
            child: Padding(
              padding: const EdgeInsets.all(3),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(
                  horizontal: CleanSpace.sm,
                  vertical: CleanSpace.xs,
                ),
                decoration: BoxDecoration(
                  color: selected
                      ? CleanPalette.ink
                      : (chosen ? CleanPalette.surface : Colors.transparent),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: selected ? Colors.white : CleanPalette.ink,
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

abstract final class _SettingsLabels {
  static const settings = 'Settings';
  static const controlMode = 'CONTROL MODE';
  static const layout = 'LAYOUT';
  static const gamepad = 'Gamepad';
  static const gamepadHint = 'Hold a button to drive.';
  static const joystick = 'Joystick';
  static const joystickHint = 'Move the joysticks to drive.';
  static const editLayout = 'Edit layout';
  static const editLayoutHint = 'Add, move and size your buttons.';
  static const savedLayouts = 'Saved layouts';
  static const savedLayoutsHint = 'Save your buttons. Use them again later.';
  static const selected = 'selected';
}
