// lib/core/widgets/ble_connection_panel.dart
import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';

import '../ble/ble_connection_coordinator.dart';
import '../ble/ble_presentation_state.dart';
import '../ui/clean_palette.dart';
import '../ui/clean_tokens.dart';
import 'ble_connection_status.dart';
import 'ble_device_row.dart';
import 'ble_robot_status.dart';
import 'clean_chrome.dart';
import 'clean_widgets.dart';
import 'robot_scan_illustration.dart';

/// The connection panel shared by the Bluetooth page and the connection
/// sheet: the robot with the status, the actions, the last robot and the
/// robots nearby. Each screen keeps its own connect logic and passes in
/// what to show; these widgets only draw it.

/// Robot illustration, status title and the hint (or, when connected, the
/// security line). Screen readers hear one live summary.
class BleStatusSummary extends StatelessWidget {
  const BleStatusSummary({
    super.key,
    required this.presentation,
    required this.title,
    required this.hint,
    required this.connected,
    required this.securityState,
    required this.animate,
    this.compact = false,
  });

  final BlePresentationState presentation;
  final String title;
  final String hint;
  final bool connected;
  final BleControlSecurityState securityState;
  final bool animate;

  /// Sheet layout: a small robot beside the text instead of a wide one
  /// above it.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final failure = presentation.tone == BlePresentationTone.failure;
    final text = AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      // Keep the text left-aligned while it cross-fades (the default
      // centres the child).
      layoutBuilder: (current, previous) => Stack(
        alignment: Alignment.centerLeft,
        children: [...previous, ?current],
      ),
      child: Column(
        key: ValueKey('$title/$connected/$securityState/$hint'),
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: (compact ? CleanText.title : CleanText.display).copyWith(
              color: failure ? CleanPalette.danger : CleanPalette.ink,
            ),
          ),
          SizedBox(height: compact ? CleanSpace.xxs : CleanSpace.xs),
          if (connected)
            BleSecurityLine(state: securityState)
          else
            Text(
              hint,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: compact ? CleanText.bodySmall : CleanText.body,
            ),
        ],
      ),
    );
    final robot = RobotScanIllustration(
      mood: robotScanMoodFor(presentation.kind),
      animate: animate,
      height: compact ? 56 : 112,
    );

    return Semantics(
      container: true,
      liveRegion: true,
      label: connected
          ? 'Bluetooth connection: Connected, $title'
          : 'Bluetooth connection: $title',
      excludeSemantics: true,
      child: compact
          ? Row(
              children: [
                SizedBox(width: 72, child: robot),
                const SizedBox(width: CleanSpace.md),
                Expanded(child: text),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                robot,
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    CleanSpace.sm,
                    14,
                    CleanSpace.sm,
                    0,
                  ),
                  child: text,
                ),
              ],
            ),
    );
  }
}

/// The buttons for the current state:
/// - connected: Enter PIN (when needed) or a "Paired" chip, and Disconnect;
/// - scanning: "Scanning Ns" and Stop;
/// - otherwise: Scan devices ("Connecting" with a spinner while busy).
class BleConnectionActions extends StatelessWidget {
  const BleConnectionActions({
    super.key,
    required this.connected,
    required this.securityState,
    required this.scanning,
    required this.scanSecondsLeft,
    required this.connecting,
    required this.onScan,
    required this.onStop,
    required this.onDisconnect,
    required this.onEnterPin,
    this.height = 52,
  });

  final bool connected;
  final BleControlSecurityState securityState;
  final bool scanning;
  final int scanSecondsLeft;

  /// A connection is in progress: Scan shows a spinner and is locked.
  final bool connecting;
  final VoidCallback onScan;
  final VoidCallback onStop;
  final VoidCallback onDisconnect;

  /// Null hides Enter PIN even when the robot needs it (a page that does
  /// not prompt, e.g. the Joystick editor).
  final VoidCallback? onEnterPin;
  final double height;

  @override
  Widget build(BuildContext context) {
    if (connected) {
      final disconnect = CleanSecondaryButton(
        label: 'Disconnect',
        icon: Icons.link_off_rounded,
        tone: CleanPalette.danger,
        height: height,
        onPressed: onDisconnect,
      );
      if (requiresBlePairingCode(securityState) && onEnterPin != null) {
        return Row(
          children: [
            Expanded(
              flex: 5,
              child: CleanPrimaryButton(
                label: 'Enter PIN',
                icon: Icons.key_rounded,
                height: height,
                onPressed: onEnterPin,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(flex: 4, child: disconnect),
          ],
        );
      }
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          if (securityState == BleControlSecurityState.ready)
            const Flexible(
              child: CleanChip(
                label: 'Paired',
                icon: Icons.verified_rounded,
                tone: CleanPalette.success,
              ),
            )
          else
            const SizedBox.shrink(),
          const SizedBox(width: CleanSpace.sm),
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 150),
            child: disconnect,
          ),
        ],
      );
    }

    if (scanning) {
      return Row(
        children: [
          Expanded(
            flex: 5,
            child: CleanSecondaryButton(
              label: scanSecondsLeft > 0
                  ? 'Scanning ${scanSecondsLeft}s'
                  : 'Scanning',
              busy: true,
              height: height,
              onPressed: null,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 3,
            child: CleanSecondaryButton(
              label: 'Stop',
              icon: Icons.stop_rounded,
              tone: CleanPalette.danger,
              height: height,
              onPressed: onStop,
            ),
          ),
        ],
      );
    }

    return CleanPrimaryButton(
      label: connecting ? 'Connecting' : 'Scan devices',
      icon: Icons.bluetooth_searching_rounded,
      busy: connecting,
      height: height,
      onPressed: connecting ? null : onScan,
    );
  }
}

/// The remembered robot: name and id, Connect (or "Connected"), and a ⋯
/// menu with Forget device.
class BleLastRobotRow extends StatelessWidget {
  const BleLastRobotRow({
    super.key,
    required this.name,
    required this.id,
    required this.isCurrent,
    required this.busy,
    required this.canConnect,
    required this.onConnect,
    required this.onForget,
  });

  final String name;
  final String id;

  /// Connected to this robot now.
  final bool isCurrent;

  /// Connecting to it now (spinner on Connect).
  final bool busy;

  /// False while something else is scanning or connecting.
  final bool canConnect;
  final VoidCallback onConnect;
  final VoidCallback onForget;

  @override
  Widget build(BuildContext context) {
    final Widget trailing = isCurrent
        ? const CleanChip(
            label: 'Connected',
            icon: Icons.check_rounded,
            tone: CleanPalette.success,
          )
        : CleanSecondaryButton(
            label: busy ? 'Connecting' : 'Connect',
            icon: Icons.link_rounded,
            height: CleanSpace.minTap,
            busy: busy,
            onPressed: canConnect && !busy ? onConnect : null,
          );

    final menu = PopupMenuButton<String>(
      tooltip: 'More options',
      icon: const Icon(Icons.more_vert_rounded, color: CleanPalette.inkSoft),
      color: CleanPalette.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(CleanRadius.md),
        side: const BorderSide(color: CleanPalette.border),
      ),
      onSelected: (value) {
        if (value == 'forget') onForget();
      },
      itemBuilder: (_) => const [
        PopupMenuItem(
          value: 'forget',
          child: Row(
            children: [
              Icon(
                Icons.delete_outline_rounded,
                size: 20,
                color: CleanPalette.danger,
              ),
              SizedBox(width: 10),
              Text(
                'Forget device',
                style: TextStyle(
                  color: CleanPalette.danger,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );

    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Last robot',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: CleanText.bodySmall.copyWith(
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        Text(
          name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: CleanText.headline,
        ),
        Text(
          id,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: CleanPalette.inkMuted, fontSize: 11.5),
        ),
      ],
    );

    return CleanCard(
      padding: const EdgeInsets.fromLTRB(12, 10, 0, 10),
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Put the action under the name when one row would squeeze the
          // name (small phones or large text).
          final stacked =
              constraints.maxWidth <
              330 * MediaQuery.textScalerOf(context).scale(1);
          final header = Row(
            children: [
              const CleanIconWell(icon: Icons.history_rounded, size: 44),
              const SizedBox(width: CleanSpace.md),
              Expanded(child: info),
              if (!stacked) ...[const SizedBox(width: CleanSpace.sm), trailing],
              menu,
            ],
          );
          if (!stacked) return header;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              header,
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.only(right: CleanSpace.md),
                child: Align(alignment: Alignment.centerLeft, child: trailing),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// "ROBOTS NEARBY" with a count, then the robot rows in one card, or an
/// empty state that says whether it is still looking.
class BleRobotList extends StatelessWidget {
  const BleRobotList({
    super.key,
    required this.results,
    required this.scanning,
    required this.lastDeviceId,
    required this.connectingDeviceId,
    required this.enabled,
    required this.onConnect,
  });

  /// Already sorted (see [sortBleScanResults]).
  final List<ScanResult> results;
  final bool scanning;
  final String? lastDeviceId;
  final String? connectingDeviceId;
  final bool enabled;
  final ValueChanged<ScanResult> onConnect;

  @override
  Widget build(BuildContext context) {
    final Widget content;
    if (results.isEmpty) {
      content = CleanCard(
        key: const ValueKey('ble-robot-list-empty'),
        padding: const EdgeInsets.all(CleanSpace.lg),
        child: Row(
          children: [
            CleanIconWell(
              icon: scanning
                  ? Icons.bluetooth_searching_rounded
                  : Icons.smart_toy_outlined,
              size: 44,
            ),
            const SizedBox(width: CleanSpace.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    scanning ? 'Looking for robots…' : 'No robots found yet',
                    style: CleanText.headline.copyWith(fontSize: 15),
                  ),
                  const SizedBox(height: CleanSpace.xxs),
                  Text(
                    scanning
                        ? 'Keep your robot on and close to this phone.'
                        : 'Make sure your robot is on and nearby, then scan.',
                    style: CleanText.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    } else {
      final rows = <Widget>[];
      for (var i = 0; i < results.length; i++) {
        if (i > 0) rows.add(const CleanDivider(indent: 68));
        final result = results[i];
        final id = result.device.remoteId.str;
        rows.add(
          BleDeviceRow(
            name: bleScanResultName(result),
            rssi: result.rssi,
            lastUsed: id == lastDeviceId,
            connecting: connectingDeviceId == id,
            enabled: enabled,
            onTap: () => onConnect(result),
          ),
        );
      }
      content = CleanCard(
        key: const ValueKey('ble-robot-list'),
        padding: EdgeInsets.zero,
        child: Column(mainAxisSize: MainAxisSize.min, children: rows),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        CleanSectionLabel(
          'ROBOTS NEARBY',
          trailing: results.isEmpty
              ? null
              : CleanChip(label: '${results.length}'),
        ),
        content,
      ],
    );
  }
}

/// Asks before forgetting the remembered robot.
Future<bool> confirmForgetBleRobot({
  required BuildContext context,
  required String name,
  required bool connected,
}) => showCleanConfirmDialog(
  context: context,
  icon: Icons.delete_outline_rounded,
  title: 'Forget $name?',
  message: connected
      ? 'This disconnects the robot and removes it from quick reconnect. '
            'You can pair it again any time.'
      : 'It will be removed from quick reconnect. '
            'You can pair it again any time.',
  confirmLabel: 'Forget',
  destructive: true,
);
