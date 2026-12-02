// lib/features/linesonic/linesonic_chrome.dart
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/ble/ble_presentation_state.dart';

import '../../core/ui/clean_tokens.dart';
import '../../core/widgets/clean_chrome.dart';
import '../../core/widgets/connection_status_badge.dart';
import '../../core/widgets/gamepad_control_toolbar.dart';

/// The app bar of the LineSonic pages: round Back, the title on the left
/// and the shared Bluetooth badge (it opens the connection sheet).
PreferredSizeWidget lineSonicAppBar({
  required BuildContext context,
  required String title,
  required bool scrolled,
}) {
  final media = MediaQuery.of(context);
  final layout = _badgeLayout(context, title);
  return cleanAppBar(
    context: context,
    title: CleanPageTitle(title),
    scrolled: scrolled,
    showBack: true,
    // Short landscape screens keep more room for the content.
    toolbarHeight: media.size.height < 420 ? 56 : 64,
    actions: [
      // The clean white pill of the control toolbar.
      GamepadControlScope(
        layout: layout,
        child: SizedBox(
          width: layout.widths.last,
          height: layout.itemHeight,
          child: const ConnectionStatusBadge(),
        ),
      ),
    ],
  );
}

/// The badge as a control-toolbar pill: its full wording when Back, the
/// title and the badge fit in one row, else its short wording.
GamepadControlLayout _badgeLayout(BuildContext context, String title) {
  final scaler = MediaQuery.textScalerOf(context);
  final direction = Directionality.of(context);
  double measure(String text, TextStyle style, {TextScaler? textScaler}) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: direction,
      textScaler: textScaler ?? scaler,
    )..layout();
    final width = painter.width.ceilToDouble();
    painter.dispose();
    return width;
  }

  final pillStyle = gamepadControlTextStyle(context);
  double badgeWidth(bool short) => math.max(
    48,
    BlePresentationKind.values
            .map((kind) {
              final state = BlePresentationState(kind);
              return measure(short ? state.shortLabel : state.label, pillStyle);
            })
            .reduce(math.max) +
        38,
  );
  final screen = MediaQuery.sizeOf(context).width;
  // Back slot, title spacing, title, gap, badge, right gutter.
  final titleRow =
      CleanSpace.page -
      2 +
      CleanSpace.minTap +
      CleanSpace.sm +
      measure(
        title,
        CleanText.title.copyWith(
          fontFamily: Theme.of(context).textTheme.bodyMedium?.fontFamily,
        ),
        // AppBar draws its title at most 1.34 times larger.
        textScaler: scaler.clamp(maxScaleFactor: 1.34),
      ) +
      CleanSpace.md +
      CleanSpace.page -
      2;
  final short = titleRow + badgeWidth(false) > screen;
  final width = math.min(badgeWidth(short), math.max(48.0, screen - titleRow));
  final visual = math.max(30.0, scaler.scale(12) + 12);
  return GamepadControlLayout(
    [width],
    const [
      [0],
    ],
    math.max(48, visual),
    visual,
    GamepadControlLayout.controlGap,
    leadingCount: 0,
    compactBle: short,
  );
}

/// Page content centred at [CleanSpace.contentMaxWidth], with the page
/// gutter. [onScrolled] reports whether the content is under the app bar.
class LineSonicBody extends StatelessWidget {
  const LineSonicBody({
    super.key,
    required this.onScrolled,
    required this.child,
  });

  final ValueChanged<bool> onScrolled;

  /// A scroll view (ListView / CustomScrollView).
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification.depth == 0) {
          onScrolled(notification.metrics.pixels > 4);
        }
        return false;
      },
      child: child,
    );
  }
}

/// Side padding that centres content at [CleanSpace.contentMaxWidth] on a
/// wide screen and keeps the page gutter on a narrow one.
EdgeInsets lineSonicGutter(BuildContext context, {double top = 4}) {
  final width = MediaQuery.sizeOf(context).width;
  final side = ((width - CleanSpace.contentMaxWidth) / 2).clamp(
    CleanSpace.page,
    double.infinity,
  );
  return EdgeInsets.fromLTRB(side, top, side, CleanSpace.page);
}
