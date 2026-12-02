// lib/features/linesonic/linesonic_page.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/ui/clean_palette.dart';
import '../../core/widgets/clean_widgets.dart';
import 'linesonic_chrome.dart';
import 'linesonic_pid_page.dart';
import 'linesonic_sensor_page.dart';

/// LineSonic menu: PID Tuning and Read Sensor.
class LineSonicPage extends StatefulWidget {
  const LineSonicPage({super.key});

  @override
  State<LineSonicPage> createState() => _LineSonicPageState();
}

class _LineSonicPageState extends State<LineSonicPage> {
  bool _openingPage = false;
  bool _scrolled = false;

  Future<void> _openPage(Widget page) async {
    if (_openingPage) return;
    setState(() => _openingPage = true);
    HapticFeedback.selectionClick();
    try {
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
    } finally {
      if (mounted) {
        setState(() => _openingPage = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: CleanPalette.canvas,
      appBar: lineSonicAppBar(
        context: context,
        title: 'LineSonic',
        scrolled: _scrolled,
      ),
      body: SafeArea(
        top: false,
        child: LineSonicBody(
          onScrolled: (value) {
            if (value != _scrolled) setState(() => _scrolled = value);
          },
          child: ListView(
            padding: lineSonicGutter(context),
            children: [
              const CleanSectionLabel('TOOLS'),
              CleanNavRow(
                icon: Icons.tune_rounded,
                title: 'PID Tuning',
                subtitle: 'Set how the robot follows the line',
                enabled: !_openingPage,
                onTap: () => _openPage(const LineSonicPidPage()),
              ),
              const SizedBox(height: 10),
              CleanNavRow(
                icon: Icons.sensors_rounded,
                title: 'Read Sensor',
                subtitle: 'See what each line sensor sees',
                enabled: !_openingPage,
                onTap: () => _openPage(const LineSonicSensorPage()),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
