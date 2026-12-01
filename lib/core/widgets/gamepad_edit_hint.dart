// lib/core/widgets/gamepad_edit_hint.dart
import 'package:flutter/material.dart';

import '../ui/clean_palette.dart';

/// Floating tip at the top of the layout editor, in the clean style.
///
/// The edit tools are icons (names are in tooltips), so this says what to
/// do next in short sentences. It never takes touches, sits behind the
/// controls, and fades out while a control is being dragged (it sits over
/// the top of the pad).
class GamepadEditHint extends StatelessWidget {
  const GamepadEditHint({
    super.key,
    required this.hasSelection,
    this.dragging = false,
    this.idleMessage = gamepadIdleMessage,
  });

  final bool hasSelection;

  /// True while a control is being moved or sized by touch.
  final bool dragging;

  /// What to say before anything is picked (it names what can be picked).
  final String idleMessage;

  static const gamepadIdleMessage = 'Tap a button to pick it.';
  static const joystickIdleMessage = 'Tap a joystick or button to pick it.';
  static const selectedMessage = 'Drag to move it. Tap − or + to change size.';

  static const textStyle = TextStyle(
    color: CleanPalette.ink,
    fontSize: 13,
    height: 1.2,
    fontWeight: FontWeight.w600,
  );

  @override
  Widget build(BuildContext context) {
    final message = hasSelection ? selectedMessage : idleMessage;
    return Positioned(
      top: 6,
      left: 12,
      right: 12,
      child: IgnorePointer(
        child: AnimatedOpacity(
          key: const ValueKey('gamepad-edit-hint-fade'),
          opacity: dragging ? 0 : 1,
          duration: const Duration(milliseconds: 150),
          child: Center(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: MediaQuery.withClampedTextScaling(
                key: ValueKey(hasSelection),
                maxScaleFactor: 1.3,
                child: Container(
                  key: const ValueKey('gamepad-edit-hint'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: CleanPalette.surface,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: CleanPalette.border),
                    boxShadow: [
                      BoxShadow(
                        color: CleanPalette.ink.withValues(alpha: 0.06),
                        blurRadius: 10,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        hasSelection
                            ? Icons.open_with_rounded
                            : Icons.touch_app_outlined,
                        size: 16,
                        color: CleanPalette.inkSoft,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          message,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textStyle,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
