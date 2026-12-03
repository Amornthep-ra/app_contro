import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../ui/gamepad_edit_metrics.dart';
import 'gamepad_edit_shared.dart';
import 'pad_edit_rules.dart';

export 'pad_edit_rules.dart';

/// One control in the layout editor: tap to select it, then drag to move
/// it or pinch to resize it. It can be dragged over other controls but not
/// left there: [onChanged] always gets a spot with room, the nearest one. Place it in a [Stack] the size of the pad.
class EditablePadControl extends StatefulWidget {
  EditablePadControl({
    required this.id,
    required this.rules,
    required this.panelSize,
    required this.layout,
    required this.allLayouts,
    required this.snapToGrid,
    required this.selected,
    required this.dimmed,
    required this.locked,
    required this.onSelect,
    required this.onChanged,
    required this.onStart,
    required this.onEnd,
    required this.onGuideChanged,
    required this.onCollision,
    required this.onBoundaryWarning,
    this.externalWarning = false,
    this.hitTestBehavior,
    this.selectionMask,
    required this.builder,
  }) : super(key: ValueKey('edit-$id'));

  final String id;
  final PadEditRules rules;
  final Size panelSize;
  final GamepadButtonLayout layout;

  /// Every control on the pad, this one included.
  final Map<String, GamepadButtonLayout> allLayouts;
  final bool snapToGrid;
  final bool selected;
  final bool dimmed;
  final bool locked;
  final bool externalWarning;
  final HitTestBehavior? hitTestBehavior;

  /// The control's shape, for the warning glow (null: a round glow).
  final Widget? selectionMask;
  final VoidCallback onSelect;
  final ValueChanged<GamepadButtonLayout> onChanged;
  final VoidCallback onStart;
  final VoidCallback onEnd;
  final ValueChanged<GamepadEditGuideState> onGuideChanged;
  final VoidCallback onCollision;
  final VoidCallback onBoundaryWarning;

  /// Draws the control; [highlighted] while it is selected or warned about.
  final Widget Function(BuildContext context, bool highlighted) builder;

  /// [children] of the pad with the selected control last, so a dragged one
  /// passes over the others.
  static List<Widget> selectedOnTop(Iterable<Widget> children) {
    bool isSelected(Widget w) => w is EditablePadControl && w.selected;
    return [
      ...children.where((w) => !isSelected(w)),
      ...children.where(isSelected),
    ];
  }

  @override
  State<EditablePadControl> createState() => _EditablePadControlState();
}

class _EditablePadControlState extends State<EditablePadControl> {
  Offset _startFocal = Offset.zero;
  GamepadButtonLayout _startLayout = const GamepadButtonLayout(0, 0, 0);

  /// True only while a drag that began on the already-selected control is
  /// running. A touch on an unselected control just selects it; the rest of
  /// that gesture must not move it, even though it is selected by then.
  bool _gestureActive = false;
  bool _colliding = false;

  /// Where the finger holds the control while there is no room for it
  /// there; null when it is drawn at its layout.
  GamepadButtonLayout? _held;

  /// Slides from where it was let go to the spot with room.
  bool _sliding = false;

  bool _nearEdge = false;

  double _px(String id, double size) =>
      widget.rules.diameter(id, size, widget.panelSize);

  Offset _centre(GamepadButtonLayout layout) =>
      layout.centreOn(widget.panelSize);

  @override
  void didUpdateWidget(EditablePadControl oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Locking cuts a drag off: it never reports its end.
    if (widget.locked) _forgetDrag();
  }

  void _forgetDrag() {
    _gestureActive = false;
    _held = null;
    _colliding = false;
    _nearEdge = false;
  }

  void _onScaleStart(ScaleStartDetails d) {
    _gestureActive = false;
    if (widget.locked) return;
    if (!widget.selected) {
      widget.onSelect();
      return;
    }
    _gestureActive = true;
    _sliding = false;
    _startFocal = d.focalPoint;
    _startLayout = widget.layout;
    _nearEdge = false;
    widget.onGuideChanged(GamepadEditGuideState.hidden);
    widget.onStart();
  }

  void _onScaleUpdate(ScaleUpdateDetails d) {
    if (!_gestureActive || widget.locked || !widget.selected) return;
    final rules = widget.rules;
    final moved = d.focalPoint - _startFocal;
    // A plain drag (scale 1) keeps the size; pinching stays within the
    // editor's range, never below a usable control.
    final size = d.scale == 1.0
        ? _startLayout.size
        : rules.clampSize(
            widget.id,
            _startLayout.size * d.scale,
            widget.panelSize,
          );
    final diameter = _px(widget.id, size);
    var centre = _centre(_startLayout) + moved;
    if (widget.snapToGrid) {
      centre = Offset(
        GamepadEditMetrics.snapToGrid(centre.dx),
        GamepadEditMetrics.snapToGrid(centre.dy),
      );
    }
    final lines = _linesNear(centre);
    final snapped = Offset(lines.x ?? centre.dx, lines.y ?? centre.dy);
    // Lining up must not push the control into a neighbour.
    if (_isFree(snapped, diameter) || !_isFree(centre, diameter)) {
      centre = snapped;
    }
    centre = _keepInside(centre, diameter);
    final hasRoom = !_crowds(centre, diameter / 2);
    // Only lines the control really is on.
    widget.onGuideChanged(
      GamepadEditGuideState(
        verticalX: hasRoom && lines.x == centre.dx
            ? centre.dx / widget.panelSize.width
            : null,
        horizontalY: hasRoom && lines.y == centre.dy
            ? centre.dy / widget.panelSize.height
            : null,
      ),
    );
    final here = GamepadButtonLayout.at(centre, size, widget.panelSize);
    final pinching = d.scale != 1.0;
    if (hasRoom != !_colliding) {
      setState(() => _colliding = !hasRoom);
      // Dragging over a control is fine; growing into one is refused.
      if (!hasRoom && pinching) {
        HapticFeedback.vibrate();
        widget.onCollision();
      }
    }
    if (hasRoom) {
      if (_held != null) setState(() => _held = null);
      widget.onChanged(here);
    } else if (!pinching) {
      setState(() => _held = here);
      final spot = _nearestRoom(centre, diameter);
      if (spot != null) {
        widget.onChanged(GamepadButtonLayout.at(spot, size, widget.panelSize));
      }
    }
  }

  /// The spot with room nearest to [centre]: on the grid while it is on.
  Offset? _nearestRoom(Offset centre, double diameter) {
    final find = widget.snapToGrid
        ? GamepadEditMetrics.freeSpotFor
        : GamepadEditMetrics.nearestFreeSpot;
    final spot = find(
      preferred: centre,
      radius: diameter / 2,
      centreArea: widget.rules.centreArea(widget.panelSize, diameter),
      others: [
        for (final other in widget.allLayouts.entries)
          if (other.key != widget.id)
            (_centre(other.value), _px(other.key, other.value.size) / 2),
      ],
    );
    return spot == null || _crowds(spot, diameter / 2) ? null : spot;
  }

  /// The lines [centre] is close enough to move onto; null for none.
  ({double? x, double? y}) _linesNear(Offset centre) {
    final lines = [
      widget.panelSize.center(Offset.zero),
      // With the grid on, the grid is what controls line up with.
      if (!widget.snapToGrid)
        for (final other in widget.allLayouts.entries)
          if (other.key != widget.id) _centre(other.value),
    ];
    return (
      x: _nearest(centre.dx, lines.map((line) => line.dx)),
      y: _nearest(centre.dy, lines.map((line) => line.dy)),
    );
  }

  /// The closest of [lines] within [PadEditRules.snapPx] of [value].
  static double? _nearest(double value, Iterable<double> lines) {
    double? best;
    for (final line in lines) {
      final away = (value - line).abs();
      if (away > PadEditRules.snapPx) continue;
      if (best == null || away < (value - best).abs()) best = line;
    }
    return best;
  }

  static Offset _clamped(Offset centre, Rect area) => Offset(
    GamepadEditMetrics.clampCentre(centre.dx, area.left, area.right),
    GamepadEditMetrics.clampCentre(centre.dy, area.top, area.bottom),
  );

  /// [centre] kept inside the pad's margins; warns at the edge.
  Offset _keepInside(Offset centre, double diameter) {
    final area = widget.rules.centreArea(widget.panelSize, diameter);
    final inside = _clamped(centre, area);
    final warn = widget.rules.edgeWarnPx;
    final nearEdge =
        inside != centre ||
        (inside.dx - area.left).abs() <= warn ||
        (area.right - inside.dx).abs() <= warn ||
        (inside.dy - area.top).abs() <= warn ||
        (area.bottom - inside.dy).abs() <= warn;
    if (nearEdge != _nearEdge) {
      setState(() => _nearEdge = nearEdge);
      if (nearEdge) widget.onBoundaryWarning();
    }
    return inside;
  }

  /// Whether [centre], once inside the pad, keeps clear of every neighbour.
  bool _isFree(Offset centre, double diameter) {
    final area = widget.rules.centreArea(widget.panelSize, diameter);
    return !_crowds(_clamped(centre, area), diameter / 2);
  }

  bool _crowds(Offset centre, double radius) {
    final from = _centre(widget.layout);
    final fromRadius = _px(widget.id, widget.layout.size) / 2;
    return widget.allLayouts.entries.any(
      (other) =>
          other.key != widget.id &&
          GamepadEditMetrics.crowdsNeighbour(
            fromCentre: from,
            fromRadius: fromRadius,
            toCentre: centre,
            toRadius: radius,
            otherCentre: _centre(other.value),
            otherRadius: _px(other.key, other.value.size) / 2,
          ),
    );
  }

  void _onScaleEnd(ScaleEndDetails _) {
    final began = _gestureActive;
    if (!began) return;
    widget.onGuideChanged(GamepadEditGuideState.hidden);
    setState(() {
      _sliding = _held != null;
      _forgetDrag();
    });
    widget.onEnd();
  }

  @override
  Widget build(BuildContext context) {
    final layout = _held ?? widget.layout;
    final diameter = _px(widget.id, layout.size);
    final area = widget.rules.centreArea(widget.panelSize, diameter);
    final centre = _clamped(_centre(layout), area);
    final warning = _colliding || _nearEdge || widget.externalWarning;
    return AnimatedPositioned(
      duration: _sliding ? const Duration(milliseconds: 150) : Duration.zero,
      curve: Curves.easeOutCubic,
      onEnd: () => _sliding = false,
      left: centre.dx - diameter / 2,
      top: centre.dy - diameter / 2,
      child: GestureDetector(
        behavior: widget.hitTestBehavior,
        onScaleStart: widget.locked ? null : _onScaleStart,
        onScaleUpdate: widget.locked ? null : _onScaleUpdate,
        onScaleEnd: widget.locked ? null : _onScaleEnd,
        onTap: widget.onSelect,
        child: SizedBox.square(
          dimension: diameter,
          child: GamepadEditSelectionVisual(
            selected: widget.selected,
            dimmed: widget.dimmed,
            warning: warning,
            selectionMask: widget.selectionMask,
            child: widget.builder(context, widget.selected || warning),
          ),
        ),
      ),
    );
  }
}
