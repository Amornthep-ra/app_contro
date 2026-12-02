import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pb_controller/core/ble/ble_manager.dart';
import 'package:pb_controller/core/widgets/clean_widgets.dart';
import 'package:pb_controller/features/linesonic/linesonic_pid_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The clean PID page: Undo after Delete step, questions before a preset
/// replaces or loses steps, and step cards that stay inside their border.
void main() {
  const stepsKey = 'linesonic_steps_v2';
  const presetsKey = 'linesonic_presets_v1';

  Map<String, Object> step(String kp) => {
    'mode': 'TIME',
    'kp': kp,
    'kd': '0.8',
    'speed': '50',
    'value': '1000',
    'continueAfter': false,
    'afterMs': '0',
    'afterSpeed': '0',
    'stopBetween': false,
    'stopMs': '0',
    'holdMode': 0,
    'holdMs': '0',
    'holdThreshold': '0',
    'lineColor': 0,
    'collapsed': true,
    'showOptions': true,
  };

  setUp(() {
    BleManager.instance.setTrafficMode(BleTrafficMode.textCommand);
  });

  Future<void> openPage(
    WidgetTester tester, {
    List<Map<String, Object>>? steps,
    List<Object>? presets,
    Size size = const Size(700, 1200),
  }) async {
    SharedPreferences.setMockInitialValues({
      if (steps != null) stepsKey: jsonEncode(steps),
      if (presets != null) presetsKey: jsonEncode(presets),
    });
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: LineSonicPidPage()));
    await tester.pumpAndSettle();
  }

  /// The collapsed summaries, top to bottom.
  List<String> summaries(WidgetTester tester) => find
      .textContaining(RegExp(r'^KP '))
      .evaluate()
      .map((e) => (e.widget as Text).data!)
      .toList();

  Future<void> deleteStep(WidgetTester tester, int number) async {
    await tester.tap(find.byTooltip('More').at(number - 1));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
  }

  group('Delete step', () {
    testWidgets('Undo puts the same step back where it was', (tester) async {
      await openPage(tester, steps: [step('1.5'), step('2.5'), step('3.5')]);
      await deleteStep(tester, 2);

      expect(summaries(tester), hasLength(2));
      expect(find.text('Step 2 deleted.'), findsOneWidget);

      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();

      final now = summaries(tester);
      expect(now, hasLength(3));
      expect(now[1], startsWith('KP 2.5'));
      expect(tester.takeException(), isNull);
    });

    testWidgets('without Undo the step stays gone, cleanly', (tester) async {
      await openPage(tester, steps: [step('1.5'), step('2.5')]);
      await deleteStep(tester, 1);
      // The snack bar times out and the step's fields are let go.
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();

      expect(find.text('Undo'), findsNothing);
      expect(summaries(tester).single, startsWith('KP 2.5'));
      expect(tester.takeException(), isNull);

      // Leaving the page disposes the rest without errors.
      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
    });

    testWidgets('Back takes the Undo away with the page', (tester) async {
      SharedPreferences.setMockInitialValues({
        stepsKey: jsonEncode([step('1.5'), step('2.5')]),
      });
      tester.view.physicalSize = const Size(700, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.of(context).push<void>(
                  MaterialPageRoute<void>(
                    builder: (_) => const LineSonicPidPage(),
                  ),
                ),
                child: const Text('Open PID'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open PID'));
      await tester.pumpAndSettle();
      await deleteStep(tester, 1);
      expect(find.text('Undo'), findsOneWidget);

      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.text('Open PID'), findsOneWidget);
      expect(find.text('Undo'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Undo after Add step: step ids stay unique', (tester) async {
      await openPage(tester, steps: [step('1.5'), step('2.5')]);
      await deleteStep(tester, 2);
      await tester.ensureVisible(find.text('Add step'));
      await tester.pump();
      await tester.tap(find.text('Add step'));
      await tester.pump();
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();

      final ids = find
          .byWidgetPredicate((w) => w.key is ValueKey<int>)
          .evaluate()
          .map((e) => (e.widget.key! as ValueKey<int>).value)
          .toList();
      expect(ids, hasLength(3));
      expect(ids.toSet(), hasLength(3));
    });

    testWidgets('leaving while Undo shows is clean', (tester) async {
      await openPage(tester, steps: [step('1.5'), step('2.5')]);
      await deleteStep(tester, 1);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 6));
      expect(tester.takeException(), isNull);
    });
  });

  group('Presets ask first', () {
    final trackA = {
      'name': 'Track A',
      'steps': [step('9.5')],
    };

    Future<void> openPresets(WidgetTester tester) async {
      await tester.tap(find.text('Presets').first);
      await tester.pumpAndSettle();
    }

    testWidgets('Use asks; Cancel keeps the steps on screen', (tester) async {
      await openPage(tester, steps: [step('1.5')], presets: [trackA]);
      await openPresets(tester);
      await tester.tap(find.text('Use'));
      // Asked before Use spins, so nothing turns behind the question.
      await tester.pumpAndSettle();

      expect(find.text('Use "Track A"?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(summaries(tester).single, startsWith('KP 1.5'));
      // The Presets dialog stays open to pick another one.
      expect(find.text('Track A'), findsOneWidget);
      expect(find.text('Use'), findsOneWidget);
    });

    testWidgets('two quick taps on Use ask once', (tester) async {
      await openPage(tester, steps: [step('1.5')], presets: [trackA]);
      await openPresets(tester);
      // Both in the same frame, before the question's barrier is up.
      await tester.tap(find.text('Use'));
      await tester.tap(find.text('Use'));
      await tester.pumpAndSettle();
      expect(find.text('Use "Track A"?'), findsOneWidget);

      await tester.tap(find.text('Use').last);
      await tester.pumpAndSettle();
      expect(find.text('Use "Track A"?'), findsNothing);
      // The Presets dialog closed after Use, not a second question.
      expect(find.text('Track A'), findsNothing);
      expect(summaries(tester).single, startsWith('KP 9.5'));
    });

    testWidgets('the preset label notices changed steps, not folding', (
      tester,
    ) async {
      await openPage(tester, steps: [step('1.5')], presets: [trackA]);
      await openPresets(tester);
      await tester.tap(find.text('Use'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Use').last);
      await tester.pumpAndSettle();
      expect(find.text('Using "Track A"'), findsOneWidget);

      // Opening the card is not a change.
      await tester.tap(find.byTooltip('Show'));
      await tester.pumpAndSettle();
      expect(find.text('Using "Track A"'), findsOneWidget);

      // KP is the step's first field.
      final kp = find.byType(TextField).first;
      expect(tester.widget<TextField>(kp).controller!.text, '9.5');
      await tester.enterText(kp, '4');
      await tester.pump();
      expect(find.text('From "Track A", with changes'), findsOneWidget);

      // Back to the preset's value: in use again.
      await tester.enterText(kp, '9.5');
      await tester.pump();
      expect(find.text('Using "Track A"'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('Save here says why when saving is off', (tester) async {
      // Not text: reading the saved steps throws, so saving is off.
      SharedPreferences.setMockInitialValues({stepsKey: 42});
      tester.view.physicalSize = const Size(700, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const MaterialApp(home: LineSonicPidPage()));
      await tester.pumpAndSettle();
      await openPresets(tester);
      await tester.tap(find.text('Save').first);
      await tester.pumpAndSettle();

      expect(find.text('Name this preset'), findsNothing);
      expect(
        find.text('Saving is off. Your saved steps could not be opened.'),
        findsOneWidget,
      );
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(presetsKey), isNull);
    });

    testWidgets('Use replaces the steps once confirmed', (tester) async {
      await openPage(tester, steps: [step('1.5')], presets: [trackA]);
      await openPresets(tester);
      await tester.tap(find.text('Use'));
      // Asked before Use spins, so nothing turns behind the question.
      await tester.pumpAndSettle();
      await tester.tap(find.text('Use').last);
      await tester.pumpAndSettle();

      expect(summaries(tester).single, startsWith('KP 9.5'));
      expect(find.text('Using "Track A"'), findsOneWidget);
    });

    testWidgets('Use closes a pending Undo: the old step stays out', (
      tester,
    ) async {
      await openPage(
        tester,
        steps: [step('1.5'), step('2.5')],
        presets: [trackA],
      );
      await deleteStep(tester, 1);
      await openPresets(tester);
      await tester.tap(find.text('Use'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Use').last);
      await tester.pumpAndSettle();

      expect(find.text('Undo'), findsNothing);
      expect(summaries(tester).single, startsWith('KP 9.5'));
      expect(tester.takeException(), isNull);
    });

    testWidgets('Save here over a preset asks; Cancel keeps it', (
      tester,
    ) async {
      await openPage(tester, steps: [step('1.5')], presets: [trackA]);
      await openPresets(tester);
      await tester.tap(find.text('Save here'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save').last);
      await tester.pumpAndSettle();

      expect(find.text('Replace "Track A"?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      final prefs = await SharedPreferences.getInstance();
      final saved = jsonDecode(prefs.getString(presetsKey)!) as List;
      expect(jsonEncode(saved.first), contains('9.5'));
      expect(jsonEncode(saved.first), isNot(contains('1.5')));
    });

    testWidgets('Delete asks; Cancel keeps the preset', (tester) async {
      await openPage(tester, steps: [step('1.5')], presets: [trackA]);
      await openPresets(tester);
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();

      expect(find.text('Delete "Track A"?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Track A'), findsOneWidget);

      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete').last);
      await tester.pumpAndSettle();
      expect(find.text('Track A'), findsNothing);
    });
  });

  testWidgets('step cards stay inside the page gutter (no band)', (
    tester,
  ) async {
    await openPage(
      tester,
      steps: [step('1.5'), step('2.5')..['collapsed'] = false],
      size: const Size(411, 1400),
    );
    final cards = find.byType(CleanCard);
    expect(cards, findsWidgets);
    for (final element in cards.evaluate()) {
      final rect = tester.getRect(find.byWidget(element.widget));
      expect(rect.left, greaterThanOrEqualTo(20));
      expect(rect.right, lessThanOrEqualTo(411 - 20));
    }
    // Nothing painted with a fill wider than the cards: every Material
    // under the list is inside the gutter too.
    final list = find.byType(CustomScrollView);
    for (final element
        in find
            .descendant(of: list, matching: find.byType(Material))
            .evaluate()) {
      final material = element.widget as Material;
      if (material.type == MaterialType.transparency) continue;
      if (material.color == null || material.color!.a == 0) continue;
      final rect = tester.getRect(find.byWidget(material));
      expect(rect.left, greaterThanOrEqualTo(20), reason: '$material');
      expect(rect.right, lessThanOrEqualTo(411 - 20), reason: '$material');
    }
  });

  testWidgets('every control on the page has a 48 px target', (tester) async {
    for (final scale in [1.0, 2.0]) {
      SharedPreferences.setMockInitialValues({
        stepsKey: jsonEncode([step('1.5')..['collapsed'] = false]),
      });
      tester.view.physicalSize = const Size(411, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: const LineSonicPidPage(),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'x$scale');
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await tester.pumpWidget(const SizedBox());
    }
  });
}
