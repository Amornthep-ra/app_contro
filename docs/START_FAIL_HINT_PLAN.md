# Plan: Start with no robot connected (follow-up to section 22)

Owner approved "ตามที่แนะนำ" on 2026-12-01 (S1–S3, and S4: Start stays tappable). Branch `start-fail-hint` from `main` @ `09e56d6`, one commit per step.

## Today (main @ `09e56d6`)
- Start with no robot connected (`BleConnectionCoordinator.acquireControlForStart`): when a last robot is known it reconnects to it by itself (spinner on Start, up to 8 s) and drives; with no last robot, or when that fails, `startControl` shows a red error card with `controlStartFailureMessage(state)`, 5 s, and nothing points at Bluetooth.
- A tap on the locked pad with no robot connected always says the Bluetooth wording and rings Bluetooth (section 22, H1), even when Start alone would reconnect to the last robot.
- "Connect your robot first. Tap Bluetooth at the top." is red (error) after Start but has the Bluetooth icon after a pad tap: the same words in two looks.

## Steps
| Step | What | Where |
|---|---|---|
| S1 + S2 | One rule for "does this message send the child to Bluetooth?" (`controlStartFailureNeedsBluetooth(state)`, next to `controlStartFailureMessage`): yes for "Connect your robot first…" and "The saved PIN does not work… Forget it in Bluetooth…"; no for Bluetooth off, permission, Location (fixed in the phone's settings) and the software update (fixed on the robot). When Start fails: yes → Bluetooth style card (Bluetooth icon, not red) and the Bluetooth badge rings; no → red error card as today, no ring. The locked-pad tap uses the same rule for its ring. | `ble_connection_coordinator.dart`, `control_page_mixin.dart` (`startControl`, `showStartFirstNotice`) |
| S3 | Locked-pad tap: a robot connected **or a last robot known** (`state.lastDeviceId` not empty) → "Tap Start to drive." and Start rings (Start connects to it). No last robot → the Bluetooth wording, Bluetooth rings when the rule says so. | `showStartFirstNotice` |
| S4 | Start stays tappable with no robot (no grey Start). Nothing to change. | — |

## Kept
BLE packets and the connect flow (`acquireControlForStart` untouched), the wording of every message, notice times (Start hint 2 s, the rest 3 / 5 s), the PIN prompt path, the ring and its timing.

## Tests
- `controlStartFailureNeedsBluetooth`: true for no failure reason and for the PIN cases; false for `mtu_too_small` and the three `scan_unavailable:*`.
- Start with no robot and `acquireControl` returning null: "Connect your robot first…" with the Bluetooth icon, the badge rings, Start does not. With `scan_unavailable:bluetoothOff`: red card, no ring.
- Locked tap with no robot but a last robot known: "Tap Start to drive." and Start rings; with neither: Bluetooth wording and Bluetooth rings.
- Renders 914×411 and 640×360 text ×2: Start failure with no robot, before / after.

## Risks
- `lastDeviceId` is loaded by `BleConnectionCoordinator.initialize()` (Home does it at launch). Before that it is null, which reads as "no last robot": the hint then points at Bluetooth, as today.
- A stale failure reason from an earlier Start stays in the state until the coordinator clears it; the rule reads the same state as the message, so words and ring always agree.
