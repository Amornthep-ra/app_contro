// lib/core/widgets/ble_robot_status.dart
import 'package:flutter/material.dart';

import '../ble/ble_presentation_state.dart';
import '../ui/clean_palette.dart';
import '../ui/clean_tokens.dart';
import 'clean_widgets.dart';
import 'robot_scan_illustration.dart';
import 'signal_bars.dart';

/// Small connection pieces shared by Home, the Bluetooth page and the
/// connection sheet.

/// What the robot illustration does for a connection state.
RobotScanMood robotScanMoodFor(BlePresentationKind kind) => switch (kind) {
  BlePresentationKind.scanning ||
  BlePresentationKind.connecting ||
  BlePresentationKind.reconnecting ||
  BlePresentationKind.turningOn ||
  BlePresentationKind.checking => RobotScanMood.searching,
  BlePresentationKind.connected => RobotScanMood.connected,
  BlePresentationKind.bluetoothOff ||
  BlePresentationKind.permissionNeeded ||
  BlePresentationKind.unavailable ||
  BlePresentationKind.reconnectFailed => RobotScanMood.unavailable,
  _ => RobotScanMood.idle,
};

/// ONLINE / SEARCHING / OFFLINE for an app bar.
class BleStatusPill extends StatelessWidget {
  const BleStatusPill({super.key, required this.presentation});

  final BlePresentationState presentation;

  @override
  Widget build(BuildContext context) {
    final (label, dot) = switch (presentation.tone) {
      BlePresentationTone.connected => ('ONLINE', CleanPalette.success),
      BlePresentationTone.busy => ('SEARCHING', CleanPalette.accent),
      BlePresentationTone.failure => ('OFFLINE', CleanPalette.danger),
      BlePresentationTone.neutral => ('OFFLINE', CleanPalette.inkMuted),
    };
    return CleanStatusPill(label: label, dot: dot);
  }
}

/// "● Connected  ▂▄▆█  -58 dBm" under a connected robot's name.
class BleConnectedLine extends StatelessWidget {
  const BleConnectedLine({super.key, required this.rssi});

  final int? rssi;

  @override
  Widget build(BuildContext context) {
    final value = rssi;
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: const BoxDecoration(
            color: CleanPalette.success,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 6),
        const Text(
          'Connected',
          style: TextStyle(
            color: CleanPalette.success,
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(width: 10),
        SignalBars(rssi: value),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            value != null ? '$value dBm' : '-- dBm',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: CleanText.bodySmall.copyWith(
              fontSize: 12.5,
              fontFeatures: CleanText.tabular,
            ),
          ),
        ),
      ],
    );
  }
}
