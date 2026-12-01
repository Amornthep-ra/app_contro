/// Shared send-timing for all control pages (4 BTN, 8 BTN, Joystick).
///
/// Keep these in one place so the pages cannot drift apart again.
/// The robot-side watchdog stops the motors if no packet arrives for
/// 400 ms, so the active resend interval must leave room for several
/// consecutive lost packets.
library;

import 'package:flutter/foundation.dart';

/// Firmware watchdog timeout (reference only; enforced on the robot).
const int kControlWatchdogMs = 400;

/// UI send-loop tick rate.
const int kLoopHz = 60;
const int kLoopMs = 1000 ~/ kLoopHz;

/// Resend interval while a control is held (unchanged packet).
const int kMinActiveMs = 50;

/// Keepalive interval while idle (repeats the current/zero packet so a
/// lost stop packet is recovered quickly).
const int kMinIdleMs = 150;

/// Hard cap on send rate.
const int kMaxSendHz = 40;
const int kMaxSendMs = 1000 ~/ kMaxSendHz;

/// BleManager drops a non-forced binary write sent within this gap of the
/// previous one. Pages skip such a tick instead of recording the packet as
/// sent, so the next tick delivers the latest value rather than losing it.
const int kBinaryMinGapMs = 20;

bool isWithinBinaryMinGap({required int nowMs, required int lastSendMs}) =>
    nowMs - lastSendMs < kBinaryMinGapMs;

/// The clock control pages time their sends with: milliseconds on a
/// [Stopwatch], which only moves forward. The phone's time of day
/// (DateTime.now) can jump back when it is synced or set by hand, and a
/// page comparing against it would stop re-sending until it caught up,
/// letting the robot's watchdog drop the session while the app still
/// shows Start.
abstract final class ControlClock {
  static final Stopwatch _watch = Stopwatch()..start();

  /// Starts well above 0, so "never sent" (0) always reads as long ago.
  static const int _origin = 1 << 20;

  /// Replaces the clock in tests (widget tests do not advance a real
  /// Stopwatch when they pump).
  @visibleForTesting
  static int Function()? debugNowMs;

  static int nowMs() =>
      debugNowMs?.call() ?? _origin + _watch.elapsedMilliseconds;
}
