// lib/core/widgets/control_speed_panel.dart
import 'package:flutter/material.dart';

import '../ui/clean_palette.dart';
import '../ui/clean_tokens.dart';
import '../ui/control_speed.dart';

/// The Speed panel of 4 BTN and 8 BTN: one row, 64 px tall.
///
/// `[Lo | Med | Hi]  Drive (−) ──●── (+) 50   Turn (−) ──●── (+) 50`
///
/// Lo / Med / Hi set Drive and Turn to 25 / 50 / 100 in one tap (the page
/// closes the panel then, see [onLevelPicked]); the sliders and the
/// −/+ steps (1 at a time) fine-tune. − / + are left out on narrow screens
/// ([showSteppers]) so the panel stays one row. Every control has a 48 px
/// target.
class ControlSpeedPanel extends StatelessWidget {
  const ControlSpeedPanel({
    super.key,
    required this.speed,
    required this.onChanged,
    required this.onLevelPicked,
    required this.width,
    this.showSteppers = true,
  });

  /// Panel width with − / + (and without them), for laying it out under
  /// the Speed button before it is built.
  static const double widthWithSteppers = 734;
  static const double widthWithoutSteppers = 582;
  static const double height = 64;
  static const double step = 1;

  /// Width for a screen [available] wide: − / + only when they fit.
  static ({double width, bool steppers}) sizeFor(double available) =>
      available >= widthWithSteppers
      ? (width: widthWithSteppers, steppers: true)
      : (
          width: available < widthWithoutSteppers
              ? available
              : widthWithoutSteppers,
          steppers: false,
        );

  final ControlSpeed speed;
  final ValueChanged<ControlSpeed> onChanged;
  final ValueChanged<ControlSpeedLevel> onLevelPicked;
  final double width;
  final bool showSteppers;

  @override
  Widget build(BuildContext context) {
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.2,
      child: Material(
        type: MaterialType.transparency,
        child: Container(
          key: const ValueKey('control-speed-panel'),
          width: width,
          height: height,
          padding: const EdgeInsets.symmetric(horizontal: CleanSpace.sm),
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
          child: Row(
            children: [
              _LevelSegments(
                selected: speed.exactLevel,
                onPicked: (level) {
                  onChanged(ControlSpeed.forLevel(level));
                  onLevelPicked(level);
                },
              ),
              const SizedBox(width: CleanSpace.md),
              Expanded(
                child: _SpeedAxis(
                  label: 'Drive',
                  value: speed.drive,
                  showSteppers: showSteppers,
                  onChanged: (v) => onChanged(speed.copyWith(drive: v)),
                ),
              ),
              const SizedBox(width: CleanSpace.lg),
              Expanded(
                child: _SpeedAxis(
                  label: 'Turn',
                  value: speed.turn,
                  showSteppers: showSteppers,
                  onChanged: (v) => onChanged(speed.copyWith(turn: v)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LevelSegments extends StatelessWidget {
  const _LevelSegments({required this.selected, required this.onPicked});

  final ControlSpeedLevel? selected;
  final ValueChanged<ControlSpeedLevel> onPicked;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: CleanSpace.minTap,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: CleanPalette.well,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final level in ControlSpeedLevel.values)
            _segment(level, selected == level),
        ],
      ),
    );
  }

  Widget _segment(ControlSpeedLevel level, bool isSelected) {
    return Semantics(
      button: true,
      selected: isSelected,
      label: 'Speed ${level.label}',
      excludeSemantics: true,
      child: Material(
        color: isSelected ? CleanPalette.ink : Colors.transparent,
        borderRadius: BorderRadius.circular(11),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey('speed-level-${level.label}'),
          onTap: () => onPicked(level),
          child: SizedBox(
            width: 52,
            child: Center(
              child: Text(
                level.label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: isSelected ? Colors.white : CleanPalette.ink,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SpeedAxis extends StatelessWidget {
  const _SpeedAxis({
    required this.label,
    required this.value,
    required this.showSteppers,
    required this.onChanged,
  });

  final String label;
  final int value;
  final bool showSteppers;
  final ValueChanged<int> onChanged;

  Widget _stepper(IconData icon, String tooltip, int delta) {
    final next = (value + delta).clamp(0, 100);
    final enabled = next != value;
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
              color: CleanPalette.well,
              shape: const CircleBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: enabled ? () => onChanged(next) : null,
                child: SizedBox.square(
                  dimension: 36,
                  child: Icon(
                    icon,
                    size: 18,
                    color: enabled ? CleanPalette.ink : CleanPalette.inkMuted,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final step = ControlSpeedPanel.step.toInt();
    return Row(
      children: [
        SizedBox(
          width: 38,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.clip,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: CleanPalette.inkSoft,
            ),
          ),
        ),
        if (showSteppers)
          _stepper(Icons.remove_rounded, '$label −$step', -step),
        Expanded(
          child: SizedBox(
            height: CleanSpace.minTap,
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 4,
                activeTrackColor: CleanPalette.ink,
                inactiveTrackColor: CleanPalette.border,
                thumbColor: CleanPalette.ink,
                overlayColor: CleanPalette.ink.withValues(alpha: .08),
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 9),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 18),
                trackShape: const RoundedRectSliderTrackShape(),
              ),
              child: Slider(
                key: ValueKey('speed-slider-$label'),
                value: value.toDouble(),
                max: 100,
                divisions: 100,
                semanticFormatterCallback: (v) => '$label ${v.round()}',
                onChanged: (v) => onChanged(v.round()),
              ),
            ),
          ),
        ),
        if (showSteppers) _stepper(Icons.add_rounded, '$label +$step', step),
        SizedBox(
          width: 30,
          child: Text(
            '$value',
            key: ValueKey('speed-value-$label'),
            textAlign: TextAlign.right,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: CleanPalette.ink,
              fontFeatures: CleanText.tabular,
            ),
          ),
        ),
      ],
    );
  }
}
