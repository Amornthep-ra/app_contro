import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../ble/ble_presentation_state.dart';
import '../ui/clean_palette.dart';

TextStyle gamepadControlTextStyle(BuildContext context) =>
    (Theme.of(context).textTheme.bodyMedium ?? const TextStyle()).copyWith(
      fontSize: 12,
      fontWeight: FontWeight.w600,
      height: 1,
      letterSpacing: 0,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

/// Measurements are shared by PreferredSize and the rendered rows.
///
/// Labels: '' is a 48 px icon slot (Back, Settings), '@start' the
/// Start/Stop capsule, '@ble' the Bluetooth badge, '@speed:' + text a
/// pill with a chevron; anything else is a text pill.
///
/// The first [leadingCount] items (Back, then Start/Stop) are pinned to the
/// left edge and the last item (Settings) to the right edge; the items in
/// between are centred. Pinned items keep the larger [edgeGap] around them.
class GamepadControlLayout {
  static const double controlGap = 6;
  static const double edgeActionGap = 16;

  /// Horizontal padding (both sides) plus slack of a read-only telemetry
  /// pill ("CMD = 0 | Med = 2", "X:0.00 Y:0.00").
  static const double telemetryChrome = 14;

  /// Extra space between Back and Start/Stop, so a thumb reaching for one
  /// does not hit the other (Back leaves the page).
  static const double backStartExtraGap = 8;

  /// Text style of the Start/Stop capsule's label (on the theme's body
  /// font, so measuring and drawing use the same glyphs).
  static TextStyle startStopTextStyle(BuildContext context) =>
      (Theme.of(context).textTheme.bodyMedium ?? const TextStyle()).copyWith(
        fontSize: 14,
        fontWeight: FontWeight.w700,
        height: 1,
        letterSpacing: 0,
      );

  /// Start/Stop capsule: icon (18), gap (6) and 14 px padding each side
  /// around the longer of "Start" / "Stop".
  static const double _startStopChrome = 18 + 6 + 28;

  GamepadControlLayout(
    this.widths,
    this.rows,
    this.itemHeight,
    this.visualHeight,
    this.edgeGap, {
    this.leadingCount = 1,
    this.compactBle = false,
    this.compactStart = false,
  });
  final List<double> widths;
  final List<List<int>> rows;
  final double itemHeight;
  final double visualHeight;
  final double edgeGap;
  final int leadingCount;

  /// True when the BLE badge shows short labels so the toolbar fits one row.
  final bool compactBle;

  /// True when Start/Stop shows only its ▶ / ■ (no word) so the toolbar
  /// fits one row on a narrow screen; tried after [compactBle].
  final bool compactStart;

  double get height =>
      8 + rows.length * itemHeight + (rows.length - 1) * controlGap;

  double gapBefore(int index) =>
      gapBeforeIndex(index, widths.length, edgeGap, leadingCount: leadingCount);

  factory GamepadControlLayout.measure(
    BuildContext context,
    List<String> labels, {
    int leadingCount = 1,
  }) {
    var best = _measure(context, labels, leadingCount, compactBle: false);
    // Shorten what can be shortened, one step at a time, until it fits one
    // row: the Bluetooth wording first, then Start/Stop's word.
    for (final (ble, start) in [(true, false), (true, true)]) {
      if (best.rows.length == 1) break;
      if (ble && !labels.contains('@ble') && !start) continue;
      if (start && !labels.contains('@start')) continue;
      final next = _measure(
        context,
        labels,
        leadingCount,
        compactBle: ble && labels.contains('@ble'),
        compactStart: start,
      );
      if (next.rows.length < best.rows.length) best = next;
    }
    return best;
  }

  static GamepadControlLayout _measure(
    BuildContext context,
    List<String> labels,
    int leadingCount, {
    required bool compactBle,
    bool compactStart = false,
  }) {
    final style = gamepadControlTextStyle(context);
    final scaler = MediaQuery.textScalerOf(context);
    double measure(String text) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: Directionality.of(context),
        textScaler: scaler,
      )..layout();
      final width = painter.width.ceilToDouble();
      painter.dispose();
      return width;
    }

    Iterable<String> bleLabels() => BlePresentationKind.values.map((kind) {
      final state = BlePresentationState(kind);
      return compactBle ? state.shortLabel : state.label;
    });

    final available = math.max(
      48.0,
      MediaQuery.sizeOf(context).width -
          MediaQuery.paddingOf(context).horizontal -
          24,
    );
    double measureStartStop() {
      var widest = 0.0;
      for (final text in const ['Start', 'Stop']) {
        final painter = TextPainter(
          text: TextSpan(text: text, style: startStopTextStyle(context)),
          textDirection: Directionality.of(context),
          textScaler: scaler,
        )..layout();
        widest = math.max(widest, painter.width.ceilToDouble());
        painter.dispose();
      }
      // +2: rounding slack between measuring and drawing.
      return math.max(88.0, widest + _startStopChrome + 2);
    }

    final widths = labels.map((label) {
      if (label.isEmpty) return 48.0;
      if (label == '@start') return compactStart ? 48.0 : measureStartStop();
      if (label == '@ble') {
        return math.max(48.0, bleLabels().map(measure).reduce(math.max) + 38);
      }
      if (label.startsWith('@speed:')) {
        return math.max(48.0, measure(label.substring(7)) + 36);
      }
      // Read-only telemetry: 6 px padding each side plus 2 px slack.
      return math.max(48.0, measure(label) + telemetryChrome);
    }).toList();
    double visualHeight = math.max(30.0, scaler.scale(12) + 12);
    for (var i = 0; i < widths.length; i++) {
      widths[i] = math.min(
        widths[i],
        labels[i] == '@ble' ? math.max(48, available - 54) : available,
      );
      final label = labels[i];
      if (label.isEmpty || label == '@start') continue;
      final samples = label == '@ble'
          ? bleLabels()
          : [label.startsWith('@speed:') ? label.substring(7) : label];
      final extra = label == '@ble'
          ? 40
          : label.startsWith('@speed:')
          ? 36
          : telemetryChrome;
      for (final sample in samples) {
        final painter = TextPainter(
          text: TextSpan(text: sample, style: style),
          textDirection: Directionality.of(context),
          textScaler: scaler,
        )..layout(maxWidth: math.max(1, widths[i] - extra));
        visualHeight = math.max(visualHeight, painter.height + 12);
        painter.dispose();
      }
    }
    final edgeGap = scaler.scale(1) <= 1.3 ? edgeActionGap : controlGap;
    final rows = <List<int>>[[]];
    double used = 0;
    for (var i = 0; i < widths.length; i++) {
      final gap = gapBeforeIndex(
        i,
        widths.length,
        edgeGap,
        leadingCount: leadingCount,
      );
      if (rows.last.isNotEmpty && used + gap + widths[i] > available) {
        rows.add([]);
        used = 0;
      }
      used += (rows.last.isEmpty ? 0 : gap) + widths[i];
      rows.last.add(i);
    }
    return GamepadControlLayout(
      widths,
      rows,
      math.max(48, visualHeight),
      visualHeight,
      edgeGap,
      leadingCount: leadingCount,
      compactBle: compactBle,
      compactStart: compactStart,
    );
  }

  /// Left edge of slot [index] inside a toolbar [rowWidth] wide, measured
  /// from the start of the toolbar's content area (inside its 12 px padding).
  ///
  /// Mirrors how [GamepadControlRows] places pinned and centred items, so a
  /// panel can be lined up under a toolbar control without measuring it.
  double slotLeft(int index, double rowWidth) {
    final row = rows.firstWhere((r) => r.contains(index));
    final last = widths.length - 1;
    final pinEdges = widths.length >= 2;
    final leading = [
      if (pinEdges)
        for (final i in row)
          if (i < leadingCount && i != last) i,
    ];
    final pinEnd = pinEdges && row.last == last && last >= leadingCount;
    final middle = [
      for (final i in row)
        if (!leading.contains(i) && !(pinEnd && i == last)) i,
    ];

    double runWidth(List<int> items) {
      var width = 0.0;
      for (final i in items) {
        if (i != items.first) width += gapBefore(i);
        width += widths[i];
      }
      return width;
    }

    double leftIn(List<int> items, double start) {
      var x = start;
      for (final i in items) {
        if (i != items.first) x += gapBefore(i);
        if (i == index) return x;
        x += widths[i];
      }
      throw ArgumentError.value(index, 'index', 'not in this run');
    }

    if (pinEnd && index == last) return rowWidth - widths[last];
    if (leading.contains(index)) return leftIn(leading, 0);
    if (leading.isEmpty && !pinEnd) {
      return leftIn(row, (rowWidth - runWidth(row)) / 2);
    }
    final regionStart = leading.isEmpty
        ? 0.0
        : runWidth(leading) + gapBefore(middle.first);
    final regionEnd = pinEnd
        ? rowWidth - widths[last] - gapBefore(last)
        : rowWidth;
    return leftIn(
      middle,
      regionStart + (regionEnd - regionStart - runWidth(middle)) / 2,
    );
  }

  /// Pinned items (the leading group and the last item) get [edgeGap] on
  /// their inner side; items in the middle get [controlGap]. With Back and
  /// Start/Stop both pinned, Start sits [backStartExtraGap] further out.
  static double gapBeforeIndex(
    int index,
    int itemCount,
    double edgeGap, {
    int leadingCount = 1,
  }) {
    if (index == 1 && leadingCount >= 2) return edgeGap + backStartExtraGap;
    return (index >= 1 && index <= leadingCount) || index == itemCount - 1
        ? edgeGap
        : controlGap;
  }
}

/// Floats a dropdown panel just under the control toolbar, its left edge
/// lined up with toolbar slot [slotIndex], or centred on the toolbar row when
/// it is too wide to start there (see [dropdownLeft]).
///
/// Put it in the page's top-level [Stack], after the [Scaffold], so it covers
/// the controls instead of pushing them down while it is open.
class GamepadToolbarDropdown extends StatelessWidget {
  const GamepadToolbarDropdown({
    super.key,
    required this.layout,
    required this.slotIndex,
    required this.panelWidth,
    required this.child,
    this.gap = 4,
  });

  final GamepadControlLayout layout;
  final int slotIndex;
  final double panelWidth;
  final Widget child;

  /// Space between the bottom of the toolbar and the top of the panel.
  final double gap;

  /// Left edge of a [panelWidth] panel in a toolbar row [rowWidth] wide that
  /// starts at [contentLeft]: under its slot ([slotLeft], row-relative) when
  /// it fits from there, else centred on the row, so it sits the same way
  /// whichever side a camera cutout widens the safe area.
  static double dropdownLeft({
    required double contentLeft,
    required double rowWidth,
    required double slotLeft,
    required double panelWidth,
  }) {
    if (slotLeft + panelWidth <= rowWidth) return contentLeft + slotLeft;
    return contentLeft + math.max(0.0, (rowWidth - panelWidth) / 2);
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final padding = MediaQuery.paddingOf(context);
    // The toolbar content sits inside the safe area plus 12 px each side.
    final contentLeft = padding.left + 12;
    final rowWidth = size.width - padding.horizontal - 24;
    final left = dropdownLeft(
      contentLeft: contentLeft,
      rowWidth: rowWidth,
      slotLeft: layout.slotLeft(slotIndex, rowWidth),
      panelWidth: panelWidth,
    );
    return Positioned(
      left: left,
      top: padding.top + layout.height + gap,
      // Outside the Scaffold, so give sliders and ink splashes a Material.
      child: Material(type: MaterialType.transparency, child: child),
    );
  }
}

class GamepadControlScope extends InheritedWidget {
  const GamepadControlScope({
    super.key,
    required this.layout,
    required super.child,
  });
  final GamepadControlLayout layout;
  static GamepadControlLayout? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<GamepadControlScope>()?.layout;
  @override
  bool updateShouldNotify(GamepadControlScope oldWidget) =>
      layout != oldWidget.layout;
}

/// Lays out the control toolbar.
///
/// The first item (Back) is pinned to the left edge and the last item
/// (Settings) to the right edge, like a normal app bar; everything else is
/// centred between them. Rows wrap when the text is too large to fit.
class GamepadControlRows extends StatelessWidget {
  const GamepadControlRows({
    super.key,
    required this.layout,
    required this.children,
  });
  final GamepadControlLayout layout;
  final List<Widget> children;

  Widget _slot(int i) => SizedBox(
    key: ValueKey('gamepad-control-slot-$i'),
    width: layout.widths[i],
    height: layout.itemHeight,
    child: children[i],
  );

  Widget _centredRun(List<int> items) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (final i in items) ...[
        if (i != items.first) SizedBox(width: layout.gapBefore(i)),
        _slot(i),
      ],
    ],
  );

  Widget _row(List<int> row, {required bool pinEdges}) {
    final last = layout.widths.length - 1;
    final leading = [
      if (pinEdges)
        for (final i in row)
          if (i < layout.leadingCount && i != last) i,
    ];
    final pinEnd = pinEdges && row.last == last && last >= layout.leadingCount;
    final middle = [
      for (final i in row)
        if (!leading.contains(i) && !(pinEnd && i == last)) i,
    ];
    if (leading.isEmpty && !pinEnd) return _centredRun(row);
    final leadingRun = leading.isEmpty ? null : _centredRun(leading);
    if (middle.isEmpty) {
      return Row(
        mainAxisAlignment: leadingRun != null && pinEnd
            ? MainAxisAlignment.spaceBetween
            : (leadingRun != null
                  ? MainAxisAlignment.start
                  : MainAxisAlignment.end),
        children: [?leadingRun, if (pinEnd) _slot(last)],
      );
    }
    // Widths and gaps match GamepadControlLayout.measure, so a row that fit
    // there fits here; the spare width is split evenly around the middle.
    return Row(
      children: [
        ?leadingRun,
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(
              left: leadingRun != null ? layout.gapBefore(middle.first) : 0,
              right: pinEnd ? layout.gapBefore(last) : 0,
            ),
            child: Center(child: _centredRun(middle)),
          ),
        ),
        if (pinEnd) _slot(last),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    assert(children.length == layout.widths.length);
    return LayoutBuilder(
      builder: (context, constraints) {
        // Pinning needs a bounded width and at least Back + Settings.
        final pinEdges =
            constraints.hasBoundedWidth && layout.widths.length >= 2;
        final rows = [
          for (var r = 0; r < layout.rows.length; r++) ...[
            if (r > 0) const SizedBox(height: GamepadControlLayout.controlGap),
            _row(layout.rows[r], pinEdges: pinEdges),
          ],
        ];
        if (!pinEdges) {
          return Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: rows),
          );
        }
        return Align(
          alignment: Alignment.center,
          child: SizedBox(
            width: constraints.maxWidth,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: rows,
            ),
          ),
        );
      },
    );
  }
}

class GamepadControlPill extends StatelessWidget {
  const GamepadControlPill({
    super.key,
    required this.label,
    this.onTap,
    this.onTapDown,
    this.icon,
    this.trailing,
    this.color,
    this.backgroundColor,
    this.accent = const Color(0xFF9B6BCC),
    this.selected = false,
    this.semanticLabel,
  });
  final String label;
  final VoidCallback? onTap;
  final GestureTapDownCallback? onTapDown;
  final Widget? icon;
  final Widget? trailing;
  final Color? color;
  final Color? backgroundColor;
  final Color accent;
  final bool selected;
  final String? semanticLabel;
  @override
  Widget build(BuildContext context) {
    // Clean style: buttons (Speed, Bluetooth) are white with a hairline;
    // read-only telemetry sits quietly on grey with no border, so it does
    // not look tappable.
    final interactive = onTap != null;
    final ink =
        color ?? (interactive ? CleanPalette.ink : CleanPalette.inkSoft);
    final layout = GamepadControlScope.of(context)!;
    final surface =
        backgroundColor ??
        (interactive
            ? (selected ? CleanPalette.well : CleanPalette.surface)
            : CleanPalette.well);
    final Border? border = interactive
        // Same 1 px width open or closed: the border is part of the
        // padding (Ink), and a wider one made "Speed · Med" wrap.
        ? Border.all(color: selected ? CleanPalette.ink : CleanPalette.border)
        : null;
    return Semantics(
      button: interactive,
      onTap: onTap,
      label: semanticLabel ?? label,
      excludeSemantics: true,
      child: Tooltip(
        message: semanticLabel ?? label,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            onTapDown: onTapDown,
            borderRadius: BorderRadius.circular(999),
            overlayColor: WidgetStateProperty.resolveWith((states) {
              if (states.contains(WidgetState.pressed)) {
                return CleanPalette.ink.withValues(alpha: .08);
              }
              if (states.contains(WidgetState.focused) ||
                  states.contains(WidgetState.hovered)) {
                return CleanPalette.ink.withValues(alpha: .04);
              }
              return null;
            }),
            child: Center(
              child: Ink(
                key: const ValueKey('gamepad-control-surface'),
                width: double.infinity,
                height: layout.visualHeight,
                // Read-only telemetry pills are tighter (see telemetryChrome).
                padding: EdgeInsets.symmetric(
                  horizontal: !interactive && icon == null && trailing == null
                      ? 6
                      : 8,
                ),
                decoration: BoxDecoration(
                  color: surface,
                  borderRadius: BorderRadius.circular(999),
                  border: border,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (icon != null) ...[icon!, const SizedBox(width: 6)],
                    Flexible(
                      child: Text(
                        label,
                        textAlign: TextAlign.center,
                        softWrap: true,
                        style: gamepadControlTextStyle(
                          context,
                        ).copyWith(color: ink),
                      ),
                    ),
                    if (trailing != null) ...[
                      const SizedBox(width: 2),
                      IconTheme(
                        data: IconThemeData(color: ink),
                        child: trailing!,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A round icon-only toolbar button (Back, Settings) in the clean style: a
/// 44 px grey disc with [fallback] inside a 48 px target. [asset] is the
/// old cat artwork, kept only for callers that still pass it.
class GamepadControlIcon extends StatelessWidget {
  const GamepadControlIcon({
    super.key,
    required this.label,
    this.showTooltip = true,
    required this.asset,
    required this.fallback,
    required this.onTap,
  });
  final String label;
  final bool showTooltip;
  final String asset;
  final IconData fallback;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final button = Semantics(
      button: true,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: 48,
        child: Center(
          child: Material(
            color: CleanPalette.surface,
            shape: const CircleBorder(
              side: BorderSide(color: CleanPalette.border),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: SizedBox.square(
                dimension: 44,
                child: Icon(
                  fallback,
                  size: 22,
                  color: enabled ? CleanPalette.ink : CleanPalette.inkMuted,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return showTooltip ? Tooltip(message: label, child: button) : button;
  }
}
