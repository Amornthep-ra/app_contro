import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../ui/gamepad_edit_metrics.dart';
import 'gamepad_edit_shared.dart';

/// What came of making a control bigger or smaller.
enum PadResizeResult {
  done,

  /// Already the biggest (or smallest) size.
  sizeLimit,

  /// It would go past the pad's edge.
  edge,

  /// It would crowd another control.
  overlap,
}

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

  /// [value] within the sizes control [id] may have on [panel]; the smallest
  /// one when the pad is too small for the whole range.
  double clampSize(String id, double value, Size panel) {
    final min = minSize(id, panel);
    return value.clamp(min, math.max(min, maxSize(id)));
  }

  /// [layout] with the controls in [order] moved, where needed, to fit
  /// inside the pad's margins without overlapping (see
  /// [GamepadEditMetrics.fitLayout]). Returns [layout] itself when nothing
  /// had to move.
  Map<String, GamepadButtonLayout> fit(
    Size panel,
    Iterable<String> order,
    Map<String, GamepadButtonLayout> layout,
  ) {
    // Nothing fits on a pad with no room, and x / 0 would be NaN.
    if (panel.isEmpty) return layout;
    final placed = [
      for (final id in order)
        if (layout[id] != null) (id, layout[id]!),
    ];
    final fitted = GamepadEditMetrics.fitLayout(
      panel: panel,
      pad: edge,
      controls: [
        for (final (id, l) in placed)
          (l.centreOn(panel), diameter(id, l.size, panel) / 2),
      ],
    );
    Map<String, GamepadButtonLayout>? out;
    for (var i = 0; i < placed.length; i++) {
      final (id, l) = placed[i];
      if ((fitted[i] - l.centreOn(panel)).distance <= 0.5) continue;
      out ??= Map<String, GamepadButtonLayout>.from(layout);
      out[id] = GamepadButtonLayout.at(fitted[i], l.size, panel);
    }
    return out ?? layout;
  }

  /// [wanted] for control [id], moved to the nearest spot that does not
  /// crowd [others].
  GamepadButtonLayout freeSpot(
    String id,
    GamepadButtonLayout wanted,
    Size panel,
    Map<String, GamepadButtonLayout> others,
  ) {
    final size = diameter(id, wanted.size, panel);
    final spot = GamepadEditMetrics.freeSpotFor(
      preferred: wanted.centreOn(panel),
      radius: size / 2,
      centreArea: centreArea(panel, size),
      others: [
        for (final other in others.entries)
          if (other.key != id)
            (
              other.value.centreOn(panel),
              diameter(other.key, other.value.size, panel) / 2,
            ),
      ],
    );
    return GamepadButtonLayout.at(spot, wanted.size, panel);
  }

  /// Control [id] made [delta] bigger (or smaller) where it is, and why not
  /// when it cannot be (the layout is null then).
  ///
  /// Shrinking is always allowed: it is how a control that an older layout
  /// or another screen size left past the edge gets fixed.
  (PadResizeResult, GamepadButtonLayout?) resize(
    String id,
    double delta,
    Size panel,
    Map<String, GamepadButtonLayout> layout,
  ) {
    final current = layout[id]!;
    final size = clampSize(id, current.size + delta, panel);
    if (delta < 0 ? size >= current.size : size <= current.size) {
      return (PadResizeResult.sizeLimit, null);
    }
    final centre = current.centreOn(panel);
    final next = diameter(id, size, panel);
    final area = centreArea(panel, next);
    if (size > current.size &&
        (centre.dx < area.left ||
            centre.dx > area.right ||
            centre.dy < area.top ||
            centre.dy > area.bottom)) {
      return (PadResizeResult.edge, null);
    }
    for (final other in layout.entries) {
      if (other.key == id) continue;
      if (GamepadEditMetrics.crowdsNeighbour(
        fromCentre: centre,
        fromRadius: diameter(id, current.size, panel) / 2,
        toCentre: centre,
        toRadius: next / 2,
        otherCentre: other.value.centreOn(panel),
        otherRadius: diameter(other.key, other.value.size, panel) / 2,
      )) {
        return (PadResizeResult.overlap, null);
      }
    }
    return (PadResizeResult.done, current.copyWith(size: size));
  }
}
