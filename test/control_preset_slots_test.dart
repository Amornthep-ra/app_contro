import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pb_controller/core/widgets/control_preset_slots.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('default preset name uses the slot number', () {
    expect(defaultControlPresetName(3), 'Layout 3');
  });

  test('preset names need a letter or number and no other symbols', () {
    expect(validateControlPresetName('Race 1'), isNull);
    expect(validateControlPresetName('  my_pad-2 '), isNull);
    expect(validateControlPresetName('   '), isNotNull);
    expect(validateControlPresetName('a/b'), isNotNull);
    expect(validateControlPresetName('--'), isNotNull);
  });

  test('reads the trimmed name of a saved preset', () {
    expect(readControlPresetName('{"name":"  Race  ","layout":{}}'), 'Race');
    expect(readControlPresetName('{"name":"  "}'), isNull);
    expect(readControlPresetName('{"layout":{}}'), isNull);
    expect(readControlPresetName('[1]'), isNull);
    expect(readControlPresetName('not json'), isNull);
    expect(readControlPresetName(''), isNull);
  });

  testWidgets('Delete asks first; Cancel keeps the layout', (tester) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('vibration'),
          (_) async => true,
        );
    SharedPreferences.setMockInitialValues({
      'test_preset_1': '{"name":"Race day","layout":{}}',
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showControlPresetSheet(
                context: context,
                presetKey: (slot) => 'test_preset_$slot',
                onSave: (_, __) async {},
                onLoad: (_) async {},
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('Race day'), findsOneWidget);

    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Delete this layout?'), findsOneWidget);
    expect(
      find.text('"Race day" will be deleted. You cannot get it back.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('test_preset_1'), isNotNull);
    expect(find.text('Race day'), findsOneWidget);

    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete').last);
    await tester.pumpAndSettle();
    expect(prefs.getString('test_preset_1'), isNull);
    expect(find.text('Race day'), findsNothing);
    expect(find.text('Empty'), findsNWidgets(5));
  });
}
