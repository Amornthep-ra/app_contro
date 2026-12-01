// lib/core/ui/clean_tokens.dart
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'clean_palette.dart';

/// Spacing of the clean style, on a 4 dp scale. Use these instead of
/// literal numbers so pages share one rhythm.
abstract final class CleanSpace {
  static const double xxs = 2;
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;

  /// Left / right page margin.
  static const double page = xl;

  /// Between sections of a page (a card and the next label).
  static const double section = 20;

  /// Between cards or tiles inside a section.
  static const double gap = 10;

  /// Widest a page's content gets on tablets and in landscape.
  static const double contentMaxWidth = 560;

  /// Smallest tap target (Material and Apple guidance).
  static const double minTap = 48;
}

/// Corner radii of the clean style.
abstract final class CleanRadius {
  /// Icon wells, chips, small inner boxes.
  static const double sm = 12;

  /// Snack bars, dialogs' inner panels, list rows inside a card.
  static const double md = 16;

  /// Cards and tiles.
  static const double lg = 20;

  /// The main card of a page, bottom sheets, dialogs.
  static const double xl = 24;
}

/// Text styles of the clean style: one ink, three greys, seven sizes.
/// Colours can be swapped with [TextStyle.copyWith].
abstract final class CleanText {
  /// The main status line of a page ("Connected", a robot's name).
  static const display = TextStyle(
    color: CleanPalette.ink,
    fontSize: 24,
    height: 1.2,
    fontWeight: FontWeight.w700,
    letterSpacing: -.3,
  );

  /// Page titles in the app bar.
  static const title = TextStyle(
    color: CleanPalette.ink,
    fontSize: 19,
    height: 1.15,
    fontWeight: FontWeight.w700,
    letterSpacing: -.2,
  );

  /// Row and tile titles.
  static const headline = TextStyle(
    color: CleanPalette.ink,
    fontSize: 16,
    height: 1.25,
    fontWeight: FontWeight.w600,
  );

  /// Hints and longer text.
  static const body = TextStyle(
    color: CleanPalette.inkSoft,
    fontSize: 14.5,
    height: 1.35,
  );

  /// Subtitles under a row or tile title.
  static const bodySmall = TextStyle(
    color: CleanPalette.inkSoft,
    fontSize: 13,
    height: 1.3,
  );

  /// Button labels.
  static const button = TextStyle(
    fontSize: 15.5,
    fontWeight: FontWeight.w600,
    letterSpacing: .1,
  );

  /// Uppercase section labels and the status pill.
  static const label = TextStyle(
    color: CleanPalette.inkSoft,
    fontSize: 12,
    fontWeight: FontWeight.w600,
    letterSpacing: 1.4,
  );

  /// Small print: units, the version line, the brand line.
  static const caption = TextStyle(
    color: CleanPalette.inkSoft,
    fontSize: 11,
    height: 1.2,
    fontWeight: FontWeight.w600,
    letterSpacing: 1.2,
  );

  /// Numbers that change in place (dBm, countdowns) keep their width.
  static const tabular = [ui.FontFeature.tabularFigures()];
}
