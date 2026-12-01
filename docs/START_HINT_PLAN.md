# Plan: the "Tap Start to drive" hint (4 BTN / 8 BTN / Joystick)

Owner approved "ตามที่แนะนำ" on 2026-12-01 (D1 all of H1–H4, D2 2 s, D3 two expanding rings, D4 point at Bluetooth when no robot is connected). Branch `start-hint` from `main` @ `7c029dc`, one commit per step.

## Today (main @ `7c029dc`)
- A tap on a locked pad (before Start, or while suspended) calls `ControlPageMixin.showStartFirstNotice`: a white card under the toolbar, "Tap Start to drive.", 3 s + 0.2 s slide in and out (`gamepadNoticeDuration`, `showGamepadTopNotice`).
- Each new tap removes the card and slides a new one in, so tapping again and again makes it flicker and stay up.
- With no robot connected it still says "Tap Start to drive."; Start then fails with "Connect your robot first. Tap Bluetooth at the top." The child reads two messages before learning what to do.
- The card is in the middle of the screen; Start and Bluetooth are in the toolbar corners. Nothing on the button itself shows where to tap.
- A locked tap gives no touch feedback.

## Steps
| Step | What | Where |
|---|---|---|
| H1 | The hint follows the connection. Connected: "Tap Start to drive." (info) and Start is the target. Not connected: `controlStartFailureMessage(state)` ("Connect your robot first. Tap Bluetooth at the top.", or the Bluetooth off / permission / Location wording) with the Bluetooth style, and the Bluetooth badge is the target. | `control_page_mixin.dart` `showStartFirstNotice` |
| H2 | `ControlAttentionRing`: wraps a toolbar control; on a signal it draws two rings that grow out of the control and fade, ~1 s in all, then nothing. Green for Start, accent blue for Bluetooth. With animations off: a 3 px ring held for 1 s. Never takes touches, not drawn while idle. The mixin owns one signal per target. | new `lib/core/widgets/control_attention_ring.dart`; `buildToolbarStartStop`; the badge on both pages |
| H3 | "Tap Start to drive." stays 2 s (other notices keep 3 / 5 s; the longer Bluetooth wording keeps its 5 s so it can be read to the end, decided while building). Showing the same message again while it is up does not slide a new card in: the card stays and its time starts again, and the target rings again. Start and the Bluetooth badge close the card at once. | `gamepad_appbar_controls.dart` (`showGamepadTopNotice` reuses the card, `hideGamepadTopNotice`), `startControl`, badge `_openSheet` |
| H4 | A locked tap gives one light haptic (`HapticFeedback.lightImpact`). | `showStartFirstNotice` |

## Kept
BLE packets, button IDs, telemetry, Start / Stop behaviour and wording, the locked look, every other notice and its time, LineSonic (it only gets the no-op "close the card" in the shared badge).

## Tests
- Not connected: a locked tap shows the Bluetooth message and rings the badge, not Start; connected (fake coordinator state): "Tap Start to drive." and Start rings.
- Three taps in a row leave one card, no new slide-in, and it is gone 2 s after the last tap.
- Tapping Start or the badge removes the card.
- Ring: drawn only during the ~1 s after a signal; animations off gives the still ring; ignores touches; no layout change of the toolbar (same rects before and after).
- Haptic call recorded on a locked tap.
- Renders 914×411 and 640×360, text ×1 / ×2: card + ring at the ring's widest frame, before / after.

## Risks
- The ring draws outside the control's box: check the toolbar does not clip it (Back / Settings / pills stay untouched) and it does not cover the notice card.
- `isConnected` may be true while the PIN is still needed; Start handles that (PIN dialog), so the hint still points at Start.
