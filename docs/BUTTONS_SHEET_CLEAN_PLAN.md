# Plan: the Buttons sheet in the clean style (and the end of Lavender Glass)

Owner approved "ตามที่แนะนำ" on 2026-12-02 (D1–D4 as recommended). Branch `buttons-sheet-clean` from `main` @ `ddd77cf`, one commit per step.

The Buttons sheet opens from Edit layout (the "Buttons" tool) on Gamepad 4 / 8 buttons and Joystick: tap a control to put it on the pad or take it off; Done or a tap outside closes it. Code: `lib/core/widgets/gamepad_controls_sheet.dart` (`showGamepadControlsSheet`, shared by `gamepad_page.dart` and `joystick.dart`).

Renders (not committed): `build/buttons_sheet/before/` (Gamepad 8 buttons and Joystick groups; 914×411, 640×360, 411×914; text ×1 and ×2; `report.txt`) and `build/buttons_sheet/mock/` (proposed look).

## Findings (main @ `ddd77cf`)
| # | Finding | Numbers |
|---|---|---|
| F1 | The last Lavender Glass screen: lilac glass gradient with a backdrop blur (`CatGlassModalSurface`), violet grab handle, violet tint and border on the tiles that are on the pad, violet ✓ / ⊕ icons, violet joystick icons in a violet well, a violet "Done" pill, the Kanit title font, a 28 % ink barrier. Every other sheet and dialog is white with ink. | 5 Lavender colours on one sheet. |
| F2 | On / off is shown only by a violet tint and a 24 px ✓ or ⊕. "⊕" reads as "add one more", and the tint is faint. | Tint `violet` 10 % on white. |
| F3 | Mixed symbols: pad buttons are the ink keys (section 21), the joystick choices are violet icons. | — |
| F4 | Little room on short screens. The 2-line hint at text ×2 pushes the list down. | 914×411 ×1: ~2.5 rows (6 tiles); 640×360 ×1: 3 rows; 640×360 ×2: 2 tiles; 411×914 ×2: the hint is 2 lines. |
| F5 | Nothing else uses Lavender any more: `lavender_glass.dart` (622 lines) and `cat_glass_popup.dart` are used only by this sheet; `control_background.dart` only reads `LavenderPalette.canvas` (the same `#F6F7F9` as `CleanPalette.canvas`). Tests read `LavenderPalette` in 3 places (`widget_test.dart`, `control_chrome_test.dart`, `gamepad_controls_sheet_test.dart`, which also finds `GlassActionButton`). | After this both files can go. |
| F6 | Unused art in the app: 18 PNGs that no code shows any more, about 14 MB in the APK: `assets/icons/AppBar/` control_start, control_stop, control_speed, control_speed_low / medium / high, speed_panel_dash_bg, speed_panel_plus_bg, speed_slider_thumb, speed_value_cat (10 files, ~7.7 MB); `assets/icons/settings/` 4_btn, 8_btn, edit_layout, joystick, save_layout (5 files, ~6.2 MB); `assets/icons/control_mode_gamepad_4 / _8 / _guide.png` (3 files, 0.2 MB). Their `AppAssets` names are unused too. Still used, kept: `Back.png`, `Settings.png`, `control_ble.png`, `control_cmd.png`, `HomeUnified/`. | ~14 MB |
| F7 | The Kanit font (2 files bundled, 342 KB; 4 files in the repo, 695 KB) is used only by `lavender_glass.dart` and loaded by the tutorial screenshot test. | 342 KB in the APK |

## Proposed look (mock: `build/buttons_sheet/mock/`)
- White sheet with a hairline (`CleanPalette.surface`, radius 24), grey grab handle, ink 32 % barrier, like the BLE sheet and Saved layouts. Same height rule as today (85 % of a landscape screen, 60 % portrait), so the same number of rows shows.
- Header: "Buttons" (`CleanText.title`), the hint "Tap to show or hide one. Undo brings it back.", and an ink "✓ Done" pill (48 px). On a short screen (< 480 px tall, a phone held sideways) the hint and the header icon are left out, as in Saved layouts, so the list keeps its room.
- Group titles as `CleanSectionLabel` ("LEFT PAD", "JOYSTICKS").
- Tiles (56 px, 1 or 2 columns as today): on the pad = white, 1.5 px ink border, the key in full colour and an ink "On pad" pill; hidden = grey canvas fill, the key faded, grey text and a grey "Hidden" pill. Joystick choices get the same grey icon well as the rest of the app (`CleanIconWell`), ink icon.
- Unchanged: which controls are listed, their ids and names, tap = show / hide at once, Undo in the editor, Done / tap outside closes, two columns from 440 px (× text scale), screen-reader words ("Up, on the pad" / "Up, hidden").

## Steps (one commit each)
| Step | What |
|---|---|
| B0 | This plan. |
| B1 | The sheet in the clean style (F1–F4); tests updated (Done is a `CleanPrimaryButton`; "On pad" / "Hidden"; short-screen header). |
| B2 | `control_background.dart` reads `CleanPalette.canvas`; tests read `CleanPalette`; delete `lavender_glass.dart` and `cat_glass_popup.dart` (F5). |
| B3 | Delete the unused PNGs and their `AppAssets` names (F6, D3). |
| B4 | Remove the Kanit font from `pubspec.yaml`, the repo and the tutorial test (F7, D4). |
| B5 | Handoff section 24. |

## Decisions for the owner (recommended first)
| # | Question | Recommended | Other |
|---|---|---|---|
| D1 | How a tile shows on / off | Words: an ink "On pad" pill, or a grey "Hidden" pill with the tile faded | Keep the ✓ / ⊕ icons, in ink |
| D2 | Short landscape screens | Leave out the hint and header icon below 480 px tall (as Saved layouts) | Always show the hint |
| D3 | The 18 unused PNGs (~14 MB) | Delete them with their `AppAssets` names | Keep them for now |
| D4 | The Kanit font | Remove it (nothing on screen uses it after B2) | Keep it in the app |

## Kept (owner rule 1)
No BLE, button id, name, symbol or layout change: the sheet only calls the editor's existing show / hide (`onToggle`), as today. `ControlBackground` keeps the same colour value.

## Tests
- `gamepad_controls_sheet_test.dart`: a tap applies at once and updates "On pad" / "Hidden"; Done and a tap outside close; Done on screen while the list scrolls at 640×360; tiles ≥ 48 px, 2 columns at 914×411 and 1 at 411×914; no overflow at text ×2 on 640×360 and 411×914; the hint is left out below 480 px tall.
- Existing editor tests that open the sheet keep passing (4 BTN, 8 BTN, Joystick).
- `flutter build` is not run here; the asset removal is checked by `flutter test` (every `AppAssets` name still in use loads) and a grep for each deleted path.
- Before / after renders.
