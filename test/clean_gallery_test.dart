// Renders every clean-style building block on one page at phone portrait,
// phone landscape and portrait with large text, and checks nothing
// overflows and every control keeps a 48 px target.
//
// To look at it, write the renders to PNG files:
//   flutter test test/clean_gallery_test.dart --dart-define=CLEAN_GALLERY_OUT=build/clean_gallery
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pb_controller/core/ble/ble_connection_coordinator.dart';
import 'package:pb_controller/core/ble/ble_presentation_state.dart';
import 'package:pb_controller/core/ui/clean_palette.dart';
import 'package:pb_controller/core/ui/clean_tokens.dart';
import 'package:pb_controller/core/widgets/ble_connection_panel.dart';
import 'package:pb_controller/core/widgets/ble_device_row.dart';
import 'package:pb_controller/core/widgets/ble_robot_status.dart';
import 'package:pb_controller/core/widgets/clean_chrome.dart';
import 'package:pb_controller/core/widgets/clean_widgets.dart';

const _outDir = String.fromEnvironment('CLEAN_GALLERY_OUT');

Future<void> _loadFonts() async {
  final roboto = FontLoader('Roboto');
  for (final path in [
    'assets/fonts/Roboto/static/Roboto-Regular.ttf',
    'assets/fonts/Roboto/static/Roboto-Bold.ttf',
  ]) {
    roboto.addFont(
      Future.value(ByteData.view(File(path).readAsBytesSync().buffer)),
    );
  }
  await roboto.load();
  final iconsPath =
      '${Platform.environment['FLUTTER_ROOT'] ?? ''}/bin/cache/artifacts/'
      'material_fonts/materialicons-regular.otf';
  if (File(iconsPath).existsSync()) {
    final icons = FontLoader('MaterialIcons')
      ..addFont(
        Future.value(ByteData.view(File(iconsPath).readAsBytesSync().buffer)),
      );
    await icons.load();
  }
}

class _Gallery extends StatelessWidget {
  const _Gallery();

  @override
  Widget build(BuildContext context) {
    void noop() {}
    return Scaffold(
      backgroundColor: CleanPalette.canvas,
      appBar: cleanAppBar(
        context: context,
        title: const PbBrandHeader(),
        scrolled: true,
        actions: const [
          BleStatusPill(
            presentation: BlePresentationState(BlePresentationKind.connected),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(CleanSpace.page),
        children: [
          const Text('Display', style: CleanText.display),
          const Text('Title', style: CleanText.title),
          const Text('Headline', style: CleanText.headline),
          const Text(
            'Body text, a hint or a longer line.',
            style: CleanText.body,
          ),
          const Text('Body small, a subtitle.', style: CleanText.bodySmall),
          const Text('CAPTION', style: CleanText.caption),
          const SizedBox(height: CleanSpace.section),
          const CleanSectionLabel('BUTTONS'),
          CleanPrimaryButton(
            label: 'Scan devices',
            icon: Icons.search,
            onPressed: noop,
          ),
          const SizedBox(height: CleanSpace.gap),
          Row(
            children: [
              Expanded(
                child: CleanSecondaryButton(
                  label: 'Reconnect',
                  icon: Icons.refresh_rounded,
                  onPressed: noop,
                ),
              ),
              const SizedBox(width: CleanSpace.gap),
              Expanded(
                child: CleanSecondaryButton(
                  label: 'Stop',
                  icon: Icons.stop_rounded,
                  tone: CleanPalette.danger,
                  onPressed: noop,
                ),
              ),
            ],
          ),
          const SizedBox(height: CleanSpace.gap),
          Wrap(
            spacing: CleanSpace.sm,
            runSpacing: CleanSpace.sm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              CleanIconButton(
                icon: Icons.tune_rounded,
                tooltip: 'Manage connection',
                onPressed: noop,
              ),
              const CleanBackButton(),
              CleanTextButton(
                label: 'Diagnostics',
                icon: Icons.monitor_heart_outlined,
                onPressed: noop,
              ),
              CleanSecondaryButton(label: 'Close', height: 48, onPressed: noop),
            ],
          ),
          const SizedBox(height: CleanSpace.gap),
          const Wrap(
            spacing: CleanSpace.sm,
            runSpacing: CleanSpace.sm,
            children: [
              CleanChip(label: 'Last used'),
              CleanChip(
                label: 'Paired',
                icon: Icons.verified_rounded,
                tone: CleanPalette.success,
              ),
              CleanStatusPill(label: 'SEARCHING', dot: CleanPalette.accent),
            ],
          ),
          const SizedBox(height: CleanSpace.section),
          const CleanSectionLabel('ROWS AND TILES'),
          CleanNavRow(
            icon: Icons.sports_esports_outlined,
            title: 'Controller',
            subtitle: 'Gamepad and joystick',
            onTap: noop,
          ),
          const SizedBox(height: CleanSpace.gap),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: CleanLinkTile(
                    icon: Icons.menu_book_outlined,
                    title: 'Guide',
                    subtitle: 'Examples on GitHub',
                    onTap: noop,
                  ),
                ),
                const SizedBox(width: CleanSpace.gap),
                Expanded(
                  child: CleanLinkTile(
                    icon: Icons.memory_rounded,
                    title: 'Arduino library',
                    subtitle: 'Download from GitHub',
                    onTap: noop,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: CleanSpace.section),
          const CleanSectionLabel('CONNECTION'),
          CleanCard(
            radius: CleanRadius.xl,
            padding: const EdgeInsets.all(CleanSpace.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const BleStatusSummary(
                  presentation: BlePresentationState(
                    BlePresentationKind.scanning,
                  ),
                  title: 'Scanning…',
                  hint: 'Keep your robot close to the phone.',
                  connected: false,
                  securityState: BleControlSecurityState.disconnected,
                  animate: false,
                ),
                const SizedBox(height: CleanSpace.lg),
                BleConnectionActions(
                  connected: false,
                  securityState: BleControlSecurityState.disconnected,
                  scanning: true,
                  scanSecondsLeft: 7,
                  connecting: false,
                  onScan: noop,
                  onStop: noop,
                  onDisconnect: noop,
                  onEnterPin: noop,
                ),
              ],
            ),
          ),
          const SizedBox(height: CleanSpace.md),
          BleLastRobotRow(
            name: 'PB-Robot-01',
            id: 'C8:2E:18:4A:9F:01',
            isCurrent: false,
            busy: false,
            canConnect: true,
            onConnect: noop,
            onForget: noop,
          ),
          const SizedBox(height: CleanSpace.md),
          CleanCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                BleDeviceRow(
                  name: 'PB-Robot-01',
                  rssi: -52,
                  lastUsed: true,
                  connecting: false,
                  enabled: true,
                  onTap: noop,
                ),
                const CleanDivider(indent: 68),
                BleDeviceRow(
                  name: 'PB-LineSonic',
                  rssi: -78,
                  lastUsed: false,
                  connecting: true,
                  enabled: false,
                  onTap: noop,
                ),
              ],
            ),
          ),
          const SizedBox(height: CleanSpace.md),
          const BleConnectedLine(rssi: -58),
        ],
      ),
    );
  }
}

void main() {
  setUpAll(_loadFonts);

  final cases = <(String, Size, double)>[
    ('portrait', const Size(411, 914), 1),
    ('landscape', const Size(914, 411), 1),
    ('portrait_text2', const Size(411, 914), 2),
  ];

  for (final (name, size, textScale) in cases) {
    testWidgets('gallery $name: no overflow, 48 px targets', (tester) async {
      tester.view.physicalSize = size * 2;
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      final boundary = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: ThemeData(fontFamily: 'Roboto'),
            home: MediaQuery(
              data: MediaQueryData(
                size: size,
                devicePixelRatio: 2,
                textScaler: TextScaler.linear(textScale),
              ),
              child: const _Gallery(),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);

      for (final finder in [
        find.byType(CleanIconButton),
        find.byType(TextButton),
      ]) {
        for (final element in finder.evaluate()) {
          final box = element.renderObject! as RenderBox;
          expect(box.size.height, greaterThanOrEqualTo(48), reason: '$element');
        }
      }

      if (_outDir.isNotEmpty) {
        await tester.runAsync(() async {
          final render =
              boundary.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary;
          final image = await render.toImage(pixelRatio: 2);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          final file = File('$_outDir/gallery_$name.png')
            ..createSync(recursive: true);
          file.writeAsBytesSync(bytes!.buffer.asUint8List());
        });
      }
    });
  }
}
