// lib/core/ui/clean_palette.dart
import 'package:flutter/material.dart';

/// Colours of the clean white / light gray style: one ink, a few grays,
/// and colour only where it carries meaning (status, the one accent).
abstract final class CleanPalette {
  /// Page background.
  static const canvas = Color(0xFFF6F7F9);

  /// Cards and rows.
  static const surface = Color(0xFFFFFFFF);

  /// Icon tiles and the illustration panel.
  static const well = Color(0xFFEEF0F4);

  /// Hairline around cards.
  static const border = Color(0xFFE2E5EA);

  /// Text, icons and the primary button: the navy of the app icon.
  static const ink = Color(0xFF0B1626);
  static const inkSoft = Color(0xFF5B6575);
  static const inkMuted = Color(0xFF8B94A3);

  static const accent = Color(0xFF2F6BFF);
  static const success = Color(0xFF12855C);
  static const warning = Color(0xFFB86E00);
  static const danger = Color(0xFFD23F4E);
}
