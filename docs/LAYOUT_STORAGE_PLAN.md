# Plan: one place that saves and loads pad layouts (2026-12-03)

> **Status: DONE** (owner approved D1–D3 as recommended, 2026-12-03); see `docs/UI_HANDOFF.md` section 27. Step 3 of the structure clean-up (`docs/UI_HANDOFF.md` section 25).

> **สรุปสั้น (ไทย):** โค้ดบันทึก/โหลด layout เขียนซ้ำในหน้า Gamepad และ Joystick รวมเป็นชุดเดียว · ข้อมูลที่ผู้ใช้บันทึกไว้ใช้ได้เหมือนเดิม · แก้บั๊กที่ตำแหน่งปุ่มหายเมื่อกด Lock หรือ Done ขณะนิ้วอีกข้างยังลากปุ่มอยู่

## 1. Findings

| # | Finding | Where |
|---|---|---|
| F1 | **Bug, confirmed on all three pads.** Drag a control and tap Lock or Done with another finger before letting go: the move is lost. Gamepad loses it when the editor closes. Joystick keeps it until the page is opened again. | `gamepad_page.dart` (the panel keeps its own copy during a drag), `joystick.dart` (saved only when a drag ends normally) |
| F2 | Load, save, reset and Saved layouts are written twice (about 200 lines in all), with the same JSON. | `_loadLayouts`, `_saveLayout`, `_saveActive`, `_resetLayouts`, `_savePreset`, `_loadPreset` and their Joystick twins |
| F3 | Opening Gamepad writes to storage even when nothing changed; Joystick does not. From reading: a saved layout the app cannot read is replaced with an empty one just by opening the page. | `gamepad_page.dart` `_loadLayouts` |
| F4 | The Saved layouts window reads and deletes stored data itself, next to `ControlPresetStore`, which already does the rest. | `control_preset_slots.dart` |
| F5 | `ControlPresetStore` (`core/ui`) imports a dialog only for the number of slots. | `control_preset_store.dart` |

This is a smaller job than step 2: expect little less code overall. The gain is the F1 fix and one tested place for users' saved data.

## 2. Decisions

| # | Question | Recommended | Other choice |
|---|---|---|---|
| D1 | F1: what happens to a drag cut off by Lock or Done | The control stays where it was dragged to, and that is saved | It goes back to where it was |
| D2 | F3: writing when Gamepad opens | Write only when the user changes something (as Joystick does). Old left / right half layouts of 8 buttons are still read, and are saved in the new form at the first change | Keep writing at every open |
| D3 | How far to go | Pad layouts and Saved layouts only | Also speed, last mode and LineSonic presets (these already have one owner each, so nothing to gain) |

## 3. Design

`PadLayoutStore` (`lib/core/storage/pad_layout_store.dart`), one per pad, made from that pad's existing keys:

- `load()` → the saved positions and controls, or nothing when there are none.
- `save(layout, ids)` and `clear()` (Reset).
- Saved layouts: load, save, delete and names, taken over from `ControlPresetStore`. The pad may add its own values (Gamepad: speed).

The pages keep their rules for which controls may be together (Joystick's one-axis sticks) and what happens after loading (Gamepad sends the speed). `PadLayoutEditor` still knows nothing about storage.

## 4. Steps (one commit each, tests and analyze green after each)

| Step | What |
|---|---|
| S0 | Tests that lock the exact keys and text stored today: first open, edit, hide / show, reset, undo, save / use / delete a Saved layout, old 8-button halves, unreadable data. |
| S1 | `PadLayoutStore`; both pages use it. Stored text identical to S0. |
| S2 | Saved layouts window uses it too; `ControlPresetStore` goes away. |
| S3 | D1: fix F1 on all pads, with a test for each pad and for both Lock and Done. |
| S4 | D2: no writing at open. |
| S5 | Handoff, fresh subagent review of the branch diff. |

## 5. Not changed

Every saved key (`gp4_*`, `gp8_*`, `joy_*`) and its format, so no user data is moved or converted. BLE packets, button IDs, joystick directions, telemetry text, default layouts and how anything looks.

## 6. Risks

- Users' saved layouts are the one thing that cannot be rebuilt: S0 comes first, and its stored texts are written by hand from today's format, not produced by the new code.
- 8 buttons keeps two lists of buttons (left and right) and Joystick one: the store takes a list of groups, so both keep their keys.
- Reset on Gamepad clears storage first and the pad after; S1 uses Joystick's order (pad first), which the user cannot see.
