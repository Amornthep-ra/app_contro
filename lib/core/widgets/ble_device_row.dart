// lib/core/widgets/ble_device_row.dart
import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';

import '../ui/clean_palette.dart';
import '../ui/clean_tokens.dart';
import 'clean_widgets.dart';
import 'signal_bars.dart';

/// Display name for a scan result: platform name, then advertised name,
/// then the device id.
String bleScanResultName(ScanResult result) {
  if (result.device.platformName.isNotEmpty) return result.device.platformName;
  if (result.advertisementData.advName.isNotEmpty) {
    return result.advertisementData.advName;
  }
  return result.device.remoteId.str;
}

/// Strongest signal first. Results are grouped by signal level (not raw
/// RSSI) and then by name, so rows do not jump around on every RSSI tick.
List<ScanResult> sortBleScanResults(Iterable<ScanResult> results) {
  final sorted = results.toList();
  sorted.sort((a, b) {
    final level = bleSignalLevel(b.rssi).compareTo(bleSignalLevel(a.rssi));
    if (level != 0) return level;
    final name = bleScanResultName(
      a,
    ).toLowerCase().compareTo(bleScanResultName(b).toLowerCase());
    if (name != 0) return name;
    return a.device.remoteId.str.compareTo(b.device.remoteId.str);
  });
  return sorted;
}

/// One discovered robot: name, "Last used", signal, and a chevron or a
/// spinner while it is the one being connected.
class BleDeviceRow extends StatelessWidget {
  const BleDeviceRow({
    super.key,
    required this.name,
    required this.rssi,
    required this.lastUsed,
    required this.connecting,
    required this.enabled,
    required this.onTap,
  });

  final String name;
  final int rssi;
  final bool lastUsed;
  final bool connecting;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dimmed = !enabled && !connecting;
    return Semantics(
      button: true,
      enabled: enabled,
      label: 'Connect to $name, signal ${bleSignalLabel(rssi)}',
      excludeSemantics: true,
      child: AnimatedOpacity(
        opacity: dimmed ? 0.5 : 1,
        duration: const Duration(milliseconds: 160),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: enabled ? onTap : null,
            splashColor: CleanPalette.ink.withValues(alpha: .06),
            highlightColor: CleanPalette.ink.withValues(alpha: .03),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 64),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
                child: Row(
                  children: [
                    const CleanIconWell(
                      icon: Icons.smart_toy_outlined,
                      size: 44,
                    ),
                    const SizedBox(width: CleanSpace.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: CleanText.headline.copyWith(
                                    fontSize: 15.5,
                                  ),
                                ),
                              ),
                              if (lastUsed) ...[
                                const SizedBox(width: CleanSpace.sm),
                                const CleanChip(label: 'Last used'),
                              ],
                            ],
                          ),
                          const SizedBox(height: CleanSpace.xs),
                          Row(
                            children: [
                              SignalBars(rssi: rssi, height: 12),
                              const SizedBox(width: CleanSpace.sm),
                              Flexible(
                                child: Text(
                                  '${bleSignalLabel(rssi)} · $rssi dBm',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: CleanText.bodySmall.copyWith(
                                    fontFeatures: CleanText.tabular,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: CleanSpace.sm),
                    if (connecting)
                      const SizedBox.square(
                        dimension: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.4,
                          color: CleanPalette.ink,
                        ),
                      )
                    else
                      const Icon(
                        Icons.chevron_right_rounded,
                        color: CleanPalette.inkMuted,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
