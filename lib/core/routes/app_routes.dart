// lib/core/routes/app_routes.dart
import 'package:flutter/material.dart';
import '../../features/home/home_page.dart';
import '../../features/linesonic/linesonic_page.dart';
import '../../features/bluetooth/bluetooth_ble_page.dart';
import '../../features/gamepad/gamepad_page.dart';
import '../../features/joystick/joystick/presentation/joystick.dart';
import '../../features/splash/power_on_splash.dart';
import '../ui/control_mode.dart';

/// Lets pages react when a route above them is popped (see [RouteAware]).
final RouteObserver<ModalRoute<void>> appRouteObserver =
    RouteObserver<ModalRoute<void>>();

class AppRoutes {
  static const String home = '/';
  static const String lineSonic = '/linesonic';
  static const String bluetoothBle = '/bluetooth-ble';
  static const String gamepad = '/gamepad';
  static const String gamepad4Button = kGamepad4ButtonRoute;
  static const String gamepad8Button = kGamepad8ButtonRoute;
  static const String dualJoystickMode1 = kJoystickRoute;

  /// What a control page should open on arrival when Settings switched to
  /// it (Edit layout / Saved layouts for another mode).
  static ControlModeOpen? _openOnArrival(RouteSettings settings) {
    final arguments = settings.arguments;
    return arguments is ControlPageArguments ? arguments.open : null;
  }

  /// The app opens on the power-on splash, which then fades into Home and
  /// replaces itself, so Home is the first route as before.
  static List<Route<dynamic>> onGenerateInitialRoutes(String _) => [
    PageRouteBuilder<void>(
      settings: const RouteSettings(name: 'power-on'),
      pageBuilder: (_, _, _) => PowerOnSplash(
        nextRoute: () => fadeToPage(const HomePage(), name: home),
      ),
    ),
  ];

  static Route<dynamic> onGenerateRoute(RouteSettings settings) {
    switch (settings.name) {
      case home:
        return MaterialPageRoute(builder: (_) => const HomePage());

      case lineSonic:
        return MaterialPageRoute(builder: (_) => const LineSonicPage());

      case bluetoothBle:
        return MaterialPageRoute(builder: (_) => const BluetoothBlePage());

      case gamepad:
        return MaterialPageRoute(
          builder: (_) => const GamepadPage(variant: GamepadVariant.four),
        );

      case gamepad4Button:
        return MaterialPageRoute(
          builder: (_) => GamepadPage(
            variant: GamepadVariant.four,
            openOnArrival: _openOnArrival(settings),
          ),
        );

      case gamepad8Button:
        return MaterialPageRoute(
          builder: (_) => GamepadPage(
            variant: GamepadVariant.eight,
            openOnArrival: _openOnArrival(settings),
          ),
        );

      case dualJoystickMode1:
        return MaterialPageRoute(
          builder: (_) => JoystickPage(openOnArrival: _openOnArrival(settings)),
        );

      default:
        return MaterialPageRoute(builder: (_) => const HomePage());
    }
  }
}
