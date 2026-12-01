// lib/features/splash/pb_lockup.dart
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/widgets.dart' show Matrix4, visibleForTesting;

/// The "PB / Controller" lockup of the app icon as vector paths, in a
/// 1248 x 1248 design space (the space of PB_Controller_Splash.html).
///
/// "PB" and its D-pad are the splash file's hand-built paths. "Controller"
/// is drawn here as a monoline rounded sans (round caps and joins), so it
/// renders the same on every device and needs no font.
abstract final class PbLockup {
  static const double designSize = 1248;

  /// Centre of the D-pad, the pivot of its press.
  static const Offset padCentre = Offset(492, 488);

  /// Pivot of the monogram's rise and scale.
  static const Offset monogramPivot = Offset(626, 539);

  /// Ink box of the wordmark: x 272..976, y 760..877.
  static const Rect wordBox = Rect.fromLTRB(272, 760, 976, 877);

  static final Path _p = svgPath(
    'M381 374 H500 C563 374 611 424 611 488 C611 553 566 602 502 602 H436 '
    'V697 Q436 704 429 704 H381 Q374 704 374 697 V381 Q374 374 381 374 Z',
  );

  static final Path _b = svgPath(
    'M641 374 H768 C828 374 866 406 866 457 C866 493 846 519 812 530 '
    'C853 542 878 570 878 614 C878 669 835 704 770 704 H641 Q634 704 634 697 '
    'V381 Q634 374 641 374 Z '
    'M696 424 H758 C786 424 804 440 804 466 C804 493 786 508 758 508 H696 Z '
    'M696 556 H762 C794 556 815 574 815 605 C815 636 795 654 762 654 H696 Z',
  );

  /// The north arm of the D-pad; the others are it turned by 90 degrees.
  static final Path arm = svgPath(
    'M480 422 H504 Q512 422 512 430 V451 Q512 456 508 461 L498 472 '
    'Q492 478 486 472 L476 461 Q472 456 472 451 V430 Q472 422 480 422 Z',
  );

  /// Arm [index] (0 = north, clockwise) at D-pad [scale].
  static Path padArm(int index, double scale) {
    final m = Matrix4.translationValues(padCentre.dx, padCentre.dy, 0)
        .multiplied(Matrix4.diagonal3Values(scale, scale, 1))
        .multiplied(Matrix4.rotationZ(index * math.pi / 2))
        .multiplied(Matrix4.translationValues(-padCentre.dx, -padCentre.dy, 0));
    return arm.transform(m.storage);
  }

  /// P, the four D-pad cuts and B, to fill with [PathFillType.evenOdd].
  static Path monogram(double padScale) {
    final path = Path()..fillType = PathFillType.evenOdd;
    path.addPath(_p, Offset.zero);
    for (var i = 0; i < 4; i++) {
      path.addPath(padArm(i, padScale), Offset.zero);
    }
    path.addPath(_b, Offset.zero);
    return path;
  }

  /// Stroke width of the wordmark's letters.
  static const double wordStroke = 17;

  /// The ten letters of "Controller", each a centre-line path to stroke
  /// with [wordStroke] and round caps, already centred on [wordBox] with no
  /// extra tracking. Proportions follow the icon's wordmark: a tall
  /// x-height and slightly condensed round letters.
  static final List<Path> wordGlyphs = _buildWord();

  static List<Path> _buildWord() {
    const h = wordStroke / 2;
    const base = 877 - h; // baseline (centre line)
    const capTop = 760 + h; // cap and ascender height
    const xTop = 877 - 88 + h; // x-height
    const xMid = (xTop + base) / 2;
    const gap = 10.0; // ink gap between letters
    const round = 63.0; // centre-line width of o and e
    const arch = 53.0; // n
    const narrow = 30.0; // t and r

    final glyphs = <({Path path, double width})>[];
    void add(double width, void Function(Path p, double x) build) {
      final path = Path();
      build(path, h); // drawn from x = 0; ink starts at 0
      glyphs.add((path: path, width: width + wordStroke));
    }

    // C: an open oval, gap to the right.
    add(83, (p, x) {
      p.addArc(
        Rect.fromLTRB(x, capTop, x + 83, base),
        -0.24 * math.pi,
        -1.52 * math.pi,
      );
    });
    // o
    void o(Path p, double x) =>
        p.addOval(Rect.fromLTRB(x, xTop, x + round, base));
    add(round, o);
    // n: stem and arch.
    add(arch, (p, x) {
      p
        ..moveTo(x, base)
        ..lineTo(x, xTop)
        ..moveTo(x, xTop + arch / 2)
        ..arcToPoint(
          Offset(x + arch, xTop + arch / 2),
          radius: const Radius.circular(arch / 2),
        )
        ..lineTo(x + arch, base);
    });
    // t: stem with a short foot and a crossbar at x-height.
    add(narrow, (p, x) {
      p
        ..moveTo(x + 11, xTop - 30)
        ..lineTo(x + 11, base - 15)
        ..quadraticBezierTo(x + 11, base, x + narrow, base)
        ..moveTo(x, xTop)
        ..lineTo(x + narrow, xTop);
    });
    // r: stem and a shoulder.
    void r(Path p, double x) {
      p
        ..moveTo(x, xTop)
        ..lineTo(x, base)
        ..moveTo(x, xTop + 30)
        ..cubicTo(x, xTop + 9, x + 12, xTop, x + narrow, xTop);
    }

    add(narrow, r);
    add(round, o);
    // l
    void l(Path p, double x) => p
      ..moveTo(x, capTop)
      ..lineTo(x, base);
    add(0, l);
    add(0, l);
    // e: bar through the middle, bowl open at the lower right.
    add(round, (p, x) {
      p
        ..moveTo(x, xMid)
        ..lineTo(x + round, xMid)
        ..addArc(Rect.fromLTRB(x, xTop, x + round, base), 0, -1.78 * math.pi);
    });
    add(narrow, r);

    final total =
        glyphs.fold<double>(0, (sum, g) => sum + g.width) +
        gap * (glyphs.length - 1);
    var left = wordBox.center.dx - total / 2;
    final placed = <Path>[];
    for (final g in glyphs) {
      placed.add(g.path.shift(Offset(left, 0)));
      left += g.width + gap;
    }
    return placed;
  }

  /// Parses the absolute M, L, H, V, C, Q and Z commands the splash file's
  /// paths use.
  @visibleForTesting
  static Path svgPath(String d) {
    final tokens = RegExp(
      r'[MLHVCQZ]|-?\d*\.?\d+',
    ).allMatches(d).map((m) => m.group(0)!).toList();
    final path = Path();
    var i = 0;
    var x = 0.0, y = 0.0;
    double n() => double.parse(tokens[i++]);
    String cmd = 'M';
    while (i < tokens.length) {
      if (RegExp(r'^[A-Z]$').hasMatch(tokens[i])) cmd = tokens[i++];
      switch (cmd) {
        case 'M':
          x = n();
          y = n();
          path.moveTo(x, y);
          cmd = 'L';
        case 'L':
          x = n();
          y = n();
          path.lineTo(x, y);
        case 'H':
          x = n();
          path.lineTo(x, y);
        case 'V':
          y = n();
          path.lineTo(x, y);
        case 'C':
          final x1 = n(), y1 = n(), x2 = n(), y2 = n();
          x = n();
          y = n();
          path.cubicTo(x1, y1, x2, y2, x, y);
        case 'Q':
          final x1 = n(), y1 = n();
          x = n();
          y = n();
          path.quadraticBezierTo(x1, y1, x, y);
        case 'Z':
          path.close();
        default:
          throw FormatException('Unsupported path command $cmd');
      }
    }
    return path;
  }
}
