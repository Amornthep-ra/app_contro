// The exact text each pad keeps on the phone. Users' layouts live in it, so
// these texts are written by hand and must not change
// (docs/LAYOUT_STORAGE_PLAN.md, S0). Editing steps are in
// pad_editor_parity_test.dart.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pb_controller/core/ble/ble_manager.dart';
import 'package:pb_controller/core/utils/orientation_utils.dart';
import 'package:pb_controller/core/widgets/gamepad_edit_shared.dart';
import 'package:pb_controller/features/gamepad/gamepad_page.dart';
import 'package:pb_controller/features/gamepad/gamepad_variant.dart';
import 'package:pb_controller/features/joystick/joystick/presentation/joystick.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/gamepad_finders.dart';

class _Pad {
  const _Pad({
    required this.page,
    required this.saved,
    required this.slot,
    required this.savedHere,
    required this.other,
    required this.afterUse,
  });

  final Widget Function() page;

  /// On the phone when the page opens.
  final Map<String, Object> saved;

  /// Key of Saved layouts slot 1, and its text after saving the pad as Race.
  final String slot;
  final String savedHere;

  /// A layout in slot 2, and what the phone keeps after Use.
  final String other;
  final Map<String, Object> afterUse;
}

final _pads = <String, _Pad>{
  '4 buttons': _Pad(
    page: () => const GamepadPage(variant: GamepadVariant.four),
    saved: {
      'control_drive_speed': 70,
      'control_turn_speed': 40,
      'gp4_active_all': '["F:forward","F:left"]',
      'gp4_layout_all':
          '{"F:forward":{"cx":0.25,"cy":0.5,"size":0.3},'
          '"F:left":{"cx":0.75,"cy":0.5,"size":0.25}}',
    },
    slot: 'gp4_preset_1',
    savedHere:
        '{"layout":{"F:forward":{"cx":0.25,"cy":0.5,"size":0.3},'
        '"F:left":{"cx":0.75,"cy":0.5,"size":0.25}},'
        '"active":["F:forward","F:left"],'
        '"speed":"Med","drive":70,"turn":40,"name":"Race"}',
    other:
        '{"layout":{"F:right":{"cx":0.5,"cy":0.5,"size":0.3}},'
        '"active":["F:right"],"speed":"Hi","drive":90,"turn":60,"name":"B"}',
    afterUse: {
      'control_drive_speed': 90,
      'control_turn_speed': 60,
      'gp4_active_all': '["F:right"]',
      'gp4_layout_all': '{"F:right":{"cx":0.5,"cy":0.5,"size":0.3}}',
    },
  ),
  '8 buttons': _Pad(
    page: () => const GamepadPage(variant: GamepadVariant.eight),
    saved: {
      'control_drive_speed': 70,
      'control_turn_speed': 40,
      'gp8_active_left': '["L:up"]',
      'gp8_active_right': '["R:circle"]',
      'gp8_layout_all':
          '{"L:up":{"cx":0.25,"cy":0.5,"size":0.3},'
          '"R:circle":{"cx":0.75,"cy":0.5,"size":0.25}}',
    },
    slot: 'gp8_preset_1',
    savedHere:
        '{"layout":{"L:up":{"cx":0.25,"cy":0.5,"size":0.3},'
        '"R:circle":{"cx":0.75,"cy":0.5,"size":0.25}},'
        '"leftActive":["L:up"],"rightActive":["R:circle"],'
        '"drive":70,"turn":40,"name":"Race"}',
    other:
        '{"layout":{"L:down":{"cx":0.5,"cy":0.5,"size":0.3}},'
        '"leftActive":["L:down"],"rightActive":[],'
        '"drive":90,"turn":60,"name":"B"}',
    afterUse: {
      'control_drive_speed': 90,
      'control_turn_speed': 60,
      'gp8_active_left': '["L:down"]',
      'gp8_active_right': '[]',
      'gp8_layout_all': '{"L:down":{"cx":0.5,"cy":0.5,"size":0.3}}',
    },
  ),
  'Joystick': _Pad(
    page: () => const JoystickPage(),
    saved: {
      'joy_dual_active': '["joy_left","btn_triangle"]',
      'joy_dual_layout':
          '{"joy_left":{"cx":0.25,"cy":0.5,"size":1.0},'
          '"btn_triangle":{"cx":0.75,"cy":0.5,"size":0.9}}',
    },
    slot: 'joy_preset_1',
    savedHere:
        '{"layout":{"joy_left":{"cx":0.25,"cy":0.5,"size":1.0},'
        '"btn_triangle":{"cx":0.75,"cy":0.5,"size":0.9}},'
        '"active":["joy_left","btn_triangle"],"name":"Race"}',
    other:
        '{"layout":{"joy_right":{"cx":0.5,"cy":0.5,"size":1.2}},'
        '"active":["joy_right"],"name":"B"}',
    afterUse: {
      'joy_dual_active': '["joy_right"]',
      'joy_dual_layout': '{"joy_right":{"cx":0.5,"cy":0.5,"size":1.2}}',
    },
  ),
};

void main() {
  test('Undo right after Reset: the pad saved last wins', () async {
    SharedPreferences.setMockInitialValues({});
    final store = GamepadVariantSpec.four.store;
    // The page has loaded by the time anyone can tap Reset.
    await store.load();
    final cleared = store.clear();
    final saved = store.save(const {}, ['F:left']);
    await Future.wait([cleared, saved]);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('gp4_active_all'), '["F:left"]');
    expect(prefs.getString('gp4_layout_all'), '{}');
  });

  Future<void> mount(
    WidgetTester tester,
    _Pad pad,
    Map<String, Object> saved,
  ) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('vibration'),
          (_) async => true,
        );
    SharedPreferences.setMockInitialValues(saved);
    OrientationUtils.resetForTesting();
    BleManager.instance.setTrafficMode(BleTrafficMode.textCommand);
    tester.view.physicalSize = const Size(914, 411);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: pad.page()));
    await tester.pumpAndSettle();
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 4));
  }

  Future<void> openSavedLayouts(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Saved layouts'));
    await tester.pumpAndSettle();
  }

  /// What the phone keeps for the pads (not the last mode).
  Future<Map<String, Object?>> stored() async {
    final prefs = await SharedPreferences.getInstance();
    return {
      for (final key in prefs.getKeys())
        if (!key.startsWith('last_')) key: prefs.get(key),
    };
  }

  for (final MapEntry(key: name, value: pad) in _pads.entries) {
    group(name, () {
      testWidgets('opening the page keeps what was saved', (tester) async {
        await mount(tester, pad, pad.saved);
        expect(await stored(), pad.saved);
        await close(tester);
      });

      testWidgets('opening the page never replaces what it cannot read', (
        tester,
      ) async {
        final unreadable = {
          for (final key in pad.saved.keys)
            if (!key.startsWith('control_')) key: 'not a layout',
        };
        await mount(tester, pad, unreadable);
        expect(await stored(), unreadable);
        await close(tester);
      });

      testWidgets('Saved layouts: Save, Use and Delete', (tester) async {
        final slot2 = pad.slot.replaceFirst('_1', '_2');
        await mount(tester, pad, {...pad.saved, slot2: pad.other});

        await openSavedLayouts(tester);
        await tester.tap(find.text('Save').first);
        // The name field's cursor blinks: step instead of settling.
        await tester.pump(const Duration(seconds: 1));
        await tester.enterText(find.byType(TextField), ' Race ');
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.text('Save').last);
        await tester.pump(const Duration(seconds: 1));
        await tester.pumpAndSettle();
        expect(await stored(), {
          ...pad.saved,
          pad.slot: pad.savedHere,
          slot2: pad.other,
        });

        await tester.tap(find.text('Use').last);
        await tester.pumpAndSettle();
        final afterUse = {...pad.afterUse, pad.slot: pad.savedHere};
        expect(await stored(), {...afterUse, slot2: pad.other});

        // Use closes the window; Settings is still open.
        await tester.tap(find.text('Saved layouts'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Delete').last);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Delete').last);
        await tester.pumpAndSettle();
        expect(await stored(), afterUse);
        await close(tester);
      });

      for (final cutOff in ['Lock', 'Done', 'leaving the page']) {
        testWidgets('a move cut off by $cutOff is kept', (tester) async {
          final controls = find.byType(GamepadEditSelectionVisual);
          Future<void> openEditor() async {
            await tester.tap(find.byTooltip('Settings'));
            await tester.pumpAndSettle();
            await tester.tap(find.text('Edit layout'));
            await tester.pumpAndSettle();
            await tester.pumpAndSettle();
          }

          await mount(tester, pad, pad.saved);
          await openEditor();
          final from = tester.getCenter(controls.first);
          await tester.tapAt(from);
          await tester.pumpAndSettle();
          final finger = await tester.startGesture(from, pointer: 5);
          await finger.moveBy(const Offset(40, 0));
          await finger.moveBy(const Offset(60, 20));
          await tester.pump();
          final moved = tester.getCenter(findSelectedVisual);
          expect((moved - from).distance, greaterThan(50));

          if (cutOff != 'leaving the page') {
            await tester.tap(find.byTooltip(cutOff), pointer: 6);
            await tester.pump();
            await finger.up();
            await tester.pumpAndSettle();
          }
          await close(tester);
          if (cutOff == 'leaving the page') await finger.up();

          // As after starting the app again.
          await mount(tester, pad, {
            for (final MapEntry(:key, :value) in (await stored()).entries)
              key: value!,
          });
          await openEditor();
          expect(
            (tester.getCenter(controls.first) - moved).distance,
            lessThan(.5),
          );
          await close(tester);
        });
      }
    });
  }
}
