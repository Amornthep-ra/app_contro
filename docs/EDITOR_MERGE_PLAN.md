# Plan: one layout editor for Gamepad and Joystick (2026-12-03)

> **Status: DONE** (owner approved D1–D3 as recommended, 2026-12-03); see `docs/UI_HANDOFF.md` section 26. Step 2 of the structure clean-up (`docs/UI_HANDOFF.md` section 25).

> **สรุปสั้น (ไทย):** ตอนนี้โค้ดลากปุ่มเขียนซ้ำ 3 ชุด (ปุ่ม Gamepad, จอย, ปุ่มบนหน้า Joystick) รวมเป็นชุดเดียว · รอบแรกหน้าตาและการทำงานเหมือนเดิม · แล้วค่อยปรับจุดที่แต่ละหน้าทำไม่เหมือนกัน · ไม่แตะ BLE และ layout ที่ผู้ใช้บันทึกไว้

## 1. Findings

| # | Finding | Where |
|---|---|---|
| F1 | Dragging is written three times (about 760 lines): `_EditableButton`, `_EditableJoystick`, `_EditableButtonItem`. Same select, drag, snap, edge and overlap steps with different numbers. | `gamepad_page.dart`, `joystick.dart` |
| F2 | Resize (− / +), free spot, fit to the pad, undo / redo, lock, reset and add / remove are written twice. A fix has to be made in both pages. | same |
| F3 | The toolbar, Buttons sheet, grid, tips, notices, undo history and overlap maths are already shared. | `core/widgets`, `core/ui` |
| F4 | The editors behave differently for the user (table below). | same |

| Behaviour | Gamepad 4 | Gamepad 8 | Joystick: sticks | Joystick: buttons |
|---|---|---|---|---|
| Pinch to resize | no | yes | yes | yes |
| Snaps to the pad's centre | within 5 px | within 5 px | within 1.8 % of the pad | within 5 px |
| Snaps in line with other buttons | no | no | no | yes |
| Warns before buttons touch | yes | no | no | no |
| Undo also undoes Lock | no | no | yes | yes |
| Edge margin (top / other sides) | 4 / 12 px | 4 / 12 px | 16 / 16 px | 16 / 16 px |

## 2. Decisions

| # | Question | Recommended | Other choice |
|---|---|---|---|
| D1 | How to merge | First with nothing visible changed (each page keeps its numbers in one rules object), then make behaviour the same in its own commit | Both at once (harder to find what broke) |
| D2 | What to make the same | Pinch to resize: all. Snap within 5 px to the centre and in line with other buttons: all. Early warning before touching: none (the overlap warning stays). Undo also undoes Lock: all. | Keep every difference |
| D3 | Edge margin | Keep as it is: changing it moves users' saved layouts | 12 px on every side |

## 3. Design

- `PadEditRules`: what differs per page (edge margins, size limits, drawn diameter, snapping, warnings, pinch).
- `EditablePadControl`: one draggable control (button or stick) instead of three.
- `PadLayoutEditor`: the layout being edited: select, move, resize, lock, add / remove, undo / redo, fit to the pad. No BLE and no storage inside.
- The pages keep what is really theirs: what they send, default layouts, which controls exist, the one-axis joystick swap, and their saved keys.

## 4. Steps (one commit each, tests and analyze green after each)

| Step | What |
|---|---|
| E0 | Tests that lock today's editor on all three pads: drag, snap, pinch, − / +, edge, overlap, lock, undo / redo, delete, reset, and the exact saved text. Before-renders at 914×411, 800×360, 640×360. |
| E1 | `EditablePadControl` + `PadEditRules` replace the three draggable widgets. |
| E2 | Fit, free spot and resize move to `PadLayoutEditor`. |
| E3 | Select, lock, add / remove and undo / redo move to `PadLayoutEditor`. |
| E4 | D2: the same behaviour on all pads, with its tests changed on purpose. |
| E5 | Handoff, fresh subagent review of the branch diff. |

After E1–E3 renders must match E0 pixel for pixel.

## 5. Not changed

BLE packets, button IDs, joystick directions, telemetry text, `gp4_*` / `gp8_*` / `joy_*` saved keys and their format, default layouts, and everything outside the editor. Moving storage to one shared place is step 3, with its own plan.

## 6. Risks

- Two fingers dragging two controls: Joystick counts drags, Gamepad keeps one flag. E0 locks both before E3.
- Entering the Joystick editor must still stop the robot and reset the sticks; that stays in the page.
- The pages mix LF and CRLF: keep each file's endings.
