// lib/core/widgets/control_attention_ring.dart
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Asks a [ControlAttentionRing] to show itself once.
class ControlAttentionSignal extends ChangeNotifier {
  void ping() => notifyListeners();
}

/// Draws attention to a toolbar control ("tap here") for about a second
/// after each [ControlAttentionSignal.ping]: two rings grow out of the
/// control's rounded shape and fade. With animations turned off it shows
/// one still ring for the same time instead.
///
/// Paint only, in the root overlay: it never takes touches, never changes
/// the child, and draws nothing while idle.
class ControlAttentionRing extends StatefulWidget {
  const ControlAttentionRing({
    super.key,
    required this.signal,
    required this.color,
    required this.child,
  });

  /// How long one call for attention lasts.
  static const duration = Duration(milliseconds: 1000);

  /// How far the rings grow past the control's edge.
  static const reach = 8.0;

  static const ringKey = ValueKey<String>('control-attention-ring');

  final ControlAttentionSignal signal;
  final Color color;
  final Widget child;

  @override
  State<ControlAttentionRing> createState() => _ControlAttentionRingState();
}

class _ControlAttentionRingState extends State<ControlAttentionRing>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ring;

  /// The ring lives in the root overlay: drawn over the toolbar, so the
  /// app bar cannot clip it, and the child's tree never changes.
  OverlayEntry? _entry;

  /// Animations off: the still ring is up.
  bool _still = false;
  Timer? _stillTimer;

  @override
  void initState() {
    super.initState();
    _ring = AnimationController(
      vsync: this,
      duration: ControlAttentionRing.duration,
    )..addStatusListener(_onStatus);
    widget.signal.addListener(_onPing);
  }

  @override
  void didUpdateWidget(ControlAttentionRing oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.signal != widget.signal) {
      oldWidget.signal.removeListener(_onPing);
      widget.signal.addListener(_onPing);
    }
  }

  @override
  void dispose() {
    widget.signal.removeListener(_onPing);
    _stillTimer?.cancel();
    _removeEntry();
    _ring.dispose();
    super.dispose();
  }

  void _onStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && !_still) _removeEntry();
  }

  void _removeEntry() {
    _entry?.remove();
    _entry = null;
  }

  void _onPing() {
    if (!mounted) return;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize || !box.attached) return;
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    final overlayBox = overlay?.context.findRenderObject();
    if (overlay == null || overlayBox is! RenderBox) return;
    final rect =
        box.localToGlobal(Offset.zero, ancestor: overlayBox) & box.size;
    _removeEntry();
    _still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final entry = OverlayEntry(
      builder: (_) => Positioned.fromRect(
        rect: rect.inflate(_AttentionRingPainter.margin),
        child: IgnorePointer(
          child: AnimatedBuilder(
            animation: _ring,
            builder: (context, _) => CustomPaint(
              key: ControlAttentionRing.ringKey,
              painter: _AttentionRingPainter(
                color: widget.color,
                progress: _still ? null : _ring.value,
              ),
            ),
          ),
        ),
      ),
    );
    _entry = entry;
    overlay.insert(entry);
    _stillTimer?.cancel();
    if (_still) {
      _ring.value = 0;
      _stillTimer = Timer(ControlAttentionRing.duration, () {
        _still = false;
        _removeEntry();
      });
    } else {
      _ring.forward(from: 0);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The screen changed size (turned, window resized): the ring's spot is
    // no longer the control's.
    _stillTimer?.cancel();
    _still = false;
    _ring.stop();
    _removeEntry();
  }

  @override
  Widget build(BuildContext context) {
    MediaQuery.sizeOf(context); // rebuild and drop the ring on a new size
    return widget.child;
  }
}

class _AttentionRingPainter extends CustomPainter {
  const _AttentionRingPainter({required this.color, required this.progress});

  /// Room around the control for the rings to grow into.
  static const margin = ControlAttentionRing.reach + 4;

  final Color color;

  /// 0..1 through the animation; null = the still ring.
  final double? progress;

  void _ring(Canvas canvas, Size size, double grow, double alpha, double w) {
    if (alpha <= 0) return;
    final control = (Offset.zero & size).deflate(margin);
    final rect = control.inflate(grow + w / 2);
    final radius = math.min(rect.width, rect.height) / 2;
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(radius)),
      Paint()
        ..color = color.withValues(alpha: alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = w,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || !size.isFinite) return;
    final t = progress;
    if (t == null) {
      _ring(canvas, size, 2, 1, 3);
      return;
    }
    // Two rings, the second starting 0.3 later; each grows and fades.
    for (final start in const [0.0, 0.3]) {
      final e = ((t - start) / 0.7).clamp(0.0, 1.0);
      if (t < start || e >= 1) continue;
      final eased = Curves.easeOutCubic.transform(e);
      _ring(
        canvas,
        size,
        2 + eased * (ControlAttentionRing.reach - 2),
        0.85 * (1 - e),
        3.5 - 1.5 * e,
      );
    }
  }

  @override
  bool shouldRepaint(_AttentionRingPainter old) =>
      old.progress != progress || old.color != color;
}
