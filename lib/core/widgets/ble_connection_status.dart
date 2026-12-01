// lib/core/widgets/ble_connection_status.dart
import 'package:flutter/material.dart';

import '../ble/ble_connection_coordinator.dart';
import '../ui/lavender_glass.dart';

/// Name shown for the connected robot: its name, then its id, then the
/// remembered last-device name.
String resolveBleConnectedDeviceName({
  String? currentName,
  String? currentId,
  String? lastDeviceName,
  String unknownName = 'Unknown',
}) {
  final name = currentName?.trim();
  if (name != null && name.isNotEmpty) return name;

  final id = currentId?.trim();
  if (id != null && id.isNotEmpty) return id;

  final lastName = lastDeviceName?.trim();
  if (lastName != null && lastName.isNotEmpty) return lastName;

  return unknownName;
}

/// Wording, color and icon of [BleSecurityLine] for [state].
(String, Color, IconData) bleSecurityLineStyle(BleControlSecurityState state) =>
    switch (state) {
      BleControlSecurityState.ready => (
        'Connected · ready to control',
        LavenderPalette.success,
        Icons.check_circle_rounded,
      ),
      BleControlSecurityState.pairingRequired => (
        'Enter the PIN to control your robot',
        LavenderPalette.coral,
        Icons.lock_outline_rounded,
      ),
      BleControlSecurityState.authenticating => (
        'Connected · checking…',
        LavenderPalette.violet,
        Icons.shield_outlined,
      ),
      BleControlSecurityState.authenticationFailed => (
        'PIN did not work · try again',
        LavenderPalette.coral,
        Icons.error_outline_rounded,
      ),
      BleControlSecurityState.unsupportedFirmware => (
        'Update the robot firmware',
        LavenderPalette.coral,
        Icons.system_update_alt_rounded,
      ),
      BleControlSecurityState.disconnected => (
        'Connected',
        LavenderPalette.success,
        Icons.check_circle_rounded,
      ),
    };

/// One line under a connected robot's name: whether it is ready to control,
/// needs the PIN, or cannot be used.
class BleSecurityLine extends StatelessWidget {
  const BleSecurityLine({super.key, required this.state});

  final BleControlSecurityState state;

  @override
  Widget build(BuildContext context) {
    final (label, color, icon) = bleSecurityLineStyle(state);
    return Row(
      children: [
        Icon(icon, size: 15, color: color),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: color,
              fontSize: 13,
              height: 1.3,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
