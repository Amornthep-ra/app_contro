// The joystick restyle must not change what the robot gets: for a drag the
// stick reports (dx, dy) / (radius − knob radius), clamped to −1..1, with
// Y- up. Knob = 0.30 of the side. Checked on the old and the new look.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pb_controller/features/joystick/joystick/joystick_controller.dart';
import 'package:pb_controller/features/joystick/joystick/joystick_view.dart';

void main() {
  const drags = <Offset>[
    Offset(10, 0),
    Offset(0, -25),
    Offset(30, 40),
    Offset(-17, 8),
    Offset(200, 0),
    Offset(0, 300),
    Offset(-80, -80),
  ];

  for (final side in const [101.7, 136.8, 159.8, 200.0]) {
    for (final lock in JoystickAxisLock.values) {
      testWidgets('side $side, ${lock.name}: values follow the old maths', (
        tester,
      ) async {
        final reported = <Offset>[];
        await tester.pumpWidget(
          MaterialApp(
            home: Center(
              child: SizedBox.square(
                dimension: side,
                child: JoystickView(
                  controller: JoystickController(),
                  axisLock: lock,
                  onChanged: (x, y) => reported.add(Offset(x, y)),
                ),
              ),
            ),
          ),
        );
        final centre = tester.getCenter(find.byType(JoystickView));
        final maxDist = side / 2 - side * 0.30 / 2;
        for (final drag in drags) {
          final g = await tester.startGesture(centre);
          await g.moveTo(centre + drag);
          await tester.pump();
          var d = switch (lock) {
            JoystickAxisLock.yOnly => Offset(0, drag.dy),
            JoystickAxisLock.xOnly => Offset(drag.dx, 0),
            JoystickAxisLock.none => drag,
          };
          if (d.distance > maxDist) d = Offset.fromDirection(d.direction, maxDist);
          final want = Offset(
            lock == JoystickAxisLock.yOnly
                ? 0
                : (d.dx / maxDist).clamp(-1.0, 1.0),
            lock == JoystickAxisLock.xOnly
                ? 0
                : (d.dy / maxDist).clamp(-1.0, 1.0),
          );
          final got = reported.last;
          expect(got.dx, closeTo(want.dx, 1e-9), reason: 'x for $drag');
          expect(got.dy, closeTo(want.dy, 1e-9), reason: 'y for $drag');
          await g.up();
          await tester.pump(const Duration(milliseconds: 200));
          expect(reported.last, Offset.zero);
        }
      });
    }
  }
}
