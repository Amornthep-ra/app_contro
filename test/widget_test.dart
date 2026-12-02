import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pb_controller/core/ui/clean_palette.dart';
import 'package:pb_controller/core/widgets/clean_chrome.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:pb_controller/core/ui/lavender_glass.dart';
import 'package:pb_controller/core/ble/ble_manager.dart';
import 'package:pb_controller/core/ui/control_mode.dart';
import 'package:pb_controller/core/ui/control_mode_preference.dart';
import 'package:pb_controller/core/utils/orientation_utils.dart';
import 'package:pb_controller/features/bluetooth/bluetooth_ble_page.dart';
import 'package:pb_controller/features/home/home_page.dart';
import 'package:pb_controller/features/gamepad/control_mode_settings_page.dart';
import 'package:pb_controller/features/gamepad/gamepad_page.dart';
import 'package:pb_controller/features/linesonic/linesonic_page.dart';
import 'package:pb_controller/features/linesonic/linesonic_pid_page.dart';
import 'package:pb_controller/features/linesonic/linesonic_sensor_page.dart';
import 'package:pb_controller/features/joystick/joystick/presentation/joystick.dart';
import 'package:pb_controller/core/widgets/gamepad_edit_shared.dart';
import 'package:pb_controller/core/widgets/gamepad_appbar_controls.dart';
import 'package:pb_controller/core/widgets/gamepad_cat_controls.dart';
import 'package:pb_controller/core/widgets/control_preset_dialog.dart';
import 'package:pb_controller/core/widgets/control_preset_slots.dart';
import 'package:pb_controller/core/widgets/layout_name_dialog.dart';
import 'package:pb_controller/core/widgets/connection_status_badge.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'support/gamepad_finders.dart';
import 'package:pb_controller/core/widgets/clean_widgets.dart';

void main() {
  setUp(OrientationUtils.resetForTesting);

  testWidgets('Control BLE badge blocks management while a session is active', (
    WidgetTester tester,
  ) async {
    var blocked = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ConnectionStatusBadge(
            isControlSessionActive: () => true,
            onManagementBlocked: () => blocked++,
          ),
        ),
      ),
    );

    await tester.tap(find.byType(ConnectionStatusBadge));
    await tester.pump();

    expect(blocked, 1);
    expect(find.byType(BottomSheet), findsNothing);
  });

  testWidgets('Control BLE badge opens its management sheet when idle', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ConnectionStatusBadge(isControlSessionActive: () => false),
        ),
      ),
    );

    await tester.tap(find.byType(ConnectionStatusBadge));
    await tester.pump();

    expect(find.byType(BottomSheet), findsOneWidget);
  });
  test(
    'Last control mode defaults to 4 BTN and persists the selection',
    () async {
      SharedPreferences.setMockInitialValues({});
      expect(await ControlModePreference.load(), ControlMode.fourButton);

      await ControlModePreference.save(ControlMode.joystick);
      expect(await ControlModePreference.load(), ControlMode.joystick);
    },
  );

  testWidgets('LineSonic pages sit on the plain canvas, no artwork', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    for (final page in const <Widget>[
      LineSonicPage(),
      LineSonicPidPage(),
      LineSonicSensorPage(),
    ]) {
      await tester.pumpWidget(MaterialApp(home: page));
      await tester.pump(const Duration(milliseconds: 300));

      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
      expect(scaffold.backgroundColor, CleanPalette.canvas);
      expect(find.byType(Image), findsNothing, reason: '$page');
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    }
  });

  testWidgets('Orientation utility restores portrait after Control landscape', (
    WidgetTester tester,
  ) async {
    final platformCalls = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        platformCalls.add(call);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    await tester.runAsync(() async {
      await OrientationUtils.setLandscapeOnly();
      await OrientationUtils.setPortraitOnly();
    });

    expect(platformCalls, hasLength(2));
    expect(platformCalls.first.arguments, [
      'DeviceOrientation.landscapeLeft',
      'DeviceOrientation.landscapeRight',
    ]);
    expect(platformCalls.last.arguments, [
      'DeviceOrientation.portraitUp',
      'DeviceOrientation.portraitDown',
    ]);
  });

  testWidgets('one failed orientation request does not break later ones', (
    WidgetTester tester,
  ) async {
    final platformCalls = <MethodCall>[];
    var fail = true;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        platformCalls.add(call);
        if (fail) {
          fail = false;
          throw PlatformException(code: 'orientation_failed');
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    await tester.runAsync(() async {
      await OrientationUtils.request(AppOrientation.landscape);
      // The failed one is tried again, then later ones still run.
      await OrientationUtils.request(AppOrientation.landscape);
      await OrientationUtils.request(AppOrientation.portrait);
    });

    expect(tester.takeException(), isA<PlatformException>());
    expect(platformCalls, hasLength(3));
    expect(platformCalls.last.arguments, [
      'DeviceOrientation.portraitUp',
      'DeviceOrientation.portraitDown',
    ]);
  });

  testWidgets('Orientation coordinator ignores duplicate requests', (
    WidgetTester tester,
  ) async {
    final platformCalls = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        platformCalls.add(call);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    await tester.runAsync(() async {
      await OrientationUtils.request(AppOrientation.landscape);
      await OrientationUtils.request(AppOrientation.landscape);
    });

    expect(platformCalls, hasLength(1));
    expect(platformCalls.single.arguments, [
      'DeviceOrientation.landscapeLeft',
      'DeviceOrientation.landscapeRight',
    ]);
  });

  testWidgets('Home page has the plain canvas below its app bar', (
    WidgetTester tester,
  ) async {
    final platformCalls = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        platformCalls.add(call);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    SharedPreferences.setMockInitialValues({});
    PackageInfo.setMockInitialValues(
      appName: 'PB Controller',
      packageName: 'com.example.pb_controller',
      version: '1.0.0',
      buildNumber: '1',
      buildSignature: '',
    );

    await tester.pumpWidget(const MaterialApp(home: HomePage()));
    await tester.pump();
    await tester.runAsync(
      () => OrientationUtils.request(AppOrientation.portrait),
    );

    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
    final appBar = tester.widget<AppBar>(find.byType(AppBar));

    expect(scaffold.extendBodyBehindAppBar, isTrue);
    expect(appBar.backgroundColor, Colors.transparent);
    expect(appBar.surfaceTintColor, Colors.transparent);
    expect(appBar.scrolledUnderElevation, 0);
    expect(appBar.systemOverlayStyle!.statusBarIconBrightness, Brightness.dark);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is ColoredBox && widget.color == LavenderPalette.canvas,
      ),
      findsOneWidget,
    );
    final portraitCalls = platformCalls
        .where((call) => call.method == 'SystemChrome.setPreferredOrientations')
        .toList();
    expect(portraitCalls, hasLength(1));
    expect(portraitCalls.single.arguments, [
      'DeviceOrientation.portraitUp',
      'DeviceOrientation.portraitDown',
    ]);
  });

  testWidgets('Home page re-locks portrait after returning from a child page', (
    WidgetTester tester,
  ) async {
    final platformCalls = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        platformCalls.add(call);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    SharedPreferences.setMockInitialValues({});
    PackageInfo.setMockInitialValues(
      appName: 'PB Controller',
      packageName: 'com.example.pb_controller',
      version: '1.0.0',
      buildNumber: '1',
      buildSignature: '',
    );

    await tester.pumpWidget(const MaterialApp(home: HomePage()));
    await tester.pump();
    await tester.tap(find.text('Controller'));
    await tester.pumpAndSettle();

    expect(findGamepad(GamepadVariant.four), findsOneWidget);
    expect(find.text('Control Modes'), findsNothing);
    Navigator.of(tester.element(findGamepad(GamepadVariant.four))).pop();
    await tester.pumpAndSettle();
    await tester.runAsync(
      () => OrientationUtils.request(AppOrientation.portrait),
    );

    final portraitCalls = platformCalls
        .where((call) => call.method == 'SystemChrome.setPreferredOrientations')
        .toList();
    expect(portraitCalls, hasLength(greaterThanOrEqualTo(2)));
    expect(portraitCalls.last.arguments, [
      'DeviceOrientation.portraitUp',
      'DeviceOrientation.portraitDown',
    ]);
  });

  testWidgets('Home page opens the saved control mode directly', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({'last_control_mode': 'joystick'});
    PackageInfo.setMockInitialValues(
      appName: 'PB Controller',
      packageName: 'com.example.pb_controller',
      version: '1.0.0',
      buildNumber: '1',
      buildSignature: '',
    );

    await tester.pumpWidget(const MaterialApp(home: HomePage()));
    await tester.pump();
    await tester.tap(find.text('Controller'));
    await tester.pumpAndSettle();

    expect(find.byType(JoystickPage), findsOneWidget);
    expect(find.text('Control Modes'), findsNothing);
  });

  testWidgets('Home page uses light status icons in dark theme', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    PackageInfo.setMockInitialValues(
      appName: 'PB Controller',
      packageName: 'com.example.pb_controller',
      version: '1.0.0',
      buildNumber: '1',
      buildSignature: '',
    );

    await tester.pumpWidget(
      MaterialApp(theme: ThemeData.dark(), home: const HomePage()),
    );
    await tester.pump();

    final appBar = tester.widget<AppBar>(find.byType(AppBar));

    expect(
      appBar.systemOverlayStyle!.statusBarIconBrightness,
      Brightness.light,
    );
  });

  testWidgets(
    'Home page is English-only and removes language and theme controls',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({'app_theme_mode': 'dark'});
      PackageInfo.setMockInitialValues(
        appName: 'PB Controller',
        packageName: 'com.example.pb_controller',
        version: '1.0.0',
        buildNumber: '1',
        buildSignature: '',
      );

      await tester.pumpWidget(const MaterialApp(home: HomePage()));
      await tester.pump();

      expect(find.text('EN'), findsNothing);
      expect(find.text('TH'), findsNothing);
      expect(find.text('Contact'), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Image &&
              widget.image is AssetImage &&
              (widget.image as AssetImage).assetName ==
                  'assets/icons/HomeUnified/Theme-Palette.png',
        ),
        findsNothing,
      );
    },
  );

  testWidgets(
    'Home page keeps Contact compact and discoverable across layouts',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      PackageInfo.setMockInitialValues(
        appName: 'PB Controller',
        packageName: 'com.example.pb_controller',
        version: '1.0.0',
        buildNumber: '1',
        buildSignature: '',
      );
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      for (final size in <Size>[const Size(360, 640), const Size(800, 400)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        await tester.pumpWidget(
          const MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(1.3)),
              child: HomePage(),
            ),
          ),
        );
        await tester.pump();

        final contact = find.byKey(const ValueKey('home-contact-action'));
        expect(contact, findsOneWidget);
        expect(
          find.descendant(
            of: contact,
            matching: find.text('Follow us on Facebook'),
          ),
          findsOneWidget,
        );
        // Tiles on one row share a height, however the text wraps.
        final library = find.byKey(
          const ValueKey('home-arduino-library-action'),
        );
        expect(tester.getSize(contact), tester.getSize(library));
        expect(tester.getTopLeft(contact).dy, tester.getTopLeft(library).dy);

        final semantics = tester.getSemantics(contact);
        expect(semantics.label, contains('Contact'));
        expect(semantics.label, contains('Follow us on Facebook'));
        expect(semantics.flagsCollection.isButton, isTrue);

        // Resources is a 2 x 2 grid: Guide and How to use on the first
        // row, Contact on the second.
        final tutorial = find.byKey(const ValueKey('home-tutorial-action'));
        expect(tutorial, findsOneWidget);
        expect(
          tester.getBottomLeft(tutorial).dy,
          lessThanOrEqualTo(tester.getTopLeft(contact).dy),
        );
        final tutorialSemantics = tester.getSemantics(tutorial);
        expect(tutorialSemantics.label, contains('How to use'));
        expect(tutorialSemantics.label, contains('YouTube'));
        expect(tutorialSemantics.flagsCollection.isButton, isTrue);

        // Guide is first, beside How to use, with the same look and size.
        final guide = find.byKey(const ValueKey('home-guide-action'));
        expect(guide, findsOneWidget);
        expect(tester.getTopLeft(guide).dy, tester.getTopLeft(tutorial).dy);
        expect(
          tester.getTopRight(guide).dx,
          lessThan(tester.getTopLeft(tutorial).dx),
        );
        expect(tester.getSize(guide), tester.getSize(tutorial));
        expect(tester.takeException(), isNull);
        final guideSemantics = tester.getSemantics(guide);
        expect(guideSemantics.label, contains('Guide'));
        expect(guideSemantics.label, contains('GitHub'));
        expect(guideSemantics.flagsCollection.isButton, isTrue);
      }
    },
  );

  testWidgets('Home Guide opens the GitHub guide externally', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    PackageInfo.setMockInitialValues(
      appName: 'PB Controller',
      packageName: 'com.example.pb_controller',
      version: '1.0.0',
      buildNumber: '1',
      buildSignature: '',
    );
    final launched = <MethodCall>[];
    const channel = MethodChannel('plugins.flutter.io/url_launcher');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      launched.add(call);
      return true;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    await tester.pumpWidget(
      const MaterialApp(home: HomePage(animateBackground: false)),
    );
    await tester.pumpAndSettle();

    final guide = find.byKey(const ValueKey('home-guide-action'));
    await tester.ensureVisible(guide);
    await tester.pumpAndSettle();
    await tester.tap(guide);
    await tester.pumpAndSettle();

    final launches = launched.where((c) => c.method == 'launch').toList();
    expect(launches, hasLength(1));
    final args = launches.single.arguments as Map;
    expect(
      args['url'],
      'https://github.com/Amornthep-ra/PB-BLE-Example-All.git',
    );
    expect(find.text('Unable to open the guide.'), findsNothing);
  });

  testWidgets('Home page keeps Scan devices as the BLE navigation action', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    PackageInfo.setMockInitialValues(
      appName: 'PB Controller',
      packageName: 'com.example.pb_controller',
      version: '1.0.0',
      buildNumber: '1',
      buildSignature: '',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: HomePage(
          blePageBuilder: (_) =>
              const BluetoothBlePage(enableBlePlatformBindings: false),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Scan devices'), findsOneWidget);
    await tester.tap(find.text('Scan devices'));
    await tester.pumpAndSettle();
    expect(find.text('BLE Connection'), findsOneWidget);
    expect(find.text('ROBOTS NEARBY'), findsOneWidget);
    expect(find.byType(CleanBackButton), findsOneWidget);
    expect(tester.getSize(find.byType(CleanBackButton)), const Size(48, 48));
  });

  testWidgets('LineSonic uses the clean round Back and opens both tools', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.of(context).push<void>(
                MaterialPageRoute<void>(builder: (_) => const LineSonicPage()),
              ),
              child: const Text('Open LineSonic'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open LineSonic'));
    await tester.pumpAndSettle();

    final appBar = tester.widget<AppBar>(find.byType(AppBar));
    expect(appBar.systemOverlayStyle!.statusBarIconBrightness, Brightness.dark);
    expect(find.byType(CleanBackButton), findsOneWidget);
    expect(tester.getSize(find.byType(CleanBackButton)), const Size(48, 48));

    await tester.tap(find.text('PID Tuning'));
    await tester.pumpAndSettle();
    expect(find.text('PID Tuning'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Read Sensor'));
    await tester.pumpAndSettle();
    expect(find.text('Read Sensor'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    // Bluetooth opens the shared connection sheet, as on PID Tuning and
    // Read Sensor.
    expect(find.byType(ConnectionStatusBadge), findsOneWidget);
  });

  test(
    'BLE device name prefers the active connection and has safe fallbacks',
    () {
      expect(
        resolveBleConnectedDeviceName(
          currentName: 'PrinceBot',
          currentId: 'AA:BB',
          lastDeviceName: 'Old bot',
        ),
        'PrinceBot',
      );
      expect(
        resolveBleConnectedDeviceName(
          currentId: 'AA:BB',
          lastDeviceName: 'Old bot',
        ),
        'AA:BB',
      );
      expect(
        resolveBleConnectedDeviceName(lastDeviceName: 'Old bot'),
        'Old bot',
      );
      expect(resolveBleConnectedDeviceName(), 'Unknown');
      expect(
        isCurrentBleDeviceId(
          candidateDeviceId: 'AA:BB',
          currentDeviceId: 'AA:BB',
        ),
        isTrue,
      );
      expect(
        isCurrentBleDeviceId(
          candidateDeviceId: 'CC:DD',
          currentDeviceId: 'AA:BB',
        ),
        isFalse,
      );
    },
  );

  test('Control settings route closes without a reverse animation', () {
    final route = controlModeSettingsRoute(
      mode: ControlMode.fourButton,
      onManageLayouts: () async {},
    );

    expect(route.transitionDuration, const Duration(milliseconds: 160));
    expect(route.reverseTransitionDuration, Duration.zero);
  });
  testWidgets('Control settings opens edit layout and returns mode actions', (
    WidgetTester tester,
  ) async {
    ControlModeSettingsResult? result;
    var presetCalls = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                result = await Navigator.of(context)
                    .push<ControlModeSettingsResult>(
                      controlModeSettingsRoute(
                        mode: ControlMode.fourButton,
                        onManageLayouts: () async {
                          presetCalls++;
                          await showModalBottomSheet<void>(
                            context: context,
                            builder: (sheetContext) => TextButton(
                              onPressed: () => Navigator.of(sheetContext).pop(),
                              child: const Text('Close presets'),
                            ),
                          );
                        },
                      ),
                    );
              },
              child: const Text('Open settings'),
            ),
          ),
        ),
      ),
    );

    Future<void> openSettings() async {
      await tester.tap(find.text('Open settings'));
      await tester.pumpAndSettle();
    }

    await openSettings();
    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('CONTROL MODE'), findsOneWidget);
    // Two modes: Gamepad (4 buttons / 8 buttons) and Joystick.
    expect(find.text('Gamepad'), findsOneWidget);
    expect(find.text('4 buttons'), findsOneWidget);
    expect(find.text('8 buttons'), findsOneWidget);
    expect(find.text('Joystick'), findsOneWidget);
    expect(find.text('4 BTN'), findsNothing);
    expect(find.text('8 BTN'), findsNothing);
    expect(find.text('Edit layout'), findsOneWidget);
    expect(find.text('Saved layouts'), findsOneWidget);
    // The Layout section names the mode it applies to.
    expect(find.text('Gamepad · 4 buttons'), findsOneWidget);

    await tester.tap(find.text('Edit layout'));
    await tester.pumpAndSettle();
    expect(result?.mode, ControlMode.fourButton);
    expect(result?.open, ControlModeOpen.layoutEditor);
    expect(find.text('Settings'), findsNothing);

    // Saved layouts of the current mode open over Settings.
    await openSettings();
    await tester.tap(find.text('Saved layouts'));
    await tester.pumpAndSettle();
    expect(presetCalls, 1);
    expect(find.text('Close presets'), findsOneWidget);
    await tester.tap(find.text('Close presets'));
    await tester.pumpAndSettle();
    expect(find.text('Settings'), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp(r'^Gamepad, selected')),
      findsOneWidget,
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('4 buttons')),
      isSemantics(label: '4 buttons', isButton: true, isSelected: true),
    );

    // Picking a mode keeps Settings open; Back switches to it.
    await tester.tap(find.text('8 buttons'));
    await tester.pumpAndSettle();
    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('Gamepad · 8 buttons'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Back'));
    await tester.pumpAndSettle();
    expect(result?.mode, ControlMode.eightButton);
    expect(result?.open, isNull);

    // Another mode + Edit layout: switch there and open its editor.
    await openSettings();
    await tester.tap(find.text('Joystick'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(CleanChip, 'Joystick'), findsOneWidget);
    await tester.tap(find.text('Edit layout'));
    await tester.pumpAndSettle();
    expect(result?.mode, ControlMode.joystick);
    expect(result?.open, ControlModeOpen.layoutEditor);

    // Another mode + Saved layouts: switch there and open them; the current
    // mode's sheet is not shown.
    await openSettings();
    await tester.tap(find.text('8 buttons'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Saved layouts'));
    await tester.pumpAndSettle();
    expect(result?.mode, ControlMode.eightButton);
    expect(result?.open, ControlModeOpen.savedLayouts);
    expect(presetCalls, 1);
    expect(find.text('Settings'), findsNothing);
  });

  testWidgets('Start control uses a fixed-size action with loading state', (
    WidgetTester tester,
  ) async {
    var startCalls = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: GamepadStartStopControlButton(
            isStarted: false,
            onPressed: () => startCalls++,
          ),
        ),
      ),
    );

    expect(find.bySemanticsLabel('Start control'), findsOneWidget);
    expect(find.text('Start'), findsOneWidget);
    expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);
    expect(
      tester.getSize(find.byType(GamepadStartStopControlButton)).height,
      48,
    );
    await tester.tap(find.byType(GamepadStartStopControlButton));
    expect(startCalls, 1);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: const GamepadStartStopControlButton(
            isStarted: false,
            isBusy: true,
            onPressed: null,
          ),
        ),
      ),
    );
    expect(find.bySemanticsLabel('Starting control'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    var emergencyStopCalls = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: GamepadStartStopControlButton(
            isStarted: true,
            onPressed: () => emergencyStopCalls++,
          ),
        ),
      ),
    );

    expect(find.bySemanticsLabel('Emergency Stop'), findsOneWidget);
    // A word and a shape, not only red: "■ Stop".
    expect(find.text('Stop'), findsOneWidget);
    expect(find.byIcon(Icons.stop_rounded), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(GamepadStartStopControlButton),
        matching: find.byType(AnimatedContainer),
      ),
      findsNothing,
    );
    expect(BleManager.emergencyStopRepeats, 3);

    await tester.tap(find.byType(GamepadStartStopControlButton));
    expect(emergencyStopCalls, 1);
  });

  testWidgets('Cat speed choice shows labels and selected state', (
    WidgetTester tester,
  ) async {
    var selected = '';
    await tester.pumpWidget(
      MaterialApp(
        home: Row(
          children: [
            GamepadCatChoiceTile(
              asset: 'missing-low.png',
              label: 'Lo',
              accent: Colors.green,
              selected: false,
              onTap: () => selected = 'Lo',
            ),
            GamepadCatChoiceTile(
              asset: 'missing-med.png',
              label: 'Med',
              accent: Colors.yellow,
              selected: true,
              onTap: () => selected = 'Med',
            ),
            GamepadCatChoiceTile(
              asset: 'missing-hi.png',
              label: 'Hi',
              accent: Colors.red,
              selected: false,
              onTap: () => selected = 'Hi',
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Lo'), findsOneWidget);
    expect(find.text('Med'), findsOneWidget);
    expect(find.text('Hi'), findsOneWidget);
    expect(find.byIcon(Icons.speed_rounded), findsNWidgets(3));
    await tester.tap(find.text('Hi'));
    expect(selected, 'Hi');
  });

  testWidgets('Control preset dialog updates slots and closes after load', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 720));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var loadCalls = 0;
    var clearCalls = 0;
    final slots = <ControlPresetSlot>[
      const ControlPresetSlot(slot: 1, name: 'Preset 1', hasData: false),
      const ControlPresetSlot(slot: 2, name: 'Preset 2', hasData: false),
      const ControlPresetSlot(slot: 3, name: 'Preset 3', hasData: false),
      const ControlPresetSlot(slot: 4, name: 'Preset 4', hasData: false),
      const ControlPresetSlot(slot: 5, name: 'Preset 5', hasData: false),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showControlPresetDialog(
                context: context,
                slots: slots,
                onSave: (slot) => ControlPresetSlot(
                  slot: slot.slot,
                  name: 'Cruise',
                  hasData: true,
                ),
                onLoad: (_) => loadCalls++,
                onClear: (slot) {
                  clearCalls++;
                  return ControlPresetSlot(
                    slot: slot.slot,
                    name: 'Preset ${slot.slot}',
                    hasData: false,
                  );
                },
              ),
              child: const Text('Open presets'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open presets'));
    await tester.pumpAndSettle();
    expect(find.text('Saved layouts'), findsOneWidget);
    expect(find.text('Empty'), findsNWidgets(5));
    // Theme font, not the framework's monospace "no Material" text style.
    expect(
      DefaultTextStyle.of(
        tester.element(find.text('Saved layouts')),
      ).style.fontFamily,
      isNot('monospace'),
    );

    await tester.tap(find.text('Save').first);
    await tester.pumpAndSettle();
    expect(find.text('Cruise'), findsOneWidget);
    expect(find.text('Empty'), findsNWidgets(4));
    expect(find.text('Use'), findsOneWidget);
    expect(find.text('Save here'), findsOneWidget);

    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(clearCalls, 1);
    expect(find.text('Empty'), findsNWidgets(5));

    await tester.tap(find.text('Save').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use'));
    await tester.pumpAndSettle();
    expect(loadCalls, 1);
    expect(find.text('Saved layouts'), findsNothing);

    // A phone held sideways: the list scrolls and Close stays in view.
    await tester.binding.setSurfaceSize(const Size(800, 360));
    await tester.tap(find.text('Open presets'));
    await tester.pumpAndSettle();
    expect(find.text('Close').hitTestable(), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('5'),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('5').hitTestable(), findsOneWidget);
  });

  testWidgets('Layout name dialog waits for typing, then checks the name', (
    WidgetTester tester,
  ) async {
    String? savedName = 'unset';
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                savedName = await showLayoutNameDialog(
                  context: context,
                  validator: validateControlPresetName,
                );
              },
              child: const Text('Name it'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Name it'));
    await tester.pumpAndSettle();
    expect(find.text('Name this layout'), findsOneWidget);
    // Nothing red before typing; Save waits for a name.
    expect(find.text('Type a name.'), findsNothing);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Name this layout'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'a/b');
    await tester.pumpAndSettle();
    expect(
      find.text('Use only letters, numbers, spaces, - and _.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Name this layout'), findsOneWidget);

    await tester.enterText(find.byType(TextField), ' Cruise ');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(savedName, 'Cruise');

    await tester.tap(find.text('Name it'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(savedName, isNull);
  });

  testWidgets(
    'Gamepad notices use semantic icons and replace the active notice',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: SizedBox.expand(key: Key('notice-host'))),
        ),
      );
      final context = tester.element(find.byKey(const Key('notice-host')));
      showGamepadTopNotice(
        context,
        message: 'Connection failed',
        style: GamepadNoticeStyle.error,
      );
      await tester.pump();
      expect(find.byIcon(Icons.error_outline_rounded), findsOneWidget);

      showGamepadTopNotice(
        context,
        message: 'Copied',
        style: GamepadNoticeStyle.success,
      );
      await tester.pump();
      expect(find.text('Connection failed'), findsNothing);
      expect(find.byIcon(Icons.check_circle_outline_rounded), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
    },
  );

  testWidgets('Edit selection: ink ring on the touch area, red glow warns', (
    WidgetTester tester,
  ) async {
    Widget subject({
      required bool selected,
      required bool dimmed,
      required bool warning,
      required bool withMask,
    }) {
      return MaterialApp(
        home: Center(
          child: SizedBox.square(
            dimension: 100,
            child: GamepadEditSelectionVisual(
              selected: selected,
              dimmed: dimmed,
              warning: warning,
              selectionMask: withMask
                  ? const Padding(
                      padding: EdgeInsets.all(8),
                      child: FlutterLogo(),
                    )
                  : null,
              child: const ColoredBox(color: Colors.purple),
            ),
          ),
        ),
      );
    }

    await tester.pumpWidget(
      subject(selected: true, dimmed: false, warning: false, withMask: true),
    );

    final visual = find.byType(GamepadEditSelectionVisual);
    final opacity = tester.widget<AnimatedOpacity>(
      find.descendant(of: visual, matching: find.byType(AnimatedOpacity)),
    );
    final scale = tester.widget<AnimatedScale>(
      find.descendant(of: visual, matching: find.byType(AnimatedScale)),
    );
    final layers = tester
        .widgetList<GamepadEditAlphaGlowLayer>(
          find.byType(GamepadEditAlphaGlowLayer),
        )
        .toList();

    expect(opacity.opacity, 1);
    expect(scale.scale, GamepadEditSelectionVisual.selectedScale);
    // No glow for a plain selection: a solid ink ring, not scaled, on the
    // control's whole box (where a press counts).
    expect(layers, isEmpty);
    expect(GamepadEditSelectionVisual.selectionColor, CleanPalette.ink);
    final ring = find.byKey(GamepadTouchAreaOutline.outlineKey);
    expect(ring, findsOneWidget);
    expect(tester.getSize(ring), const Size.square(100));
    final ringBorder =
        (tester.widget<DecoratedBox>(ring).decoration as BoxDecoration)
            .border!
            .top;
    expect(ringBorder.color, CleanPalette.ink);
    expect(ringBorder.width, GamepadEditSelectionVisual.haloBorderWidth);

    await tester.pumpWidget(
      subject(selected: false, dimmed: true, warning: false, withMask: true),
    );
    final dimmedOpacity = tester.widget<AnimatedOpacity>(
      find.descendant(of: visual, matching: find.byType(AnimatedOpacity)),
    );
    expect(dimmedOpacity.opacity, GamepadEditSelectionVisual.dimmedOpacity);

    await tester.pumpWidget(
      subject(selected: true, dimmed: false, warning: true, withMask: true),
    );
    await tester.pumpAndSettle();
    final warningLayers = tester
        .widgetList<GamepadEditAlphaGlowLayer>(
          find.byType(GamepadEditAlphaGlowLayer),
        )
        .toList();
    expect(warningLayers, hasLength(2));
    expect(
      warningLayers.every(
        (layer) => layer.color == GamepadEditSelectionVisual.warningColor,
      ),
      isTrue,
    );

    expect(find.byKey(GamepadTouchAreaOutline.outlineKey), findsNothing);

    await tester.pumpWidget(
      subject(selected: true, dimmed: false, warning: false, withMask: false),
    );
    await tester.pumpAndSettle();
    expect(find.byType(GamepadEditAlphaGlowLayer), findsNothing);
    expect(find.byKey(GamepadTouchAreaOutline.outlineKey), findsOneWidget);

    await tester.pumpWidget(
      subject(selected: true, dimmed: false, warning: true, withMask: false),
    );
    await tester.pumpAndSettle();
    final haloFinder = find.byKey(GamepadEditSelectionVisual.haloKey);
    final halo = tester.widget<AnimatedContainer>(haloFinder);
    final decoration = halo.decoration! as BoxDecoration;
    expect(tester.getSize(haloFinder), const Size.square(100));
    expect(
      decoration.border!.top.color,
      GamepadEditSelectionVisual.warningColor,
    );
    expect(find.byKey(GamepadTouchAreaOutline.outlineKey), findsNothing);
  });

  test('Edit lock label names the action the button performs', () {
    expect(gamepadEditLockLabel(locked: false), 'Lock');
    expect(gamepadEditLockLabel(locked: true), 'Unlock');
  });
}
