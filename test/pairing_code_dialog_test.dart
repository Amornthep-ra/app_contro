import 'dart:async';
import 'package:flutter/material.dart';
import 'package:pb_controller/core/widgets/clean_widgets.dart';
import 'package:pb_controller/core/widgets/connection_status_badge.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pb_controller/core/ble/ble_connection_coordinator.dart';
import 'package:pb_controller/core/widgets/pairing_code_dialog.dart';

void main() {
  for (final readyAfterReconnect in [false, true]) {
    testWidgets(
      'reconnect replaces pending dialog only when needed: $readyAfterReconnect',
      (tester) async {
        final coordinator = _SessionCoordinator();
        coordinator.debugEmitForTesting(
          const BleConnectionCoordinatorState(
            securityState: BleControlSecurityState.pairingRequired,
          ),
        );
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ConnectionStatusBadge(
                autoPromptPairing: true,
                coordinator: coordinator,
                isBleConnected: () => true,
                enableBlePlatformBindings: false,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(PairingCodeDialog), findsOneWidget);
        await tester.enterText(find.byType(TextField), 'Example1');
        await tester.pump();
        await tester.tap(find.text('Pair'));
        await tester.pump();
        coordinator.generation++;
        coordinator.releaseAutomaticPairingPrompt();
        expect(coordinator.pairingPromptPresentedForConnection, isFalse);
        coordinator.debugEmitForTesting(
          BleConnectionCoordinatorState(
            securityState: readyAfterReconnect
                ? BleControlSecurityState.ready
                : BleControlSecurityState.pairingRequired,
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byType(PairingCodeDialog),
          readyAfterReconnect ? findsNothing : findsOneWidget,
        );
        coordinator.result.complete(
          const BlePairingAttemptResult(
            ready: true,
            failure: BlePairingFailure.none,
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byType(PairingCodeDialog),
          readyAfterReconnect ? findsNothing : findsOneWidget,
        );
        expect(coordinator.cancellations, 0);
        if (!readyAfterReconnect) {
          expect(
            tester.widget<TextField>(find.byType(TextField)).controller!.text,
            isEmpty,
          );
          await tester.tap(find.text('Cancel'));
          await tester.pumpAndSettle();
          expect(coordinator.cancellations, 1);
        }
        await tester.pumpWidget(const SizedBox());
        await coordinator.dispose();
      },
    );
  }
  testWidgets(
    'session change removes only stale dialog without cancelling new link',
    (tester) async {
      final coordinator = _SessionCoordinator();
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navigator,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => promptForBlePairingCode(
                  context: context,
                  coordinator: coordinator,
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      navigator.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('Other page')),
        ),
      );
      await tester.pumpAndSettle();
      coordinator.generation++;
      coordinator.debugEmitForTesting(const BleConnectionCoordinatorState());
      await tester.pumpAndSettle();
      expect(find.byType(PairingCodeDialog, skipOffstage: false), findsNothing);
      expect(find.text('Other page'), findsOneWidget);
      expect(coordinator.cancellations, 0);
      await tester.pumpWidget(const SizedBox());
      await coordinator.dispose();
    },
  );
  testWidgets('a session change on top pops the dialog, so the page under '
      'it hears it is back on top', (tester) async {
    final coordinator = _SessionCoordinator();
    final observer = RouteObserver<ModalRoute<void>>();
    final host = GlobalKey<_RouteAwareHostState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorObservers: [observer],
        home: _RouteAwareHost(
          key: host,
          observer: observer,
          coordinator: coordinator,
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(host.currentState!.covered, isTrue);

    coordinator.generation++;
    coordinator.debugEmitForTesting(const BleConnectionCoordinatorState());
    await tester.pumpAndSettle();

    expect(find.byType(PairingCodeDialog), findsNothing);
    expect(host.currentState!.covered, isFalse);
    expect(coordinator.cancellations, 0);
    await tester.pumpWidget(const SizedBox());
    await coordinator.dispose();
  });
  group('closing while pairing', () {
    Future<_SessionCoordinator> openPrompt(WidgetTester tester) async {
      final coordinator = _SessionCoordinator();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => promptForBlePairingCode(
                  context: context,
                  coordinator: coordinator,
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(find.byType(PairingCodeDialog), findsOneWidget);
      return coordinator;
    }

    Future<void> submit(WidgetTester tester) async {
      await tester.enterText(find.byType(TextField), 'Example1');
      await tester.pump();
      await tester.tap(find.text('Pair'));
      await tester.pump();
    }

    Future<void> tapBeside(WidgetTester tester) async {
      await tester.tapAt(const Offset(4, 4));
      // The Pair spinner keeps animating: pump a fixed time, not settle.
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 500));
    }

    Future<void> systemBack(WidgetTester tester) async {
      await tester.binding.handlePopRoute();
      // The Pair spinner keeps animating: pump a fixed time, not settle.
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 500));
    }

    Future<void> finish(
      WidgetTester tester,
      _SessionCoordinator coordinator,
    ) async {
      if (!coordinator.result.isCompleted) {
        coordinator.result.complete(
          const BlePairingAttemptResult(
            ready: true,
            failure: BlePairingFailure.none,
          ),
        );
      }
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox());
      await coordinator.dispose();
    }

    for (final (name, close) in [
      ('a tap beside it', tapBeside),
      ('system Back', systemBack),
    ]) {
      testWidgets('$name while the code is checked keeps it open', (
        tester,
      ) async {
        final coordinator = await openPrompt(tester);
        await submit(tester);
        await close(tester);

        expect(find.byType(PairingCodeDialog), findsOneWidget);
        expect(coordinator.cancellations, 0);
        await finish(tester, coordinator);
      });
    }

    testWidgets('a tap beside it never closes it', (tester) async {
      final coordinator = await openPrompt(tester);
      await tapBeside(tester);

      expect(find.byType(PairingCodeDialog), findsOneWidget);
      expect(coordinator.cancellations, 0);
      await finish(tester, coordinator);
    });

    testWidgets('system Back before Pair cancels like Cancel', (tester) async {
      final coordinator = await openPrompt(tester);
      await systemBack(tester);

      expect(find.byType(PairingCodeDialog), findsNothing);
      expect(coordinator.cancellations, 1);
      await finish(tester, coordinator);
    });
  });

  testWidgets('Cancel closes the pairing dialog without a code', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: _DialogHost()));

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(find.text('cancelled'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Pair returns a valid code and keeps invalid code disabled', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: _DialogHost()));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'BAD');
    await tester.pump();
    expect(
      tester
          .widget<CleanPrimaryButton>(
            find.widgetWithText(CleanPrimaryButton, 'Pair'),
          )
          .onPressed,
      isNull,
    );

    await tester.enterText(find.byType(TextField), 'iLoU1234');
    await tester.pump();
    await tester.tap(find.text('Pair'));
    await tester.pumpAndSettle();

    expect(find.text('iLoU1234'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('storage failure keeps the dialog open and explains the retry', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => showDialog<bool>(
                context: context,
                builder: (_) => PairingCodeDialog(
                  onPair: (_) async => const BlePairingAttemptResult(
                    ready: false,
                    failure: BlePairingFailure.storageError,
                  ),
                ),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '7K9M2PQT');
    await tester.pump();
    await tester.tap(find.text('Pair'));
    await tester.pumpAndSettle();

    expect(find.byType(PairingCodeDialog), findsOneWidget);
    expect(
      find.text('Paired, but the PIN was not saved. Try again.'),
      findsOneWidget,
    );
  });

  testWidgets(
    'dialog remains laid out with a small height and keyboard inset',
    (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);

      await tester.pumpWidget(const MaterialApp(home: _DialogHost()));
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(find.byType(PairingCodeDialog), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  // Landscape phones with the keyboard up leave about 100-170 px. The
  // dialog used to show only Cancel and Pair there (and overflowed).
  for (final (size, keyboard) in [
    (const Size(800, 360), 240.0),
    (const Size(914, 411), 200.0),
  ]) {
    testWidgets('code field and Pair stay visible above a landscape keyboard: '
        '${size.width.toInt()}x${size.height.toInt()}', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
      addTearDown(tester.view.reset);

      await tester.pumpWidget(const MaterialApp(home: _DialogHost()));
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final visibleBottom = size.height - keyboard;
      for (final finder in [
        find.byType(TextField),
        find.widgetWithText(CleanSecondaryButton, 'Cancel'),
        find.widgetWithText(CleanPrimaryButton, 'Pair'),
      ]) {
        final rect = tester.getRect(finder);
        expect(rect.top, greaterThanOrEqualTo(0), reason: '$finder');
        expect(
          rect.bottom,
          lessThanOrEqualTo(visibleBottom),
          reason: '$finder',
        );
      }

      await tester.enterText(find.byType(TextField), 'iLoU1234');
      await tester.pump();
      await tester.tap(find.text('Pair'));
      await tester.pumpAndSettle();
      expect(find.text('iLoU1234'), findsOneWidget);
    });
  }

  testWidgets('the field keeps focus and text when the keyboard opens', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 360);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: _DialogHost()));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('Letters and numbers · 8–16'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'ABCD12');
    await tester.pump();
    final fieldState = tester.state(find.byType(EditableText));

    // The keyboard slides up: the dialog switches to its one-row layout.
    tester.view.viewInsets = const FakeViewPadding(bottom: 240);
    await tester.pumpAndSettle();

    expect(find.text('Letters and numbers · 8–16'), findsNothing);
    expect(tester.state(find.byType(EditableText)), same(fieldState));
    final editable = tester.widget<EditableText>(find.byType(EditableText));
    expect(editable.focusNode.hasFocus, isTrue);
    expect(editable.controller.text, 'ABCD12');
    expect(tester.takeException(), isNull);
  });

  // The clean dialog: one width whatever its text, 48 px buttons, and a
  // "Checking…" Pair button while the robot checks the PIN.
  Future<void> openDialog(
    WidgetTester tester, {
    bool replacing = false,
    Future<BlePairingAttemptResult> Function(String)? onPair,
  }) async {
    tester.view.physicalSize = const Size(411, 914);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => showDialog<bool>(
                context: context,
                builder: (_) => PairingCodeDialog(
                  replacingSavedCode: replacing,
                  onPair: onPair,
                ),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
  }

  // The dialog's white surface (Dialog itself fills the screen).
  Size dialogSize(WidgetTester tester) => tester.getSize(
    find
        .descendant(
          of: find.byType(Dialog),
          matching: find.byType(Material),
        )
        .first,
  );

  testWidgets('the dialog keeps one width, whatever its text', (tester) async {
    await openDialog(tester);
    final normal = dialogSize(tester);
    // 411 px phone: 24 px from each edge, up to 360 px.
    expect(normal.width, PairingCodeDialog.maxWidth);
    await tester.pumpWidget(const SizedBox());

    await openDialog(tester, replacing: true);
    expect(
      find.text('Your saved PIN no longer works. Enter the new PIN.'),
      findsOneWidget,
    );
    expect(dialogSize(tester).width, normal.width);
  });

  testWidgets('Cancel and Pair are 48 px tall and share the row', (
    tester,
  ) async {
    await openDialog(tester);
    final cancel = tester.getRect(
      find.widgetWithText(CleanSecondaryButton, 'Cancel'),
    );
    final pair = tester.getRect(
      find.widgetWithText(CleanPrimaryButton, 'Pair'),
    );
    expect(cancel.height, greaterThanOrEqualTo(48));
    expect(pair.height, greaterThanOrEqualTo(48));
    expect(cancel.width, closeTo(pair.width, 1));
    expect(cancel.top, pair.top);
    // The example shows in the empty field, not a third "Enter PIN".
    expect(find.text('e.g. PBROBOT1'), findsOneWidget);
    expect(find.text('Enter PIN'), findsOneWidget);
  });

  testWidgets('while the robot checks the PIN, Pair says Checking…', (
    tester,
  ) async {
    final answer = Completer<BlePairingAttemptResult>();
    await openDialog(tester, onPair: (_) => answer.future);
    await tester.enterText(find.byType(TextField), 'PBROBOT1');
    await tester.pump();
    await tester.tap(find.text('Pair'));
    await tester.pump();

    expect(find.text('Checking…'), findsOneWidget);
    expect(find.text('Pair'), findsNothing);
    expect(
      tester
          .widget<CleanSecondaryButton>(
            find.widgetWithText(CleanSecondaryButton, 'Cancel'),
          )
          .onPressed,
      isNull,
    );

    answer.complete(
      const BlePairingAttemptResult(
        ready: false,
        failure: BlePairingFailure.timeout,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Your robot did not answer. Try again.'), findsOneWidget);
    expect(find.text('Pair'), findsOneWidget);
  });
}

class _SessionCoordinator extends BleConnectionCoordinator {
  final result = Completer<BlePairingAttemptResult>();
  @override
  Future<BlePairingAttemptResult> savePairingCode(String code) => result.future;
  _SessionCoordinator() : super(listenToManagerAutoConnectRequests: false);
  int generation = 0;
  int cancellations = 0;
  @override
  int get pairingConnectionGeneration => generation;
  @override
  Future<void> cancelPairing(int generation) async {
    cancellations++;
  }
}

class _DialogHost extends StatefulWidget {
  const _DialogHost();

  @override
  State<_DialogHost> createState() => _DialogHostState();
}

class _DialogHostState extends State<_DialogHost> {
  String? _result;
  var _closed = false;

  Future<void> _open() async {
    final result = await showDialog<String>(
      context: context,
      builder: (_) => const PairingCodeDialog(),
    );
    if (!mounted) return;
    setState(() {
      _result = result;
      _closed = true;
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ElevatedButton(onPressed: _open, child: const Text('Open')),
          if (_closed) Text(_result ?? 'cancelled'),
        ],
      ),
    ),
  );
}

class _RouteAwareHost extends StatefulWidget {
  const _RouteAwareHost({
    super.key,
    required this.observer,
    required this.coordinator,
  });

  final RouteObserver<ModalRoute<void>> observer;
  final BleConnectionCoordinator coordinator;

  @override
  State<_RouteAwareHost> createState() => _RouteAwareHostState();
}

class _RouteAwareHostState extends State<_RouteAwareHost> with RouteAware {
  var covered = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    widget.observer.subscribe(this, ModalRoute.of(context)!);
  }

  @override
  void dispose() {
    widget.observer.unsubscribe(this);
    super.dispose();
  }

  @override
  void didPushNext() => covered = true;

  @override
  void didPopNext() => covered = false;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: TextButton(
      onPressed: () => promptForBlePairingCode(
        context: context,
        coordinator: widget.coordinator,
      ),
      child: const Text('Open'),
    ),
  );
}
