import 'package:flutter/material.dart';

import '../ui/lavender_glass.dart';

/// The plain background of the portrait pages.
class PortraitBackground extends StatelessWidget {
  final Widget child;

  const PortraitBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) =>
      ColoredBox(color: LavenderPalette.canvas, child: child);
}
