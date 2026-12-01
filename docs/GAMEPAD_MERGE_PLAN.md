# Plan — merge 4 BTN and 8 BTN into one "Gamepad" mode (2026-12-01)

> **Status: done** (P0–P4 on branch `gamepad-merge`, see `docs/UI_HANDOFF.md` section 15). P3 needed no code: the existing mode switch already does D4.

> **สรุปสั้น (ไทย):** รวมหน้า 4 BTN กับ 8 BTN เป็นหน้า `GamepadPage` เดียว มีแบบ "4 buttons" / "8 buttons" เลือกใน Settings
> เจ้าของอนุมัติ "ตามที่แนะนำ" ทั้ง D1–D5: แต่ละแบบเก็บ layout + Saved layouts ของตัวเอง · สลับใน Settings เท่านั้น · ข้อความ CMD คงเดิมของแต่ละแบบ · สลับแล้วหยุดขับ (กด Start ใหม่) · รูปใน Settings ใช้แมวของ 8 BTN ไปก่อน
> ไม่เปลี่ยน packet, button ID, ปุ่มความเร็ว 9/10/11, ข้อความ CMD/DRV/TRN (กฎ Arduino) และ **ไม่ต้องย้ายข้อมูลผู้ใช้** (key เดิมทั้งหมด)
> ทำ 5 เฟส (P0–P4) commit ละเรื่อง test ผ่านทุก commit · P0 เขียน test ล็อกพฤติกรรมเดิมก่อนแตะโค้ด

---

## 1. Why it is safe (review findings)

| Item | 4 BTN (`gamepad_4_button_page.dart`, 1948 lines) | 8 BTN (`gamepad_mode_edit.dart`, 1984 lines) |
|---|---|---|
| Packet | `JoystickPacket(lx: drive, rx: turn)` + buttons 1–4 + level 9/10/11 | same + buttons 5–8 (△ ✕ □ ○) |
| Command letters | F B L R | F B L R + T X S C |
| Layout IDs | `F:forward` `F:backward` `F:left` `F:right` | `L:up` … `L:right`, `R:triangle` … `R:circle` |
| Default layout | ↑↓ column left, ←→ row right | D-pad at 20 % width, face buttons at 80 % |
| Prefs | `gp4_layout_all`, `gp4_active_all` | `gp8_layout_all`, `gp8_active_left/right` (+ legacy `gp8_layout_left/right`) |
| Saved layouts | `ControlPresetStore('gp4')`: layout, active, speed, drive, turn | `ControlPresetStore('gp8')`: layout, left/right active, drive, turn |
| CMD chip | `CMD = n \| Med = 2` | `CMD = n \| DRV = x% \| TRN = y%` |
| Owner name (logs) | `gamepad_4` | `gamepad_8` |
| Presses at once | no limit | at most 2 (`_applyPressLimit`; a third finger is ignored with a click) — found in P0 |

- The packet has no mode field: a robot cannot tell 4 BTN from 8 BTN. 4 BTN is 8 BTN without buttons 5–8. Keeping the IDs keeps the Arduino library working.
- Most of the two files are the same code written twice (send loop, toolbar, Speed panel, editor, undo/redo, presets, Buttons sheet, `_EditablePadPanel`, `_EditableButton`).

## 2. Decisions (approved "ตามที่แนะนำ")

| # | Decision | How it is built |
|---|---|---|
| D1 | Each variant keeps its own layout and Saved layouts | Variant config carries its own prefs keys and `ControlPresetStore` prefix (`gp4` / `gp8`), unchanged. Nothing is migrated; a user's arrangements stay. |
| D2 | Switch 4 / 8 only in Settings | Settings "Control mode": **Gamepad** and **Joystick** tiles; under Gamepad a `[4 buttons \| 8 buttons]` segmented control. The play toolbar does not change. |
| D3 | Keep each variant's CMD text | Variant config holds the telemetry builder and the measured sample string (`CMD = 255 \| Med = 2` / `CMD = 255 \| DRV = 100% \| TRN = 100%`), so 4 buttons still fits one row at 640×360. |
| D4 | Switching stops driving | Reuse `ControlPageMixin.switchToControlMode`: it already sets `controlStarted = false`, releases inputs, hands the BLE owner over and replaces the page. Start is needed again. |
| D5 | Settings art | Gamepad tile uses `AppAssets.settingsModeEightButton` until the Settings page moves to the clean style. |

Internal names stay: `ControlMode.fourButton` / `eightButton` / `joystick`, the saved `last_control_mode` values (`four_button` / `eight_button`), the routes `/gamepad-4-button` / `/gamepad-8-button` and the mode-switch log sources. So **no preference migration** and BLE hand-off is unchanged. Users see "Gamepad · 4 buttons" / "Gamepad · 8 buttons".

## 3. Phases (one commit per step, `flutter test` + `flutter analyze` green after each)

### P0 — Lock current behaviour (tests only, before touching code)
New `test/gamepad_variant_parity_test.dart`, run on today's two pages through the `sendControlPacket` seam:
1. Packets: every single button, ↑+←, ↑+↓ cancel, each face button, Lo/Med/Hi and a custom Drive/Turn → exact `(lx, rx, buttons)`.
2. CMD chip text for the same presses.
3. Default layout rects (button centres and sizes) at 800×360, 914×411, 640×360.
4. Prefs keys written after load, edit and Saved layout save (`gp4_*` / `gp8_*`, `gp4_preset_n` / `gp8_preset_n` payload keys).
5. Old saved data loads the same: 4 BTN preset with only `speed`, 8 BTN legacy `gp8_layout_left/right`.
Plus before-renders (temporary harness, not committed) of both pages, play and editor, at the three sizes.

### P1 — One page, two variants (refactor, nothing visible changes)
- New `lib/features/gamepad/gamepad_page.dart` (LF): `GamepadPage({required GamepadVariant variant, …same params as today})`, built from the 8 BTN page (the superset).
- New `lib/features/gamepad/gamepad_variant.dart`: `GamepadVariant { four, eight }` and `GamepadVariantSpec`:
  - `controlMode`, `ownerName`, button groups (4: "Arrows" `F:*`; 8: "Left pad" `L:*`, "Right pad" `R:*`), id → (label, command letter, BLE button, `BtnCfg`),
  - `defaultLayout(size, ids)` (the two existing functions, moved as they are),
  - active-set storage per group (4: one key `gp4_active_all`; 8: `gp8_active_left` / `gp8_active_right`), layout key, legacy loader (8 only),
  - preset prefix + payload encode/decode (4 writes `active`, `speed`, `drive`, `turn`; 8 writes left/right active, `drive`, `turn`),
  - `telemetry(cmdByte, speed)` and `telemetrySample`,
  - `maxPresses` (4: none; 8: 2), kept as today.
- Steps: **P1a** `GamepadModeEdit` becomes a thin wrapper `GamepadPage(variant: eight)`; **P1b** `Gamepad4ButtonPage` becomes `GamepadPage(variant: four)`. P0 tests and all existing tests must pass unchanged after each step; renders compared with P0 (same pixels, or explained).
- Removes ~1,500 duplicated lines. Arduino-facing constants are not touched.

### P2 — Settings shows Gamepad + Joystick
- `control_mode_settings_page.dart`: Control mode section = Gamepad tile (8 BTN art) + Joystick tile; when Gamepad is selected, a 48 px `[4 buttons | 8 buttons]` segmented row under it (Lavender for now, like the rest of Settings).
- Selecting returns `ControlModeSettingsResult(fourButton | eightButton, open:)` as today, so Edit layout / Saved layouts act on the chosen variant (existing flow).
- `controlModeName`: "Gamepad · 4 buttons" / "Gamepad · 8 buttons" / "Joystick" (Layout section title "Layout · Gamepad · 4 buttons").
- Tests: Settings at 411×914, 914×411, text scale 2 (no overflow, 48 px targets); picking 4 ↔ 8 then Edit layout opens that variant's editor (`control_mode_switch_test.dart`).

### P3 — Switching variants
- 4 ↔ 8 goes through `switchToControlMode` (route replace to the other `GamepadPage`); driving stops, the robot link stays (D4).
- Tests: switching while started → stopped, owner handed over, no packet with the old variant's buttons after the switch; each variant reopens with its own layout and Saved layouts.

### P4 — Clean-up and notes
- Routes and Home build `GamepadPage(variant: …)`; delete the wrappers and the two old files; tests import `GamepadPage`.
- Update `docs/UI_HANDOFF.md` (new section 15) and the device checklist items for Gamepad.

## 4. Risks and checks
- **Hidden 4 / 8 differences** (button scaling `_S` / `_scaleForPanel`, resize rules, editor image fit, free-spot placement). P0 tests + pixel renders before/after P1; any difference is listed and fixed or approved.
- **Line endings**: the old pages, Settings and `control_mode.dart` are CRLF; new files LF. Stage with the handoff's rule and check `git diff --cached --stat`.
- **PR #2 leftovers** (spacing `4b8276d`, editor commits) touch the same two pages. Doing this merge first means porting them once into `gamepad_page.dart` instead of twice.
- Owner device test after P3: switch 4 ↔ 8 in Settings while connected, both layouts kept, Start needed again, CMD text per variant, 800×360 phone.

## 5. Out of scope
Joystick page, LineSonic, the Settings page and Buttons sheet clean restyle, the layout editor toolbar, any change to packets, IDs or telemetry text.
