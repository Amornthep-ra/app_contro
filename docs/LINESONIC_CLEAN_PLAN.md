# Plan: LineSonic pages in the clean style

Owner approved "ตามที่แนะนำ" on 2026-12-02 (D1–D8 as recommended). Branch `linesonic-clean` from `main` @ `1955cd6`, one commit per step.

Renders (not committed): `build/linesonic/before/` (today: menu, PID new, PID with 3 steps, Sensor empty / with values; 914×411, 640×360, 411×914, a tall 411×2600; text ×1 and ×2; `report.txt` lists overflows and small targets) and `build/linesonic/mock/` (proposed look: menu, PID, Sensor at 411×914, 914×411, tall, text ×2).

## Findings (main @ `1955cd6`)
| # | Finding | Numbers |
|---|---|---|
| F1 | Three different Back buttons, title centred (clean pages: round Back, title left). | Menu: cat PNG `Back.png` (1.1 MB). PID / Sensor: plain chevron, 56×44. |
| F2 | Mixed colours. The background is already plain (`PortraitBackground` = canvas, no artwork), but the menu cards are Lavender glass (cyan / mint gradients, glow shadows, `deepPlum` ink) and PID / Sensor use the Material purple scheme (purple chips, segments, switches, FAB) plus their own blue `#2563EB` Send, green `#16A34A` PD, teal SW1, red Reset. | 4 palettes on 3 pages. |
| F3 | PID step cards paint a band across the screen: the step colour fills edge to edge behind each card (fix `388ea4a`). | Visible on every step in `pid_steps_full411_x1.png`. |
| F4 | Targets under 48 px. | Per step: Duplicate / Delete / Move up / Move down 40×40 (4 per step). Save / Load preset 40×40. Speed chips 37×28 at ×1. Segments 32 high. Switches drawn at 65 % (~34×20). Sensor "Read (force)" 38 high. Back 44 high. |
| F5 | Very small text. | Segment labels 10 sp, chip labels 10 sp, field labels 11 sp, step chip 11 sp, KP / KD / Speed pills 11 sp. |
| F6 | The "Add Step" button floats over the fields in landscape. | 914×411: covers the Milliseconds field and the segments' right end. 640×360 ×2: ~190×66 px of a 360 px screen, over the Speed chips. |
| F7 | Send All / Send PD+Speed sit after the last step: off screen while tuning. | 3 steps at 411×914: Send All at y ≈ 1160, the screen ends at 914. Every "change KP → send" needs a scroll down and back. |
| F8 | Overflow at text ×2. | PID step header: "RenderFlex overflowed by 34 px" (411 wide, ×2). |
| F9 | Bluetooth badge text at ×2 shrinks to ~7 px on the menu and PID (compact metrics). | `menu_411x914_x2.png`. |
| F10 | No way back from mistakes (fix `3727f6c`). | Delete step: gone at once, no Undo. Load preset replaces every step without asking; Save over a full preset and Delete preset do not ask. |
| F11 | `492d29d` (Save preset field disposed too early) is **already on `main`** (`736d2b8`: `_PresetNameDialog` owns its controller). | Only restyled here; a test is added if none covers it. |
| F12 | Computer words and code names on screen. | "Mission Timeline", "Tune motion PID over BLE", "Read sensor values from board", "Continue PD after condition", "Line Count / Target", "Auto Interval (ms)", "Read (force)", "TX/RX logs appear…", "BLE not connected", "BLE is busy in control mode", "Command not sent: notConnected" (an enum name). |
| F13 | Hidden toggle: tapping the selected Mode segment hides / shows the step's options; only a 16 px chevron hints at it. | — |
| F14 | Landscape stretches everything. | 914 wide: fields 280 px each, cards 882 px. Other clean pages cap content at 560. |
| F15 | Sensor: values are small grey pills, the scale note is 31 words, Read Now / Auto / interval look like three different kinds of control. | — |
| F16 | Lavender helpers. LineSonic does **not** import `lavender_glass.dart` or `cat_glass_popup.dart` directly; it uses `portrait_background.dart` (LavenderPalette.canvas) and `cat_back_button.dart`. Both helpers are still used by the Buttons sheet (`gamepad_controls_sheet.dart`) and `control_background.dart`, so **they cannot be deleted in this work**. | Deletable after: `portrait_background.dart`, `cat_back_button.dart`, `assets/icons/HomeUnified/LineSonic-*.png` (2 files, 28 KB). `assets/Back.png` stays (control toolbar code still points at it). |

## Proposed look (mock: `build/linesonic/mock/`)
- **All three pages**: `cleanAppBar` (round Back, title left, the Bluetooth badge right), canvas background, content centred at 560 max, `CleanSectionLabel`s, white `CleanCard`s, ink primary / white secondary pills, `cleanSnackBar`.
- **Menu**: "TOOLS" + two `CleanNavRow`s like Home: PID Tuning ("Set how the robot follows the line", tune icon), Read Sensor ("See what each line sensor sees", sensors icon).
- **PID**: "PRESET" card with the current preset name → Presets sheet. "STEPS 3 of 20". Each step a white card (fixes F3): a step chip coloured by how it ends (Time = accent blue, CheckSum = warning amber, not set = grey), ↑ ↓ ⋯ and show / hide, all 48 px. Inside: KP / KD / Speed fields (48 high, label above, 17 sp numbers), Speed chips 0–100 (44×40), 48-high segments (Line color, Step ends after, Go straight on), full-size switches. Collapsed: "KP 0.8 · KD 5 · Speed 80". Then "Add step" (in the list, no floating button), "BOARD": SW1 and Reset board. A bar fixed at the bottom: "Send PD + speed" and "Send all".
- **Sensor**: one card with Read now (primary), Auto on / off, "Auto reads every 0.1 s / 0.2 s / 0.5 s / 1 s" segments. "LIGHT (0–100)" (or "RAW" when no SUM came) + "SUM 427", one tile per sensor with a big number and a level bar (bar only on the 0–100 scale), one short line on what CheckSum uses. "LOG" card, with "Read last reply" (today's Read (force)) beside the label.

## Steps (one commit each)
| Step | What |
|---|---|
| L0 | This plan. |
| L1 | Menu clean (F1, F2, F12). |
| L2 | Sensor clean (F1, F2, F4, F12, F15). |
| L3 | PID frame: app bar, preset card + Presets sheet, steps in white cards (F3 / `388ea4a`), Add step in the list, Board section, fixed send bar, 560 max (F6, F7, F14). |
| L4 | PID step card: fields, chips, segments, switches, 48 px actions, header wraps at ×2 (F4, F5, F8, F13). |
| L5 | Undo after Delete step, confirm Load / Save over / Delete preset with `showCleanConfirmDialog` (F10 / `3727f6c`); the Save preset dialog in the clean style (F11 / `492d29d` kept). |
| L6 | Plain messages (F12): e.g. "Connect your robot first. Tap Bluetooth at the top.", "Bluetooth is busy. Close the drive page first.", "Could not send. Try again.", "Sent all steps.", "Sent PD and speed." |
| L7 | Delete `portrait_background.dart`, `cat_back_button.dart`, the 2 LineSonic PNGs; handoff section 23. |

## Decisions for the owner (recommended first)
| # | Question | Recommended | Other |
|---|---|---|---|
| D1 | Where Send all / Send PD + speed go | Fixed bar at the bottom (64 px), always visible | At the end of the list as today |
| D2 | Presets | One "Presets" sheet with 10 rows, each with Load / Save here / Delete (like Saved layouts) | Keep "pick a slot" + Save / Load icons |
| D3 | Step actions | ↑ ↓ visible, Duplicate and Delete in a ⋯ menu | All four as icons (4 × 48 px) |
| D4 | Tuning words | Keep KP, KD, CheckSum, SUM, SW1 (the names in the LineSonic library and its lessons); plain words for the rest | Replace them too |
| D5 | Speed chips 0–100 | Keep, bigger (44×40) | Remove, field only |
| D6 | Reset board | No question asked (it only restarts the board; saved steps stay) | Ask first |
| D7 | Step options | Shown whenever "Step ends after" is set; the card's show / hide hides the whole step. The saved `showOptions` flag is read and kept for old data | Keep tapping the selected segment to hide them |
| D8 | Auto interval | Segments "0.1 s / 0.2 s / 0.5 s / 1 s" (same 100 / 200 / 500 / 1000 ms timer) | Keep the ms dropdown |

## Kept (owner rule 1)
`linesonic_protocol.dart` is not touched. Every command (`SEQ=`, `SEQPD=`, `SW1=1`, `RESET=1`, `SENS=1`), its fields and number format, the step checks (max 20 steps, limits), send cooldowns (3 s / 1 s / 200 ms gap), the traffic-mode claim, the saved keys `linesonic_steps_v2` / `linesonic_presets_v1` and their JSON (old data still loads), Auto's stop rules and lifecycle pause.

## Tests
- Existing LineSonic tests keep passing (`linesonic_pid_send_test`, `_prefs_test`, `_overlay_test`, `linesonic_protocol_test`, `linesonic_sensor_auto_test`, `_scale_test`).
- New: the exact `SEQ=` / `SEQPD=` text for a fixed set of steps is the same before and after (run on `main` first); 48 px targets and no overflow on all three pages at 411×914, 914×411, 640×360, text ×1 / ×2; step cards do not paint outside their border; Undo puts the same step back; Load / Save over / Delete preset ask, Cancel changes nothing; the send bar is on screen with 3 steps.
- Before / after renders for each step.

## Risks
- The PID page is 1 845 lines; L3 / L4 move a lot of build code. Logic (load / save / send) stays in place; only `build` and small widgets change.
- The fixed send bar takes 64 px; at 640×360 the list keeps ~250 px.
