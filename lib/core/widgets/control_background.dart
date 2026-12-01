// lib/core/widgets/control_background.dart
import 'package:flutter/material.dart';

import '../ui/lavender_glass.dart';

/// The plain background of the landscape control pages.
class ControlBackground extends StatelessWidget {
  const ControlBackground({super.key});

  @override
  Widget build(BuildContext context) =>
      const ColoredBox(color: LavenderPalette.canvas, child: SizedBox.expand());
}
