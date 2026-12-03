import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../ui/gamepad_edit_metrics.dart';
import 'gamepad_edit_shared.dart';

/// What the layout editor needs to know about a pad: how big its controls
/// are drawn, how far from the edge they stay, and how they snap.
@immutable
class PadEditRules {
  const PadEditRules({
    required this.edge,
    required this.edgeWarnPx,
    required this.diameter,
    required this.minSize,
    required this.maxSize,
    this.alignsWith,
    this.wideCentreSnap,
    this.pinchResize = true,
    this.nearCollisionWarning = false,
  });

  /// Space kept between a control and each side of the pad.
  final EdgeInsets edge;

  /// A control this close to [edge] gets the red warning.
  final double edgeWarnPx;

  /// Drawn and touched diameter of control [id] at [size] on [panel].
  final double Function(String id, double size, Size panel) diameter;

  /// Smallest and largest size the editor gives control [id].
  final double Function(String id, Size panel) minSize;
  final double Function(String id) maxSize;

  /// Whether dragging [id] snaps in line with [other]; null for never.
  final bool Function(String id, String other)? alignsWith;

  /// Whether [id] snaps to the pad's centre from further away, by a share
  /// of the pad instead of [snapPx]; null for never.
  final bool Function(String id)? wideCentreSnap;

  /// Two fingers resize the selected control.
  final bool pinchResize;

  /// Warns when a dragged control comes within [nearPx] of the smallest
  /// gap, not only when it would break it.
  final bool nearCollisionWarning;

  static const double snapPx = 5.0;
  static const double nearPx = 10.0;

  /// Where the centre of a control [diameter] wide may go on [panel].
  Rect centreArea(Size panel, double diameter) => Rect.fromLTRB(
    edge.left + diameter / 2,
    edge.top + diameter / 2,
    panel.width - edge.right - diameter / 2,
    panel.height - edge.bottom - diameter / 2,
  );
}

/// One control in the layout editor: tap to select it, then drag to move
/// it or pinch to resize it. Place it in a [Stack] the size of the pad.
class EditablePadControl extends StatefulWidget {
  const EditablePadControl({
    super.key,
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
  });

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

  @override
  State<EditablePadControl> createState() => _EditablePadControlState();
}

class _EditablePadControlState extends State<EditablePadControl> {
  /// Share of the pad within which a [PadEditRules.wideCentreSnap] control
  /// shows the centre guide, and snaps to it.
  static const double _wideGuideShare = 0.035;
  static const double _wideSnapShare = 0.018;

  Offset _startFocal = Offset.zero;
  GamepadButtonLayout _startLayout = const GamepadButtonLayout(0, 0, 0);

  /// True only while a drag that began on the already-selected control is
  /// running. A touch on an unselected control just selects it; the rest of
  /// that gesture must not move it, even though it is selected by then.
  bool _gestureActive = false;
  bool _dragging = false;
  bool _colliding = false;

  /// Near another control (only with [PadEditRules.nearCollisionWarning]).
  bool _nearCollision = false;
  bool _nearEdge = false;

  double _px(String id, double size) =>
      widget.rules.diameter(id, size, widget.panelSize);

  Offset _centre(GamepadButtonLayout layout) => Offset(
    layout.cx * widget.panelSize.width,
    layout.cy * widget.panelSize.height,
  );

  void _onScaleStart(ScaleStartDetails d) {
    _gestureActive = false;
    if (widget.locked) return;
    if (!widget.selected) {
      widget.onSelect();
      return;
    }
    _gestureActive = true;
    _startFocal = d.focalPoint;
    _startLayout = widget.layout;
    _dragging = false;
    _nearEdge = false;
    widget.onGuideChanged(const GamepadEditGuideState.hidden());
    widget.onStart();
  }

  void _onScaleUpdate(ScaleUpdateDetails d) {
    if (!_gestureActive || widget.locked || !widget.selected) return;
    final rules = widget.rules;
    final moved = d.focalPoint - _startFocal;
    if (!_dragging && (moved.dx.abs() > 1 || moved.dy.abs() > 1)) {
      setState(() => _dragging = true);
    }
    // A plain drag (scale 1) keeps the size; pinching stays within the
    // editor's range, never below a usable control.
    final size = d.scale == 1.0 || !rules.pinchResize
        ? _startLayout.size
        : (_startLayout.size * d.scale).clamp(
            rules.minSize(widget.id, widget.panelSize),
            rules.maxSize(widget.id),
          );
    final diameter = _px(widget.id, size);
    var centre = _centre(_startLayout) + moved;
    if (widget.snapToGrid) {
      centre = Offset(
        GamepadEditMetrics.snapToGrid(centre.dx),
        GamepadEditMetrics.snapToGrid(centre.dy),
      );
    }
    centre = _snap(centre);
    centre = _keepInside(centre, diameter);
    if (!_hasRoom(centre, diameter / 2)) return;
    widget.onChanged(
      GamepadButtonLayout(
        centre.dx / widget.panelSize.width,
        centre.dy / widget.panelSize.height,
        size,
      ),
    );
  }

  /// [centre] moved onto a guide it is close to, and the guides shown.
  Offset _snap(Offset centre) {
    final w = widget.panelSize.width;
    final h = widget.panelSize.height;
    if (widget.rules.wideCentreSnap?.call(widget.id) ?? false) {
      final awayX = (centre.dx / w - 0.5).abs();
      final awayY = (centre.dy / h - 0.5).abs();
      final snapX = awayX <= _wideSnapShare;
      final snapY = awayY <= _wideSnapShare;
      widget.onGuideChanged(
        GamepadEditGuideState(
          showVertical: awayX <= _wideGuideShare,
          showHorizontal: awayY <= _wideGuideShare,
          verticalX: 0.5,
          horizontalY: 0.5,
          snap: snapX || snapY,
        ),
      );
      return Offset(snapX ? w / 2 : centre.dx, snapY ? h / 2 : centre.dy);
    }
    final lines = [
      Offset(w / 2, h / 2),
      for (final other in widget.allLayouts.entries)
        if (other.key != widget.id &&
            (widget.rules.alignsWith?.call(widget.id, other.key) ?? false))
          _centre(other.value),
    ];
    final x = _nearest(centre.dx, lines.map((line) => line.dx));
    final y = _nearest(centre.dy, lines.map((line) => line.dy));
    widget.onGuideChanged(
      GamepadEditGuideState(
        showVertical: x != null,
        showHorizontal: y != null,
        verticalX: x == null ? null : x / w,
        horizontalY: y == null ? null : y / h,
        snap: x != null || y != null,
      ),
    );
    return Offset(x ?? centre.dx, y ?? centre.dy);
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

  /// [centre] kept inside the pad's margins; warns at the edge.
  Offset _keepInside(Offset centre, double diameter) {
    final area = widget.rules.centreArea(widget.panelSize, diameter);
    final inside = Offset(
      GamepadEditMetrics.clampCentre(centre.dx, area.left, area.right),
      GamepadEditMetrics.clampCentre(centre.dy, area.top, area.bottom),
    );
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

  /// Whether the control may be at [centre]; warns when it may not.
  bool _hasRoom(Offset centre, double radius) {
    final from = _centre(widget.layout);
    final fromRadius = _px(widget.id, widget.layout.size) / 2;
    var collides = false;
    var near = false;
    for (final entry in widget.allLayouts.entries) {
      if (entry.key == widget.id) continue;
      final otherCentre = _centre(entry.value);
      final otherRadius = _px(entry.key, entry.value.size) / 2;
      if (GamepadEditMetrics.crowdsNeighbour(
        fromCentre: from,
        fromRadius: fromRadius,
        toCentre: centre,
        toRadius: radius,
        otherCentre: otherCentre,
        otherRadius: otherRadius,
      )) {
        collides = true;
        near = true;
        break;
      }
      final gap = (centre - otherCentre).distance - radius - otherRadius;
      if (gap < GamepadEditMetrics.minControlGap + PadEditRules.nearPx) {
        near = true;
      }
    }
    near = near && widget.rules.nearCollisionWarning;
    if (near != _nearCollision) setState(() => _nearCollision = near);
    if (collides != _colliding) {
      setState(() => _colliding = collides);
      if (collides) {
        HapticFeedback.vibrate();
        widget.onCollision();
      }
    }
    return !collides;
  }

  void _onScaleEnd(ScaleEndDetails _) {
    final began = _gestureActive;
    _gestureActive = false;
    if (!began) return;
    widget.onGuideChanged(const GamepadEditGuideState.hidden());
    setState(() {
      _colliding = false;
      _nearCollision = false;
      _dragging = false;
      _nearEdge = false;
    });
    widget.onEnd();
  }

  @override
  Widget build(BuildContext context) {
    final diameter = _px(widget.id, widget.layout.size);
    final area = widget.rules.centreArea(widget.panelSize, diameter);
    final centre = _centre(widget.layout);
    final warning =
        _colliding || _nearCollision || _nearEdge || widget.externalWarning;
    return Positioned(
      left:
          GamepadEditMetrics.clampCentre(centre.dx, area.left, area.right) -
          diameter / 2,
      top:
          GamepadEditMetrics.clampCentre(centre.dy, area.top, area.bottom) -
          diameter / 2,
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
