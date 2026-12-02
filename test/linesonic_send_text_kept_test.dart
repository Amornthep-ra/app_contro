import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pb_controller/core/ble/ble_manager.dart';
import 'package:pb_controller/features/linesonic/linesonic_pid_page.dart';
import 'package:pb_controller/features/linesonic/linesonic_sensor_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The exact text each LineSonic button sends to the board. Recorded on
/// `main` before the clean restyle; the restyle must not change a byte
/// (owner rule 1: the Arduino library reads these).
void main() {
  final steps = <Map<String, Object>>[
    {
      'mode': 'TIME',
      'kp': '1.2',
      'kd': '8',
      'speed': '60',
      'value': '1500',
      'continueAfter': true,
      'afterMs': '200',
      'afterSpeed': '40',
      'stopBetween': false,
      'stopMs': '0',
      'holdMode': 1,
      'holdMs': '120',
      'holdThreshold': '650',
      'lineColor': 0,
      'collapsed': false,
      'showOptions': true,
    },
    {
      'mode': 'CHECKSUM',
      'kp': '0,8',
      'kd': '5',
      'speed': '80',
      'value': '3',
      'continueAfter': false,
      'afterMs': '0',
      'afterSpeed': '0',
      'stopBetween': true,
      'stopMs': '100',
      'holdMode': 2,
      'holdMs': '90',
      'holdThreshold': '300',
      'lineColor': 1,
      'collapsed': true,
      'showOptions': false,
    },
    {
      'mode': 'TIME',
      'kp': '3',
      'kd': '0',
      'speed': '100',
      'value': '250',
      'continueAfter': false,
      'afterMs': '0',
      'afterSpeed': '0',
      'stopBetween': false,
      'stopMs': '0',
      'holdMode': 0,
      'holdMs': '0',
      'holdThreshold': '0',
      'lineColor': 0,
      'collapsed': false,
      'showOptions': true,
    },
  ];

  setUp(() {
    BleManager.instance.setTrafficMode(BleTrafficMode.textCommand);
  });

  tearDown(() {
    BleManager.instance.debugPresentConnectionForTesting(
      status: BleConnectionStatus.disconnected,
    );
  });

  Future<void> press(WidgetTester tester, Pattern label) async {
    final button = find.textContaining(label);
    await tester.scrollUntilVisible(
      button,
      200,
      // The page's list (each text field has a Scrollable of its own).
      scrollable: find
          .descendant(
            of: find.byType(CustomScrollView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    // The last "Sent …" snack bar can sit over the Board buttons.
    tester
        .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger).last)
        .removeCurrentSnackBar();
    // Let the scroll come to rest; a tap on a moving list only stops it.
    await tester.pumpAndSettle();
    await tester.tap(button.first);
    await tester.pump(const Duration(milliseconds: 300));
    // Past the 3 s / 1 s cooldowns.
    await tester.pump(const Duration(seconds: 4));
  }

  testWidgets('PID buttons send the same text as before', (tester) async {
    SharedPreferences.setMockInitialValues({
      'linesonic_steps_v2': jsonEncode(steps),
    });
    BleManager.instance.debugPresentConnectionForTesting(
      status: BleConnectionStatus.connected,
      connected: true,
      deviceName: 'LineSonic',
      mtu: 512,
    );
    tester.view.physicalSize = const Size(700, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final sent = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: LineSonicPidPage(
          sendOverride: (c) async {
            sent.add(c);
            return BleWriteResult.sent;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    await press(tester, RegExp(r'^Send [Aa]ll$'));
    await press(tester, RegExp(r'^Send PD'));
    await press(tester, 'SW1');
    await press(tester, RegExp(r'^Reset [Bb]oard$'));

    expect(sent, [
      'SEQ=TIME,1500,1.2,8,60,200,40,0,0,120,650,1;'
          'CHECKSUM,3,0.8,5,80,0,0,100,1,90,300,2;'
          'TIME,250,3,0,100,0,0,0,0,0,0,0',
      'SEQPD=1.2,8,60;0.8,5,80;3,0,100',
      'SW1=1',
      'RESET=1',
    ]);
  });

  testWidgets('Read now sends SENS=1', (tester) async {
    BleManager.instance.debugPresentConnectionForTesting(
      status: BleConnectionStatus.connected,
      connected: true,
      deviceName: 'LineSonic',
      mtu: 512,
    );
    final sent = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: LineSonicSensorPage(
          sendOverride: (c) async {
            sent.add(c);
            return BleWriteResult.sent;
          },
          dataOverride: const Stream<List<int>>.empty(),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.textContaining(RegExp(r'^Read [Nn]ow$')));
    await tester.pump();
    expect(sent, ['SENS=1']);
  });
}
