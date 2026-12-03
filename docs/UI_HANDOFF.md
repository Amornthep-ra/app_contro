# UI Handoff — PB Controller (updated 2026-12-02, clean style on main: Home, BLE, PIN, control toolbar, notices, Speed panel, Gamepad mode, Settings, Edit layout, Saved layouts, pad with no room, LineSonic, Buttons sheet; Lavender Glass removed)

> **สรุปสั้น (ไทย) — ประวัติช่วง PR #2 (ธีม Lavender ที่ตอนนี้กำลังเปลี่ยนเป็น clean):** ปรับ UI ทั้งแอปเป็นธีม "Lavender Glass" แล้ว 5 ส่วน คือ Splash, หน้า Home, หน้า BLE Connection, หน้า Controller (4 BTN / 8 BTN / Joystick) และ **BLE status sheet** (แผ่นที่เปิดจากปุ่ม Bluetooth บน toolbar)
> รอบก่อน: แผงความเร็ว 4/8 BTN ลอยใต้ปุ่ม Speed, หน้า Edit layout (ปุ่มเครื่องมือกดได้เต็ม 48px, กริด 24dp ตรงจุด snap, ปุ่มห่างกันอย่างน้อย 6dp)
> รอบล่าสุด: ทำ BLE status sheet ตามแผนหัวข้อ 7 ครบทุกข้อ (หัวข้อตรงกับ badge, Scanning Ns + Stop, Close เห็นเสมอ, แถวหุ่นยนต์แบบหน้า BLE, Diagnostics แบบ A, Forget อยู่ในเมนู ⋯ และถามก่อน, ปุ่ม 48px)
> จากการทดสอบบนมือถือจริงของเจ้าของ แก้แล้ว 4 ข้อ (หัวข้อ 9): ปุ่ม Start/Stop ไม่ลอยค้างตอนเปลี่ยนโหมด, วงไฮไลต์ Start/Stop ตรงกลางวงกลมจริง, กล่อง Pair Code ใช้ได้ตอนแป้นพิมพ์ขึ้นในแนวนอน, คืนปุ่ม Buttons ใน Edit layout ของ Joystick (ค่าเริ่มต้นยังเป็นจอยซ้าย+ขวา ตามที่เจ้าของเลือก)
> งานทั้งหมดอยู่ใน **PR #2** (`claude/admiring-tesla-o410lj` → `release/2.1.0-android`); `claude/quirky-albattani-uads8u` เป็นสำเนาเดียวกัน
> ทดสอบมือถือรอบ 2 (หัวข้อ 10): ปุ่ม △✕□○ ของ Joystick เลือก/ลาก/ลบได้แล้ว, ปุ่มที่เพิ่มใหม่ไปวางที่ว่าง, เมนู Buttons แบบ Lavender ใช้ร่วมกันทุกโหมด (มีใน 4 BTN/8 BTN ด้วย), ปุ่ม Start/Stop เหลือแต่รูป, Settings เลือกโหมดแล้วกด Edit layout/Saved layouts ไปโหมดนั้นเลย
> (ตอนนั้น) test ผ่าน 331 ตัว และ `flutter analyze` ไม่เจอปัญหา
> **รอบล่าสุดบน `main` (หัวข้อ 11):** ทำ design system กลางสไตล์ clean (`clean_tokens.dart`, `clean_widgets.dart`, `clean_chrome.dart`) แล้วหน้า BLE กับ BLE sheet ใช้ panel กลางชุดเดียวกัน (หุ่นยนต์แบบ Home, ROBOTS NEARBY, แถว Last robot) · กด Scan devices ที่ Home = เปิดหน้า BLE แล้วสแกนทันที ไม่ต่อตัวเก่าเอง และกลับ Home เองเมื่อพร้อมใช้ · ป้าย Bluetooth ในเมนู LineSonic เปิด sheet · test ผ่าน 560 ตัว
> **ต่อจากนั้นบน `main` (หัวข้อ 12–14):** หน้ากรอก PIN แบบ clean (12) · แถบเครื่องมือหน้า Controller: Back/Settings วงกลม, Start/Stop แคปซูล `▶ Start`/`■ Stop`, ป้ายตัวเลขสีเทา, แจ้งเตือนการ์ดขาวใต้แถบพร้อมข้อความภาษาง่าย, ลบป้าย "Tap Start to drive" ใต้แถบ (13) · แผง Speed ร่วม 4 BTN/8 BTN: Lo/Med/Hi = 25/50/100 + slider Drive/Turn, ค่าความเร็วเดียวกันทั้งสองหน้า, 4 BTN ส่ง lx/rx และ 8 BTN ส่งปุ่มระดับ (14) · ต่อมา: ปุ่ม −/+ ปรับทีละ 1 (เดิม 5) และแผง Speed อยู่กลางแถบเครื่องมือเมื่อเริ่มใต้ปุ่ม Speed ไม่พอดี จึงอยู่ตำแหน่งเดียวกันไม่ว่าหันกล้องหน้าไปฝั่งไหน (14)
> **รวม 4 BTN + 8 BTN เป็นโหมด Gamepad (หัวข้อ 15, อยู่บน `main` แล้ว):** หน้าเดียว `GamepadPage(variant: four | eight)`; Settings เหลือ Gamepad (เลือก `4 buttons` / `8 buttons`) กับ Joystick; packet, button ID, ข้อความ CMD และค่าที่บันทึกของผู้ใช้เหมือนเดิมทั้งหมด; ภาพก่อน/หลังตรงกันทุก pixel · test ผ่าน 616 ตัว
> **หน้า Settings แบบ clean (หัวข้อ 16):** แถบหัวแบบหน้า BLE, หัวข้อสีเทา, การ์ดโหมดมีคำอธิบายสั้นๆ และปุ่ม `4 buttons | 8 buttons` แบบ Lo/Med/Hi, Edit layout / Saved layouts เป็น `CleanNavRow`; ไม่มีรูปแมว/เท้าแมวแล้ว · คำอธิบายใช้คำง่าย ไม่มีศัพท์คอมพิวเตอร์ ("Hold a button to drive.", "− / + to change size") · test ผ่าน 616 ตัว
> **หน้า Edit layout แบบ clean (หัวข้อ 17):** แถบเครื่องมือเป็นวงกลมขาว + `✓ Done` แคปซูลสีเข้ม แบ่งกลุ่ม [Done] [Buttons] [Lock − +] [Grid] [Undo Redo] [Reset Delete] · Reset ถามก่อน · คำแนะนำด้านบนการ์ดขาว คำง่าย และจางหายตอนลากปุ่ม · ปุ่มที่เลือกมีวงสีเข้มทึบแทนแสงฟ้า neon · test ผ่าน 631 ตัว
> **หน้า Saved layouts แบบ clean (หัวข้อ 18):** การ์ดขาว หัวข้อ "Saved layouts" ตรงกับปุ่มใน Settings · แต่ละช่องเป็นแถว เลข + ชื่อ ("Empty" ถ้าว่าง) + ปุ่มมีคำ Use / Save here / Delete (ช่องว่าง = Save) กดได้เต็ม 48 px ทุกจอ · Delete ถามก่อน · หน้าใส่ชื่อ "Name this layout" ไม่ขึ้นสีแดงก่อนพิมพ์ และอยู่เหนือคีย์บอร์ดตอนถือแนวนอน (เป็นแถวเดียวแบบหน้า PIN) · test ผ่าน 642 ตัว
> **Pad ไม่มีที่ / คีย์บอร์ดบนหน้าเล่น (หัวข้อ 19):** หน้าเล่นไม่หดตามคีย์บอร์ดของ dialog แล้ว (pad อยู่ที่เดิม) · pad ที่สูง 0 px ไม่วาดปุ่ม แทนที่จะคำนวณได้ NaN · Joystick ยังมีจุด NaN/clamp เดิมตอน pad เตี้ยมาก (ยังไม่แก้) · test ผ่าน 650 ตัว
> **วิธีทำงานตอนนี้:** ทำบน branch สั้นจาก `main` → commit → เจ้าของสั่ง "Merge, push, ลบ" → fast-forward เข้า `main`, push `origin main`, ลบ branch (PR #2 เป็นประวัติเก่า ดูหัวข้อ 0) · กฎทั้งหมดอยู่ใน `CLAUDE.md` ที่ root (ทุก session/subagent อ่านเอง) · subagent เลือก model ตามงาน: Sonnet 5.5 งานทั่วไป, Opus 5.5 review/ลงมือทำ, Fable 5.2 เฉพาะงานยากเสี่ยงสูง · ก่อนขอ merge ให้ subagent ใหม่ review diff ก่อน
> **สำคัญ:** `main` ยังไม่มี 27 commits สุดท้ายของ PR #2 (LineSonic Lavender, ระยะปุ่ม 4dp, editor leftovers, backend fix 2 ข้อ) — เจ้าของเลือกว่า LineSonic จะทำใหม่เป็น clean ภายหลัง ส่วนที่เหลือยังไม่ได้ port (ดูหัวข้อ 0)
> **ปุ่มบน pad และจอยแบบ clean (หัวข้อ 21):** ปุ่ม 4/8 BTN และ △○✕□ ของ Joystick เป็นปุ่มกลมสีกรมท่าวาดด้วยโค้ด (ไม่ใช้รูปแมวแล้ว) กดแล้วเป็นสีน้ำเงิน · จอยฐานเทา knob สีกรมท่า ค่า X/Y เหมือนเดิม · ลบรูป PNG แมว 8 รูป (8.1 MB) · test ผ่าน 675 ตัว
> **คำแนะนำ "Tap Start to drive" (หัวข้อ 22):** แตะ pad ตอนยังล็อก: ต่อหุ่นยนต์แล้วบอกให้กด Start และมีวงสีเขียวขยายออกจากปุ่ม Start ราว 1 วิ / ยังไม่ต่อบอกให้กด Bluetooth และมีวงสีน้ำเงินที่ปุ่ม Bluetooth · การ์ด Start อยู่ 2 วิ แตะซ้ำไม่กระพริบ กด Start หรือ Bluetooth แล้วการ์ดหาย · สั่นเบาๆ หนึ่งครั้ง · กด Start ตอนยังไม่ต่อแล้วต่อไม่ได้: การ์ดแบบ Bluetooth (ไม่ใช่สีแดง) และวงที่ปุ่ม Bluetooth · เคยต่อหุ่นยนต์ไว้แล้ว แตะ pad จะชี้ไปที่ Start (Start ต่อให้เอง) เว้นแต่ Start เพิ่งต่อไม่ได้ · test ผ่าน 704 ตัว
> **หน้า LineSonic แบบ clean (หัวข้อ 23):** เมนู, PID Tuning และ Read Sensor ใช้ widget clean ทั้งหมด ไม่มีรูปแมว · PID: แถบ Send all / Send PD + speed อยู่ล่างจอเสมอ, การ์ด step สีขาว (แก้แถบสีเต็มจอ), ปุ่ม 48 px, Presets ใช้หน้าต่างแบบ Saved layouts, ลบ step แล้วกด Undo ได้, ถามก่อน Use / Save ทับ / Delete preset · Sensor: ช่องตัวเลขใหญ่พร้อมแถบระดับ · ข้อความภาษาง่าย · คำสั่ง BLE เหมือนเดิมทุกตัวอักษร (มี test ล็อกไว้) · test ผ่าน 721 ตัว
> **แผง Buttons แบบ clean (หัวข้อ 24):** แผงขาว ปุ่ม Done สีกรมท่า แต่ละปุ่มบอกเป็นคำ "On pad" / "Hidden" · จอเตี้ยไม่แสดงคำอธิบาย รายการเห็นได้มากขึ้น · ลบ `lavender_glass.dart`, `cat_glass_popup.dart`, รูป PNG ที่ไม่ใช้ 18 รูป (~14 MB) และฟอนต์ Kanit · ไม่มีหน้าไหนเป็น Lavender แล้ว · test ผ่าน 725 ตัว
> **ตัวจัดวางปุ่มชุดเดียว (หัวข้อ 26):** 4 / 8 buttons และ Joystick ใช้โค้ด Edit layout ชุดเดียวกัน · ทุก pad: ใช้สองนิ้วปรับขนาดได้, ปุ่มดูดเข้ากลางจอและแนวเดียวกับปุ่มอื่น, Undo ย้อน Lock ได้ · layout ที่บันทึกไว้และ BLE เหมือนเดิม · test ผ่าน 738 ตัว
> **ที่บันทึก layout ที่เดียว (หัวข้อ 27):** Gamepad และ Joystick บันทึก/โหลดผ่าน `PadLayoutStore` · layout เดิมของผู้ใช้ใช้ได้ต่อ · ลากปุ่มค้างแล้วกด Lock, Done หรือออกจากหน้า ตำแหน่งไม่หายแล้ว · เปิด Gamepad เฉยๆ ไม่เขียนข้อมูล · test ผ่าน 757 ตัว
> **กฎจากเจ้าของ:** ห้ามแก้อะไรที่กระทบ Arduino Library (ดูหัวข้อ 0)

---

## 0. Start here (next session)

| Item | Value |
|---|---|
| Working branch | **`main`** (= `origin/main`, `99cb5cc` on 2026-12-01). Work on a short branch from `main`, commit, then on the owner's "Merge, push, ลบ": fast-forward into `main`, `git push origin main`, delete the branch. The short branch is never pushed. |
| Rules file | `CLAUDE.md` at the repo root: every session and subagent loads it (owner rules, workflow, line endings, which model to use for subagents). Keep it short; details stay in this handoff. |
| Skills | pstack (Lauren Tan's skills) is installed on the owner's PC since 2026-12-01; here its skills run only when the owner types them. See "pstack skills" in section 1. |
| Tests | `flutter test` → 783 passing (12 skipped); `flutter analyze lib test` → no issues |
| Flutter used | Owner's PC: 3.44.0 stable at `C:/flutter` (since section 11 work); cloud sessions used 3.47.9. `pubspec.lock` needs Flutter ≥ 3.44 |
| PR #2 | Still open (`claude/admiring-tesla-o410lj` → `release/2.1.0-android`), history only: `main` already has its work up to `a2d6d12`; its last 27 commits are being ported or skipped one by one ("State on `main`" below). Do not push new work there. |
| Old branches | `claude/home-lavender-glass`, `claude/quirky-albattani-uads8u`, `claude/clever-johnson-5fxeqr`: old copies, do not use. |

### Owner rules (must keep)
1. **Do not change anything the Arduino library depends on**: BLE packets/commands, button IDs and names, joystick axis directions (Y- is up, Y+ down), the △ ○ ✕ □ face buttons, and the CMD / DRV / TRN / X / Y telemetry text and numbers.
2. **No background artwork.** Every page sits on the plain canvas colour `CleanPalette.canvas` (`#F6F7F9`, same as `LavenderPalette.canvas`); `assets/BG.png` and `assets/BG_Portrait.png` are removed (first step of the move to a clean white / light gray style).
3. English-only UI (`LanguageController` is locked to English on this branch).

### PR #2 history (commits on `claude/admiring-tesla-o410lj`, oldest → newest)
| Commit | What |
|---|---|
| `9c500d1` | Home → Lavender Glass + ambient animated background |
| `3f25a4e` | Lavender native splash |
| `181728c` | Shared design system moved to `lib/core/ui/lavender_glass.dart` |
| `3e9b062` | BLE Connection page restyle + layout bug fixes |
| `d340293` | Shared 40 px `CatBackButton` (BLE + LineSonic) |
| `3651aab` | Controller phase 1 — Start/Stop prominence, locked-control look |
| `9f68f3d` | Controller phase 2 — toolbar: Back left, Settings right |
| `bab2601` | Controller phase 3 — speed panel / Settings / editor hint to glass |
| `a7c2aaf` | Controller phase 4 — veil over corner cats on short screens |
| `d4d9cf4` | Start/Stop moved into the toolbar next to Back; placement editing removed |
| `ea4b98b` | 4/8 BTN speed panels float under Speed instead of pushing the pad down |
| `23c28e5`, `a18fdb3`, `cf47bbf`, `9f439de` | Layout editor: full 48 px tool taps, square 24 dp grid aligned with snapping, 6 dp minimum control gap, tests |
| `38ab1bf`, `08d2696`, `a4818cb` | Handoff notes |
| `aa0e05c` | BLE status sheet moved verbatim to `lib/core/widgets/ble_connection_sheet.dart` (LF), no behaviour change |
| `b281f23` | Sheet header follows the badge; Scanning Ns + Stop; empty state; Close; fixed header/footer, 85% height in landscape |
| `a135011` | Robot rows shared with the BLE page (`ble_device_row.dart`); "Connect <name>"; spinner only on the tapped row |
| `798250e` | Diagnostics behind a footer button (option A) with Copy inside; Forget in a ⋯ menu with confirmation |
| `94038e1` | `test/ble_sheet_ui_test.dart` (17 tests, incl. 48 px targets) |
| `faaf5b4`, `f114011` | Handoff notes |
| `6d0444a` | Device test: Start/Stop no longer a Hero (it flew over the page transition when switching modes) |
| `69d98aa` | Device test: Start ring, Stop halo, glow and spinner centred on the artwork's round face |
| `c1333af` | Device test: one-row Pair Code dialog when the keyboard leaves < 300 px |
| `6ffc92d` | Device test: "Buttons" tool back in the Joystick layout editor |
| `57cdb74` | Handoff notes |
| `4c26dd4` | Device test 2: Joystick face buttons selectable in the editor (frame hit-tests its whole box) |
| `f9f6d80` | Device test 2: shared Lavender "Buttons" sheet (`gamepad_controls_sheet.dart`) for Joystick and 8 BTN |
| `1e2239e` | Device test 2: Buttons tool on 8 BTN and 4 BTN |
| `850c7e3` | Device test 2: added controls go to a free spot (`GamepadEditMetrics.freeSpotFor`); others pinned |
| `e459fed` | Device test 2: Start/Stop artwork only (no glow, halo, breathing ring) |
| `412c76b` | Device test 2: Settings' Edit layout / Saved layouts act on the chosen mode (`ControlModeSettingsResult`) |

### State on `main` (2026-12-01)
- `main` has PR #2 up to `a2d6d12`, release 2.2.0 work, the Home clean redesign and sections 11–16 (clean BLE, PIN, control toolbar, Speed panel, Gamepad mode, Settings).
- **Not on `main`: 27 later PR #2 commits** (`bb27d8f` … `bc403bf` on `origin/claude/admiring-tesla-o410lj`): LineSonic Lavender restyle, 4 dp control spacing (`4b8276d`), editor leftovers (`b26a669`, `76a5e28`, `1f921ca`, `753f922`, `07f870b`) and backend fixes (`1f54651`, `8e455c0`). A dry-run merge conflicts in 9 files (3 control pages, 3 LineSonic pages, `gamepad_components.dart`, `gamepad_appbar_controls.dart`, `review_regressions_test.dart`) because `main` refactored those files. Owner's choice: **skip the LineSonic Lavender commits** (LineSonic will be redone in the clean style); port spacing / editor / backend one at a time, checking first whether `main` already fixed the backend items. Progress:
  - **Backend: done** (2026-12-01). Both were already fixed on `main` another way: `bc45b98` (`ControlPageMixin` releases a pending Start's owner when the page leaves, switches mode or opens the editor) and `a4df227` (Joystick 150 ms idle keepalive). Ported only the missing tests (`c290b0c` mode switch during Start on all three pages; `3e7ed61` `test/joystick_keepalive_test.dart`) and made send timing use `ControlClock` (Stopwatch, monotonic) on all three pages instead of `DateTime.now`, so a phone clock jumping back cannot stop re-sends (`55bfb26`; PR #2 had fixed this for Joystick only).
  - Next: spacing `4b8276d`, then editor leftovers one by one (Done in clean ink, not violet). Since section 15 the 4 / 8 BTN code is one file, so each ports into `lib/features/gamepad/gamepad_page.dart` (+ `joystick.dart`) instead of two pages. The owner said "not yet" to `4b8276d` on 2026-12-01.
  - LineSonic Lavender commits stay skipped, but three are fixes to redo in the clean LineSonic: `388ea4a` (PID step cards painted a band across the screen), `3727f6c` (Undo after deleting a step, confirm before overwriting a preset), `492d29d` (Save preset field disposed before its dialog closed). **Done in section 23** (`388ea4a` and `3727f6c` redone in the clean style; `492d29d` was already on `main`).

### Suggested next steps
1. **Owner device test** on the phone of everything since section 11 that is "Not yet verified": Home → Scan devices → connect → back to Home; the BLE sheet; the PIN dialog with the keyboard; the control toolbar and notices; the Edit layout toolbar, Reset dialog, tip and selection ring (section 17); Speed panel −/+ (step 1) and its centring with the camera on either side; Gamepad 4 / 8 buttons ↔ Joystick in Settings, switching while driving, each layout keeping its arrangement; the new Settings page. Older device checks (sections 7, 9, 10) are still open too.
2. Port the PR #2 leftovers (spacing `4b8276d`, then the editor commits), each reviewed and approved first.
3. ~~Move the rest to the clean style~~ Done: LineSonic (section 23), the Buttons sheet and the end of Lavender Glass (section 24).
4. **Layout editor leftovers** the owner has not picked yet (section 6, "Layout editor — not done"): 12 px top edge (owner said "later" in section 17: it changes saved layouts), even 4 buttons default spacing.
5. Candidates to make the same in both Gamepad layouts (section 15, "Kept per layout"), only with the owner's OK.

### How the owner likes to work
Review first (render real sizes, measure, list findings with numbers) → written plan with recommended defaults and the decisions they need to make → implement only after "ตามที่แนะนำ" or explicit choices → one commit per fix, tests, before/after screenshots → a fresh subagent reviews the branch diff → ask to merge. Answers in Thai; code, commits and PR text in English.

Sessions and subagents (owner asked 2026-12-01): keep one main session for the work; use subagents for independent review and routine chores, each on the model that fits (table in `CLAUDE.md`: Sonnet 5.5 routine, Opus 5.5 review and implementation, Fable 5.2 only hard, high-risk work) and say which model was used. Open a separate work session in its own worktree only for a large task that touches different files (e.g. LineSonic while the editor is being worked on). Start a fresh session for a new big task when this one gets long; it picks up `CLAUDE.md` and this handoff.

---

## 1. How we worked (tooling notes)

### Flutter in the cloud container
```bash
mkdir -p /opt/flutter-sdk && cd /opt/flutter-sdk
curl -sSfL https://storage.googleapis.com/flutter_infra_release/releases/stable/linux/flutter_linux_3.47.9-stable.tar.xz -o flutter.tar.xz
tar -xf flutter.tar.xz && rm flutter.tar.xz
git config --global --add safe.directory /opt/flutter-sdk/flutter
export PATH=/opt/flutter-sdk/flutter/bin:$PATH
```
- `flutter pub get` / `flutter analyze` rewrite `analysis_options.yaml` and bump SDK-pinned entries in `pubspec.lock`. **Revert both before committing**: `git checkout -- analysis_options.yaml pubspec.lock`.
- `flutter pub get` also leaves generated `linux/`, `macos/`, `windows/` folders behind (this release deleted those platforms in `13077ee`). Delete them; never commit them.

### Git / pushing
- Current flow (owner's choice): short branch from `main` → commit → on "Merge, push, ลบ": `git switch main && git merge --ff-only <branch> && git push origin main && git branch -d <branch>`. Never push the short branch.
- Cloud sessions: the session can only push to its designated branch. Rewriting it (force push) is blocked by the permission system unless the owner explicitly types or approves the exact command.
- If your local branch has another name, push with `git push origin <local-branch>:claude/admiring-tesla-o410lj`, and make sure the local branch does **not** track `claude/home-lavender-glass` (a bare `git push` would land there).

### Line endings (important)
Many Dart files are **CRLF** (e.g. `home_page.dart`, `bluetooth_ble_page.dart`, the three control pages, `gamepad_app_bar.dart`); some are LF; `connection_status_badge.dart` and `ble_pairing_prompt_wiring_test.dart` are **mixed** (the badge's LF-only lines are in its pairing code). The BLE status sheet now lives in its own LF file, `ble_connection_sheet.dart`. For a pure-CRLF file, `sed -i 's/\r$//' f`, edit, then `sed -i 's/$/\r/' f` and check `git diff --stat` stays small. Preserve each file's endings or the diff explodes. Edit by normalising to LF, changing, then restoring CRLF; for mixed files patch at byte level. Only run `dart format` on files you touched (formatting a whole folder reformats unrelated files).
- **Decide from the HEAD blob, never from the working copy.** With `core.autocrlf=true` an LF blob can be checked out as CRLF, so the working file says nothing. Check the blob's bytes, e.g. `python -c "import subprocess,sys; b=subprocess.run(['git','show','HEAD:'+sys.argv[1]],capture_output=True).stdout; print('CRLF' if b'\r\n' in b else 'LF')" <file>` (piping `od -c` into `grep` gave wrong answers in Git Bash). Write the file with those endings, stage with `git -c core.autocrlf=false add`, and check `git diff --cached --stat` before committing. On 2026-12-01: `control_mode.dart`, `control_mode_preference.dart`, `control_mode_settings_page.dart` and most tests are LF; `home_page.dart`, `app_routes.dart`, `widget_test.dart` are CRLF.

### Rendering screenshots without a device
Write a temporary widget test (e.g. `test/zz_preview_test.dart`, **never commit it**) that:
- loads real fonts with `FontLoader` (`assets/fonts/Roboto/static/*.ttf`, `assets/fonts/Kanit/*`, and Material icons from `/opt/flutter-sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf`),
- sets `tester.view.physicalSize` / `devicePixelRatio` (phone portrait 1080×2400 @ 2.625; landscape 914×411 logical; small 640×360),
- pumps the page, `precacheImage`s every `Image` inside `tester.runAsync`, then captures a `RepaintBoundary` with `toImage` and writes a PNG.
- Use fixed `pump(Duration)` calls, not `pumpAndSettle`, when a spinner/pulse is running. Animated cross-fades need ~1 s of pumps after a state change or you capture the old frame.
- `AmbientMotion.enabledByDefault = true` in the harness to see pulses/motion (it is off under `flutter test`).
- On the owner's Windows PC the Material icons font is `C:/flutter/bin/cache/artifacts/material_fonts/materialicons-regular.otf`; run with `FLUTTER_ROOT=/c/flutter`. Write PNGs under `build/` (ignored by git). A text-scale switch must be read in a const context (`const n = int.fromEnvironment('SCALE', defaultValue: 1);`), or it is always the default.
- For a pure refactor, render before and after and compare file hashes: the Gamepad merge (section 15) was checked pixel-identical this way.

### Testing gotchas found
- The default test font is much wider than real fonts. Layout-fit tests (toolbar rows) must load Roboto (see `test/control_start_stop_test.dart`).
- A `Completer` created in `setUp` completes outside the fake-async zone; create it inside the test body.
- **Pad buttons are vector since section 21**, so no precaching is needed before tapping them. History: pad buttons used to size themselves from their images; until decoded under `flutter_test` they are 0×0, so they are not hit-testable and rects are wrong. (This was the cause of the old "8 BTN edit-mode items are not hit-testable" note; it is not an app bug.) Other images still need it: `test/tutorial_screenshots/tutorial_screenshots_test.dart` shows the `precacheImage` pattern.
- Taps that call `gamepadBuzz()` need a mock for the `vibration` method channel, or the test fails with `MissingPluginException`.
- Opening the layout editor in a test: tap the `Settings` tooltip, then the `Edit layout` text.
- The BLE status sheet can be rendered with a fake `BleConnectionCoordinator` (`enableBlePlatformBindings: false`, `debugEmitForTesting(state)`) and an injected badge `presentationState`, see `test/ble_sheet_ui_test.dart`. It has busy spinners while scanning/connecting, so step with `pump(Duration)` instead of `pumpAndSettle`. With `securityState: pairingRequired` and connected, the sheet closes itself for the automatic pairing prompt unless `coordinator.markPairingPromptPresented()` was called first.
- `ButtonStyle.textStyle` replaces the theme's text style (font family included); give label `Text`s their own size/weight instead, or they fall back to the platform font (boxes under `flutter_test`).
- A `ListTile` with `tileColor` paints on the nearest `Material`; inside a scroll view, give the scrolled content its own `Material(type: transparency)` or the colours paint outside the viewport.

### pstack skills (owner's PC, since 2026-12-01)
- pstack 0.15.50 (Lauren Tan / poteto, MIT) is installed at user scope from the `cursor/plugins` marketplace: `claude plugin marketplace add cursor/plugins`, then `claude plugin install pstack@cursor-plugins --scope user`. It is on the owner's PC only (CLI and the desktop app's Code tab); a cloud session does not have it. Auto-update is off; update by hand with `claude plugin update pstack@cursor-plugins`.
- 58 of its 59 skills run only when the owner types `/pstack:<name>` (`disable-model-invocation: true`). The one an agent could start itself is `setup-pstack`, and `CLAUDE.md` forbids it (it writes model choices for every project), together with `poteto-mode` (its playbooks do not wait for the owner). The rules in `CLAUDE.md` win over any pstack skill.
- Picked for this app, none used yet:
  - `/pstack:blast-radius <change>`: read-only; finds the one fact a change is safe because of and proves it by running code. Use before touching a control page or anything near owner rule 1. Skip its multi-model `arena` step for small changes.
  - `/pstack:correct`: turns mistakes the owner corrected twice into a type, lint or test, and keeps a rule ↔ enforcement table in `CLAUDE.md`. Its text says "fix now", so call it with "report only, wait for my go-ahead".
  - `/pstack:create-verification-skill`: writes a project `verify-<app>` skill plus a feature map (one file per feature), to replace the `test/zz_*` harness written fresh each time. The app needs a real robot over BLE, so tell it to drive through widget tests and renders. Its text targets `.cursor/skills/`; check where the Claude Code adapter puts it on the first run.
- Not for this app: `typescript-best-practices`, `make-bot-ui`, `ketchup-video`, `no-comments` (a personal taste, not an owner rule).

---

## 2. Design system — "Lavender Glass" (history: removed in section 24)

- `lib/core/ui/lavender_glass.dart`
  - `LavenderPalette`: background `#F3EEFF`, ink `#261B39` (+ soft/muted alphas), violet `#7256B6`, violetBright `#8B6CF2`, cyan `#37D8FF`, success `#1FBF95`, warning `#F2A33A`, coral `#F05264`; `brandGradient` violet→cyan; display font `Kanit` (Regular/Bold registered in `pubspec.yaml`, titles only).
  - `GlassPanel` (backdrop blur, white glass, light rim; shadow drawn only outside the rounded shape), `GradientActionButton` / `GlassActionButton` (with `busy` spinner, `accent`), `LavenderChip`, `showLavenderConfirmDialog`, `FrostedBarBackground` (frosted app-bar strip shown when content scrolls under it).
- `lib/core/ui/ambient_motion.dart` — `AmbientMotion.enabledFor(context)`: decorative loops are off under `flutter test` and when the OS "remove animations" setting is on.
- `lib/features/bluetooth/widgets/`: `ble_device_row.dart` (`BleDeviceRow`, `BleRoundIcon`, `bleScanResultName`, `sortBleScanResults`) and `ble_connection_status.dart` (`BleSecurityLine`, `resolveBleConnectedDeviceName`), shared by the BLE page and the status sheet. `bluetooth_ble_page.dart` re-exports the helpers its tests import.
- `lib/core/widgets/`: `ble_connection_sheet.dart` (`BleConnectionSheet`), `ble_status_orb.dart`, `signal_bars.dart`, `cat_back_button.dart` (removed in section 23; 40 px `Back.png` in a 48 px target; `leadingWidthFor(padding)` aligns it with content), `control_background.dart`, `control_start_stop.dart`, `gamepad_edit_hint.dart`.

---

## 3. Splash — DONE

- Startup is the "PB / Controller" launch motion (`lib/features/splash/power_on_splash.dart`, 2.2 s, still from 1.88 s; a port of `PB_Controller_Splash_V3.html`, "Motion study 03 · Stroke to form"): a dot launches two strokes that draw the P and B and fill into the monogram, the D-pad cuts open clockwise, "Controller" rises through a mask, the D-pad gives one press, one faint cool light sweep. All vector (`pb_lockup.dart`: the HTML's PB, D-pad and trace paths, and a monoline "Controller" drawn to match the app icon), no image or font. It fades into Home. Tap skips; reduced motion goes straight to Home. No sound.
- `flutter_native_splash` is plain `#0B1626` (the animation's first frame) for Android, Android 12 and iOS; Android 12+ gets a transparent icon (`tool/splash/android12_blank.png`) so the system does not show the launcher icon. No `*_dark` keys; `web: false`. The old static splash images and the neon logo are gone.
- Regenerate: `dart run flutter_native_splash:create`, then `git checkout -- ios/Runner/Info.plist` (plugin only rewrites indentation/line endings).
- Older gotchas: `remove` leaves `drawable-night*/launch_background.xml` without a logo — delete `drawable-night/` and `drawable-night-v21/` after `create`. Don't quantise PNGs with PIL (bands the glow); use `pngquant`.

Not yet verified on a real device: Android ≤11, Android 12+, iOS.

---

## 4. Home (`lib/features/home/home_page.dart`) — DONE (clean style)

Home is the first page in the clean white / light gray style (`CleanPalette` in `lib/core/ui/clean_palette.dart`, widgets in `lib/core/widgets/clean_widgets.dart`: `CleanCard`, `CleanPrimaryButton`, `CleanSecondaryButton`, `CleanSectionLabel`). No glass, gradients, shadows or background artwork. The other pages still use Lavender Glass on the plain canvas.

- Header: 40 px navy rounded-square logo showing only "PB" (`PbLogoMark(showWordmark: false)`), "PB Controller", a spaced "PRINCEBOT", and a status pill on the right (ONLINE / SEARCHING / OFFLINE from the presentation tone, excluded from semantics). When scrolled the bar gets the canvas colour and a hairline.
- Connection card: `RobotScanIllustration` (`widgets/robot_scan_illustration.dart`, a vector robot wearing a small gold crown, on a dotted panel; the crown sits askew and floats up on hops, surprise and dance) on top, then the status title (device name when connected), the hint or the connected / security line with signal bars, then one navy pill button. Not connected: **Scan devices** (with **Reconnect** beside it when a last device exists). Connected: a round **Manage connection** button, plus **Enter PIN** when the board needs it.
- The robot moves only while searching (scanning, connecting, reconnecting, turning on, checking): rings travel outwards, the eyes look around, the antenna pings. While idle or connected (green eyes) it plays: it breathes, the antenna sways, and every ~1.4 s it does one antic in a fixed, varied order (blink, look, hop, dance, wink, drive, wiggle, surprised, tilt, shimmy, doze). Unavailable (dimmed eyes) is a still frame. `animate` follows `_motionEnabled` (off under `flutter test` and with reduce-motion); the motion runs only while Home is on top (the tickers pause when another page covers it).
- CONTROL MODES: two full-width rows (Controller, LineSonic), each one button with an icon tile and a chevron.
- RESOURCES: a 2 x 2 grid of link tiles (Guide, How to use, Arduino library, Contact) with the same keys and semantics labels as before; tiles on a row share a height so text can wrap at large text scales.
- Footer `PB CONTROLLER · vX` in monospace. Content max width 560.
- `HomePage(animateBackground: false)` turns off the entrance and the robot's motion.
- Tests: `test/robot_scan_illustration_test.dart` (searching, playing, still); the Home tests in `test/widget_test.dart`, `home_*_test.dart`.

- Wording (all BLE screens, for young English learners): short sentences, the same word for the same thing ("robot", never "device" or "board" in copy; "PIN", never "pair code"), and a hint that names the button to tap. Not connected: "Turn on your robot, then tap Scan devices." (the sheet says "then scan." because its button shortens to "Scan" in landscape). Scanning: "Keep your robot close to the phone." Failed: "Can't find <name>. Is it on?". Last robot: "Last robot: <name>". The PIN dialog: "Enter PIN", "Use the PIN set on your robot.", "Letters and numbers · 8–16", "Wrong PIN. Try again." Control pages and Settings: no computer words ("resize", "load", "sticks"); "Hold a button to drive.", "Move the joysticks to drive.", "Add, move and size your buttons.", "Save your buttons. Use them again later.", editor tip "− / + to change size".

---

## 5. BLE Connection (`lib/features/bluetooth/bluetooth_ble_page.dart`) — DONE

- Fixed: status text centred away from its icon; empty device panel stretching to the bottom; "Last device" Connect active while already connected; "Tap scan to begin" shown while scanning.
- Status card with the shared orb; full-width **Scan devices**; countdown + **Stop** while scanning; when connected: security state in words, **Enter PIN** or a "Paired" chip, **Disconnect**.
- Coral only for real problems. Robots sorted by signal level then name, signal bars, "Last used" chip, spinner on the row being connected. "Forget device" in a ⋯ menu with a glass confirmation. Glass "Bluetooth is off" dialog. Coordinator logic unchanged.
- Tests: `test/ble_page_ui_test.dart`; `ble_pairing_prompt_wiring_test.dart` paired case checks "Paired" is a label.

---

## 6. Controller pages (4 BTN / 8 BTN / Joystick) — DONE

Files: `lib/features/gamepad/gamepad_page.dart` (4 BTN and 8 BTN, now the Gamepad mode's "4 buttons" / "8 buttons", section 15; the old `gamepad_4_button_page.dart` / `gamepad_mode_edit.dart` are gone), `lib/features/joystick/joystick/presentation/joystick.dart`, `control_mode_settings_page.dart` (section 16), shared widgets in `lib/core/widgets/`. Toolbar, notices and Speed panel are clean now (sections 13–14); the rest of this section describes the Lavender-era work.

### Toolbar
```
[Back] [Start/Stop]   Speed · CMD/telemetry · BLE   [Settings]
```
- `GamepadControlLayout.measure(context, labels, leadingCount: 2)` + `GamepadControlRows`: Back and Start/Stop are pinned left (16 px safety gaps), Settings pinned right, the rest centred. Rows still wrap at large text.
- Start/Stop (`ControlStartStopButton`) is 48 px like Back/Settings. Next to Back on purpose: Back also stops control before leaving; Settings does not. Stop has a red halo; Start has a breathing green ring while control is off.
- "Tap Start to drive" (`ControlStartHint`) sits just under the toolbar pointing at Start — only when the toolbar is a single row and (on 4/8 BTN) the speed panel is closed.
- **Start/Stop placement editing was removed** (owner request): no `EditableStartStopSurface` / `StartStopPlacement` / `StartStopObstacle` any more. Old saved `*_start_stop` prefs and the `startStop` key in presets are ignored; reset still removes the old pref.
- Compact Bluetooth wording: only when the toolbar would otherwise wrap, the BLE badge uses `BlePresentationState.shortLabel` ("Checking…", "Unavailable", "Needs permission", "Turning on…", "Turning off…"); screen readers keep the full label. Result: Joystick stays on one row at 640×360. 8 BTN still wraps at 640 (its CMD text is long — pre-existing).

### Pad
- `ControlInputGate`: locked controls (before Start / while suspended) are desaturated at 0.72 opacity; tapping them shows the "Tap Start to drive" notice; control state is kept across lock/unlock.
- `ControlBackground`: the plain canvas colour (no artwork, no corner veil).

### Chrome
- 8 BTN speed panel: light glass; DRV / TRN labels kept, small "Drive" / "Turn" captions added. 4 BTN Lo/Med/Hi menu unchanged.
- Both speed panels float over the pad (`GamepadToolbarDropdown`, left edge under the Speed slot via `GamepadControlLayout.slotLeft`, kept on screen), so opening them never moves or resizes the drive buttons. Trade-off: while open, the 8 BTN panel covers the top of ↑ / △ (fully at 640×360, where the toolbar wraps).
- Settings page: violet selection instead of pink.
- Layout editor: `GamepadEditHint` under the edit toolbar ("Tap a control to select it · Long-press a tool to see its name" → "Drag to move · − / + to change size · Done when finished"). Edit toolbar icons/tooltips unchanged.
- Layout editor spacing: each edit tool takes taps over its whole 48 px slot; the grid is a square `GamepadEditMetrics.gridStep` (24 dp) drawn by `GamepadEditGrid` over exactly the box controls snap in (`snapToGrid`, from the pad's top-left); `GamepadEditMetrics.crowdsNeighbour` keeps `minControlGap` (6 dp) between touch areas but always lets already-closer controls move apart (the Joystick's default face buttons are ~1 dp apart). Tests: `test/gamepad_edit_layout_test.dart`.

### Layout editor — not done (owner has not picked these yet)
- ~~Group the edit toolbar~~: done in section 17 (with "Done" label and a Reset confirmation).
- Top edge: `GamepadEditMetrics.safeTopEdgePad` is 4 px vs 12 px on the other edges, so controls can sit right under the toolbar/hint (and, while driving, under the floating speed panel). Proposed: 12 px, clamp saved layouts on load for 4/8 BTN.
- 4 BTN default spacing is uneven (914×411: ↑↓ 15 px apart vs ←→ 30 px; 640×360: 22.5 vs 13.6).

### Tests
`test/control_start_stop_test.dart`, `test/control_chrome_test.dart`, `test/control_input_gate_test.dart`, `test/gamepad_control_toolbar_test.dart` (edges + safety gap), `test/control_speed_panel_test.dart` (floating speed panels, `slotLeft`), `test/gamepad_edit_layout_test.dart` (editor tool taps, grid/snap, 6 dp gap), plus the existing toolbar/joystick/review tests.

### Not changed on purpose (Arduino library)
Joystick axes and Y-/Y+ labels, △○✕□ face buttons, packets, button IDs, CMD/DRV/TRN/X/Y telemetry text.

### Not yet verified on a real device
Start/Stop from the toolbar while driving (thumb reach in landscape), pulse smoothness on low-end Android, iPhone landscape safe areas, layouts users saved in older versions.

---

## 7. BLE status sheet (`lib/core/widgets/ble_connection_sheet.dart`) — DONE

The sheet that opens from the Bluetooth badge (controller pages and LineSonic). Owner answered "ตามที่แนะนำ": all plan items, diagnostics option A. Rendered at 914×411 and 411×914 before and after.

### Findings (before) → what changed
1. "No devices found" while still scanning → "Looking for robots…" while scanning, "No robots found yet" after, with the BLE page's hints.
2. Header "Not connected" while the badge said "Scanning…" → the badge passes its `presentationState`; `resolveBleSheetPresentation` uses it, and the sheet's own scan/connect state only fills in while the badge is idle. Same status orb, title + hint; when connected: robot name + `BleSecurityLine`.
3. Disabled "Scanning..." pill, no way to stop → "Scanning Ns" (busy) + **Stop** (`coordinator.stopScan()`).
4. Cancel/diagnostics below the fold → "Close"; header and footer fixed, only the middle scrolls; max height 85% in landscape, 60% in portrait, capped to the safe area.
5. MAC as the name, raw RSSI, unsorted, no "Last used", spinner on every row → shared `BleDeviceRow` / `sortBleScanResults` / `bleScanResultName`; spinner only on the tapped row (`_connectingDeviceId`), the others locked.
6. "Connect last" → "Connect <name>" (scan list name, else the remembered name, else "Connect last robot"). On narrow sheets it takes the spare width and Scan shortens to "Scan".
7. Diagnostics row for everyone with a hidden copy button → option A: "Diagnostics" text button at the left of the footer; opens the panel at the top of the list (scrolled into view) with **Copy** inside, which says "Copied" for 2 s (a snack bar would sit behind the sheet's barrier). Same fields.
8. Forget next to Cancel with no confirmation → "Forget device" in a ⋯ menu next to Close, `showLavenderConfirmDialog` like the BLE page.
9. 30 px buttons → every control is ≥ 48 px (Lavender 48 px buttons, 48 px text-button minimum, Material 48 px icon targets, rows ≥ 64 px). This landed with the restyled buttons in `b281f23`/`798250e`; `test/ble_sheet_ui_test.dart` measures it in both orientations.

### Layout
```
[orb] Title / hint                 [actions]     ← wide (landscape)
───────────────────────────────────────────────
(diagnostics panel when open)
robot rows / empty state           ← only this scrolls
───────────────────────────────────────────────
[Diagnostics]                [⋯] [Close]
```
On narrow sheets (portrait, large text) the actions move under the title.

### Notes
- The PIN button stays a 48 px icon button with tooltip "Enter PIN"/"Paired" (existing pairing tests rely on it).
- The status orb only spins when `AmbientMotion.enabledFor(context)` (off under `flutter test`, and with reduce-motion).
- The sheet's barrier is still `Colors.black87` and the iOS path still uses `showCupertinoModalPopup`; unchanged.
- No coordinator/connection logic changed (Arduino rule safe).

### Not yet verified on a real device
Opening the sheet from all three controller pages and LineSonic; Stop during a real scan; the iOS sheet (safe areas, height); "Copied" + clipboard on device; the Forget dialog over the sheet.

## 8. Open questions for the owner
- △○✕□ face buttons resemble PlayStation symbols — possible trademark question for a store release; left unchanged because the Arduino library uses them.
- Joystick Y- is "up" (matches the packets); clearer forward/back labelling would need coordination with the library examples.
- 8 BTN toolbar wraps to two rows on 640 px screens because of its long CMD text; shortening it would change telemetry text (library rule), so it was left.

---

## 9. Device-test fixes (owner's phone, after PR #2) — DONE

The owner ran PR #2 on an Android phone (about 800×360 logical in landscape) and reported four things. All four were reviewed, planned and approved ("ตามคำแนะนำ"), one commit each.

1. **Start/Stop stayed on screen while switching modes** (`6d0444a`). `GamepadStartStopControlButton` wrapped itself in a `Hero` with the same tag on 4 BTN, 8 BTN and Joystick, so `pushReplacement` between modes flew it above the transition. The Hero and the `heroTag` parameter are gone; `test/control_start_stop_test.dart` checks there is no Hero around it on all three pages.
2. **Highlight ring off-centre** (`69d98aa`). The round face of `control_start.png` / `control_stop.png` is centred at 54.1% / 55.1% of the image height (cat ears on top), diameter 87% / 90%. `GamepadStartStopControlButton.faceOffset` / `faceDiameter` hold that; halo, glow and spinner are translated onto the face, and the Start ring is a painter from the face rim outwards (x1.0 → x1.32) that never changes the button's 48 px size (the old `Stack` ring could grow it to ~58 px).
3. **Pair Code dialog with the keyboard up** (`c1333af`). App layout, not a phone setting: the `AlertDialog` pinned Cancel/Pair, so a landscape keyboard left only those (800×360 with a 240 px keyboard also overflowed 4 px). Below 300 px of usable height (`LayoutBuilder` box minus reported keyboard/safe-area insets) it is one row `[field | Cancel | Pair]`; the field's label is the title, helper and 0/16 counter are hidden, errors still show. The `TextField` keeps its state across layouts (`GlobalKey` + owned `FocusNode`) so focus and the keyboard survive the switch. Tests in `test/pairing_code_dialog_test.dart`.
4. **Joystick page has CMD but no buttons** (`6ffc92d`). Not disabled: Joystick starts with two joysticks and △ ✕ □ ○ are added from the "Buttons" menu. The 2.1.0 single-row edit toolbar (`13077ee`) had dropped the menu's entry, so it could not be opened (already broken in released 2.1.x). A "Buttons" tool (gamepad icon) is back right after Done; 10 tools still fit one row at 640×360. Owner chose to **keep the default** (left + right joystick). Tests in `test/gamepad_edit_layout_test.dart` and `test/gamepad_toolbar_responsive_test.dart`.

### Follow-ups from this section
Both done in section 10 (shared sheet with a pinned Done; free-spot placement).

### Not yet verified on a real device
All four fixes above (the owner is re-testing).

---

## 10. Device-test fixes, round 2 — DONE

The owner confirmed section 9's items 1–3 and reported six more points; all reviewed, planned and approved ("ตามที่แนะนำ"), one commit each.

1. **Joystick face buttons could not be selected** (`4c26dd4`). `GamepadEditableButtonFrame` (used only by the Joystick page) hit-tested with the default deferToChild, and the page wraps the button in `IgnorePointer`, so nothing in the frame took taps; taps went to the right joystick underneath. Broken since 2.1.0 (`13077ee` replaced the frame's bordered box with `GamepadEditSelectionVisual`). Fix: `HitTestBehavior.opaque`.
2. **Shared Lavender "Buttons" sheet** (`f9f6d80`): `features/gamepad/widgets/gamepad_controls_sheet.dart` (`showGamepadControlsSheet`, groups of `GamepadControlChoice` with artwork or icon). Pinned header + 48 px Done, tap outside closes, ticks apply at once (Undo reverts), tiles ≥ 56 px, two columns when ≥ 440 px wide. Replaced the old green (Joystick) and pink (8 BTN) sheets.
3. **Buttons tool on 8 BTN and 4 BTN** (`1e2239e`). 8 BTN lost its entry in 2.1.0 like Joystick; 4 BTN's menu (2.0.8) was gone entirely. Groups: 8 BTN "Left pad"/"Right pad", 4 BTN "Arrows". Edit toolbars now count 10 tools (one row at 640×360, text scale 2).
4. **Free-spot placement** (`850c7e3`). `GamepadEditMetrics.freeSpotFor` (default spot if it keeps 6 dp, else nearest 24 dp grid point in the safe area). Before adding, controls already on the pad are pinned in `_layout` / `_layoutAll` (defaults depend on the active set). 4 BTN's duplicated specs became `_fourButtonSpecs()`. Note: with several buttons added to the two-joystick pad, the nearest free spots can be scattered (e.g. ○ near the right edge); the owner can arrange them.
5. **Start/Stop artwork only** (`e459fed`): no glow, red halo or breathing ring (cut off by ears/paw/tail). Spinner still centred on the face (`faceOffset`). "Tap Start to drive" still shows.
6. **Settings mode switching** (`412c76b`). Edit layout used to edit the mode Settings came from. Now `controlModeSettingsRoute` returns `ControlModeSettingsResult(mode, open:)`; pages switch (same BLE hand-off) with `ControlPageArguments(open:)`, `AppRoutes` passes `openOnArrival`, and the new page opens its editor / saved layouts after its layout loads. Same-mode Saved layouts still opens over Settings. Section title "Layout · <mode>".

Tests: `test/gamepad_controls_sheet_test.dart`, `test/control_mode_switch_test.dart` (through `AppRoutes`), and additions in `test/gamepad_edit_layout_test.dart`, `test/control_start_stop_test.dart`, `test/widget_test.dart`, `test/gamepad_toolbar_responsive_test.dart`. The selection, placement and mode-switch tests fail on the previous code.

### Not yet verified on a real device
Everything in this section.

---

## 11. Clean design system + shared BLE panel (on `main`) — DONE

Owner approved the plan "ตามที่แนะนำ" (round sizes to the token scale, Home robot in the BLE status, back to Home after connecting, LineSonic badge opens the sheet, phases 1–5). Commits `e0cb085`, `cf0e55c`, `3f7d83c`.

### Design system (`lib/core/ui/clean_tokens.dart`, `lib/core/widgets/clean_widgets.dart`, `clean_chrome.dart`)
- Tokens: `CleanSpace` (4 dp scale; `page` 20, `section` 20, `gap` 10, `contentMaxWidth` 560, `minTap` 48), `CleanRadius` (12 / 16 / 20 / 24), `CleanText` (display 24, title 19, headline 16, body 14.5, bodySmall 13, button 15.5, label 12, caption 11; `tabular` figures). `CleanPalette.warning` added.
- Widgets: `CleanCard`, `CleanPrimaryButton` / `CleanSecondaryButton` (busy, `tone`; natural width inside a row that gives no width; do not wrap them in `IntrinsicWidth`: they use a `LayoutBuilder`), `CleanTextButton`, `CleanIconButton` (44 px disc, 48 px target, tooltip = label), `CleanIconWell`, `CleanChip`, `CleanStatusPill`, `CleanSectionLabel(trailing:)`, `CleanNavRow`, `CleanLinkTile`, `CleanDivider`, `cleanSnackBar`.
- Chrome: `cleanAppBar` (+ `CleanBarBackground`, `CleanBackButton` = arrow in a grey disc, no cat), `CleanPageTitle`, `PbBrandHeader`, `showCleanConfirmDialog` (destructive = red pill), `CleanSheetFrame`.
- `test/clean_gallery_test.dart` renders all of them at 411×914, 914×411 and text scale 2 (no overflow, 48 px targets). PNGs: `flutter test test/clean_gallery_test.dart --dart-define=CLEAN_GALLERY_OUT=build/clean_gallery` (set `FLUTTER_ROOT` for the icon font).
- Home uses the shared widgets; sizes moved to the scale (16.5→16, 13.5/12.5→13, section gap 18→20); rendered before/after within 2 px.

### BLE panel (`lib/core/widgets/ble_connection_panel.dart`, `ble_robot_status.dart`)
- `BleStatusSummary` (robot from `robot_scan_illustration.dart`, now in `core/widgets`, + title + hint / `BleSecurityLine`; `compact` for the sheet), `BleConnectionActions`, `BleLastRobotRow` (Connect / "Connected", ⋯ Forget device), `BleRobotList` ("ROBOTS NEARBY" + count, card of `BleDeviceRow`s, empty state), `confirmForgetBleRobot`. `ble_robot_status.dart`: `robotScanMoodFor`, `BleStatusPill`, `BleConnectedLine` (shared with Home).
- Page: clean app bar, status card, last robot row, list. Sheet: compact status (actions beside it when ≥ 560 px wide), list then last robot row (list first so it stays visible on short landscape sheets), footer Diagnostics + Close. The sheet's "Connect <name>" button and footer ⋯ became the last robot row; Enter PIN is a labelled button (hidden where the page does not prompt) and "Paired" a chip.
- Device row, signal bars, security line, Bluetooth-off and Forget dialogs use the clean palette. Sheet barrier: ink 40 % (was black 87 %). `ble_status_orb.dart` removed.
- Behaviour: Home **Scan devices** → `BluetoothBlePage(scanOnOpen: true, popOnConnect: true)`: scans at once, skips the automatic reconnect to the last robot (`BleConnectFlowController.start(connectLast: false)`), pops when a robot it connected reaches `ready` (not while a dialog is on top). **Manage connection** → `BluetoothBlePage()` as before. LineSonic menu badge → shared `ConnectionStatusBadge` (sheet).
- No BLE packets, commands or coordinator logic changed (Arduino rule).

### Trade-offs / notes
- Landscape sheet at 800×360: the status with the robot is ~10 px taller than the old orb header and "ROBOTS NEARBY" adds a label, so about 1.5 robot rows show before scrolling (was ~2.5). Options if the owner wants more: hide the section label in the sheet, or a 1-line hint.
- Under `flutter test` the modal bottom sheet shows a brown full-height layer behind the sheet in renders; it is the same before and after (harness artefact, not seen on devices so far).
- Line endings: `core.autocrlf=true` here, and git blobs are mixed (many Dart files CRLF, others LF). Before committing, make each file match its HEAD blob (CRLF if `git cat-file -p HEAD:<file>` has `
`, else LF; new files LF) and stage with `git -c core.autocrlf=false add <file>`; check `git diff --cached --stat` is small. A plain `git add` after `sed -i` or a mixed file can rewrite every line.

### Not yet verified on a real device
All of section 11: the scan-on-open flow with the Bluetooth-off dialog, auto return after PIN, the sheet in landscape on the owner's phone, iOS.

---

## 12. PIN dialog (`lib/core/widgets/pairing_code_dialog.dart`) — DONE (clean style)

Owner approved "ตามที่แนะนำ" (example hint "e.g. PBROBOT1", shorter errors). Commit `a61a781`.

- Before: Lavender (pink `#F8EEFF`, violet gradient icon and buttons, black 54 % barrier); `AlertDialog` sized to its text, 280 px on a 411 px phone (240 px field) but 371 px with the "saved PIN no longer works" line; "PIN" three times; checking showed only a spinner on a grey button.
- Now: white surface, hairline, 24 px corners, barrier ink 40 %; key well, "Enter PIN", hint line centred; fixed `PairingCodeDialog.maxWidth` 360 px (24 px inset); field without label, hint "e.g. PBROBOT1", text 20 px spaced 2 px, helper + 0/16 counter; `CleanSecondaryButton` Cancel and `CleanPrimaryButton` Pair, 48 px, equal width; Pair busy "Checking…" (Cancel locked); errors "Wrong PIN. Try again.", "Your robot did not answer. Try again.", "Paired, but the PIN was not saved. Try again.".
- The landscape-keyboard one-row layout (below 300 px available height) is kept, restyled: `[field | Cancel 108 | Pair 132]`, hint "Enter PIN".
- Unchanged: PIN rules (8–16 letters/numbers, case-insensitive), hashing, `barrierDismissible: false`, Back blocked while checking, the field keeping focus across layouts, pairing/cancel logic.
- Tests: `test/pairing_code_dialog_test.dart` (+3: one width, 48 px equal buttons, Checking…).
- Not yet verified on a real device (keyboard on Android/iOS, landscape).

---

## 13. Control play toolbar (4 BTN / 8 BTN / Joystick) — DONE (clean style)

Owner approved "ตามที่แนะนำ" (clean Back/Settings, Start/Stop capsule with its word, pad cat buttons kept). Commits `1d2663e` … (branch `control-toolbar-clean`).

- Before (800×360): Back, Start/Stop and Settings were black neon cats; Start/Stop's word was baked in at ~10 px (state read by colour); Back to Start 16 px; every middle pill violet with border/gradient/shadow, so telemetry looked tappable; Bluetooth badge filled red/green/amber; 4 BTN Speed said only "Speed".
- Now:
  - Back / Settings: `GamepadControlIcon` draws a 44 px white disc, hairline, ink icon (arrow back / settings) in a 48 px target.
  - Start/Stop: `GamepadStartStopControlButton` is a capsule, "▶ Start" green / "■ Stop" red, spinner in place of ▶ while starting, grey when Start is not possible. Toolbar slot `'@start'` (≥ 88 px, measured with `GamepadControlLayout.startStopTextStyle`); Back→Start gap 24 px (`backStartExtraGap`). When a row does not fit, the toolbar first shortens the Bluetooth wording, then Start drops its word (`compactStart`, 48 px circle with ▶ / ■).
  - Pills (`GamepadControlPill`): read-only telemetry grey, no border, soft ink, 6 px padding (`telemetryChrome` 14); Speed and Bluetooth white with a hairline (open Speed: ink border on grey). Bluetooth badge in the toolbar: only its icon is coloured (red / amber / green).
  - 4 BTN Speed button: "Speed · Lo/Med/Hi" (slot measured with "Speed · Med").
  - "Tap Start to drive" label under the toolbar: **removed** (owner). Tapping a locked pad control shows the "Tap Start to drive" notice (`showStartFirstNotice`), and Start without a robot shows its failure notice.
- Notices (`showGamepadTopNotice`, `gamepad_appbar_controls.dart`): white card, hairline, 16 px corners, soft outer shadow, icon in a light circle; styles `info` (ink ▶, new), `ble` (ink Bluetooth), `warning` amber, `error` red, `success` green; 8 px under the toolbar's real bottom (`GamepadControlRows`, else the app bar), so a two-row toolbar is not covered; 3 s or 5 s when longer than 48 characters (`gamepadNoticeDuration`); 200 ms slide/fade, none with animations off; still ignores touches.
- Notice wording (young learners): "Tap Start to drive." (info); "Connect your robot first. Tap Bluetooth at the top."; "Your robot needs a software update before it can drive." (MTU); "Bluetooth is off. Turn it on, then tap Start."; "Allow Bluetooth for this app in Settings, then tap Start."; "Turn on Location to find your robot, then tap Start."; "The saved PIN does not work with this robot. Forget it in Bluetooth, then connect again."; "Tap Stop first, then open Bluetooth."; editor: "Buttons can't overlap.", "Keep buttons inside the screen.", "This is the biggest size." / "This is the smallest size." (`controlStartFailureMessage`, `GamepadEditNotices`).
- Fit: 800×360 one row with Start's word on all three; 640×360 one row on 4 BTN and Joystick (Start shows only ▶); 8 BTN still wraps at 640 (long CMD text, Arduino rule).
- Unchanged: packets, speed buttons 9/10/11, telemetry text, Start/Stop semantics ("Start control", "Emergency Stop", "Starting control"), tooltips, Back stopping control, pad cat artwork, the "Tap Start to drive" notice on a locked tap.
- Tests: `control_start_stop_test.dart` (capsule, 24 px gap, word vs ▶ by width, one row + 48 px at 800 and 640), `control_speed_panel_test.dart` (Speed level), `widget_test.dart`.
- Not yet verified on a real device. Still Lavender in the control pages: the speed panels (4 BTN Lo/Med/Hi menu, 8 BTN DRV/TRN), the Settings page, the Buttons sheet, the layout editor toolbar.

---

## 14. Shared Speed panel (4 BTN / 8 BTN) — DONE

Owner approved the mockup ("เริ่มทำเลย"): one panel for both pages, Lo / Med / Hi plus fine sliders, one shared speed. The follow-up idea, one "Gamepad" mode with "4 buttons" / "8 buttons", is section 15.

- Library check (github.com/Amornthep-ra/PB-BLE): `PB_GetDriveSpeed()` / `PB_GetTurnSpeed()` read LX / RX 0..100 "in 4BTN/8BTN" (README); `PB_GetSpeedLevel()` reads buttons 9/10/11 as 1/2/4; `PB_SpeedFromLevel()` maps 25/50/100. The library does not drive motors: sketches map the 0..100 values themselves. Before this change 4 BTN sent LX/RX = 0 and 8 BTN sent no level button.
- `lib/core/ui/control_speed.dart`: `ControlSpeed` (drive, turn 0..100), `ControlSpeedLevel` Lo/Med/Hi = 25/50/100 with buttons 9/10/11; the level sent is the one nearest Drive (<=37 Lo, <=75 Med, else Hi); `exactLevel` / `shortLabel` ("Med" or "60"); `ControlSpeedStore` keys `control_drive_speed` / `control_turn_speed`, Med at first, reads 8 BTN's old `gp8_*_speed` once.
- `lib/core/widgets/control_speed_panel.dart`: one 64 px row, `[Lo|Med|Hi]  Drive (-) slider (+) 50   Turn (-) slider (+) 50`; segments 52x42 in a 48 px box, -/+ 48 px (step 1, was 5 until `591eeac`; tooltips "Drive +1"), sliders 48 px tall; 734 px wide with -/+, 582 px without (below 734 px available); text scale clamped to 1.2. Picking Lo/Med/Hi closes the panel; sliders and -/+ keep it open.
- Placement (`GamepadToolbarDropdown.dropdownLeft`, `e1b327d`): left edge under the Speed slot when the panel fits from there to the toolbar row's right end, else centred on the toolbar row (inside the safe area + 12 px). Before, it was clamped to the right safe edge, so on the owner's phone (punch-hole camera) it sat flush right in one landscape and short of the edge in the other. `test/control_speed_panel_test.dart` adds 914×411 with a 60 px cutout on the left and on the right.
- Pages: both send LX = Drive, RX = Turn and the nearest level button; toolbar "Speed · Med" / "Speed · 60" (slot measured with "Speed · Med"); 4 BTN CMD pill shows the nearest level; 4 BTN presets save `speed` + `drive` / `turn` and old ones with only `speed` load as 25/25, 50/50, 100/100. Old cat tiles, DRV/TRN switcher and unused `cfgSpeed*` configs removed. `sendControlPacket` test seam on 4 BTN and 8 BTN.
- Fixed on the way: the open Speed pill's 1.5 px border made "Speed · Med" wrap (border now 1 px open or closed).
- Tests: `test/control_speed_shared_test.dart` (14), plus updates in `control_chrome_test.dart`, `gamepad_control_toolbar_test.dart`, `control_speed_panel_test.dart`.
- Note for users of custom sketches: in 4 BTN mode LX/RX are no longer 0 (they carry Drive/Turn as the README says).
- Not yet verified on a real device (slider drag feel, panel over the pad while driving).

---

## 15. Gamepad mode: 4 BTN + 8 BTN merged — DONE (on `main`)

Plan: `docs/GAMEPAD_MERGE_PLAN.md`. Owner approved "ตามที่แนะนำ" for D1–D5 (each layout keeps its own arrangement and Saved layouts; switch only in Settings; CMD text kept per layout; switching stops driving; Settings uses the 8 BTN cat art until it moves to the clean style). One commit per phase:

| Commit | Phase |
|---|---|
| `383be7c` | P0: parity tests on the old pages (`test/gamepad_variant_parity_test.dart`, fixture `test/fixtures/gamepad_variant_layouts.json`, regenerate with `--dart-define=UPDATE_GAMEPAD_PARITY=true`) + the plan |
| `3264000` | P1a: `GamepadPage` built from the 8 BTN page, per-layout settings in `GamepadVariantSpec` |
| `22bd7dc` | P1b: 4 BTN on the same page (~1,900 copied lines gone) |
| `7467d2f` | P2: Settings shows Gamepad + Joystick with a `[4 buttons \| 8 buttons]` choice |
| `63b8eeb` | P3: switching tests (`test/gamepad_variant_switch_test.dart`) |
| `1241e64` | P4: routes and Home build `GamepadPage`; `gamepad_4_button_page.dart` / `gamepad_mode_edit.dart` deleted; tests use `findGamepad(variant)` (`test/support/gamepad_finders.dart`) |

### Code
- `lib/features/gamepad/gamepad_page.dart`: `GamepadPage(variant:)`. Held buttons are one set of command letters; CMD letters, packets and the send loop are shared.
- `lib/features/gamepad/gamepad_variant.dart`: `GamepadVariant { four, eight }`, `GamepadVariantSpec` (button groups and their prefs / preset keys, layout key, 8 BTN's old half layouts, Saved layouts store, CMD text + measured sample, default layout, owner name, press limit) and the command letters / BLE buttons.
- Kept per layout because a user can notice them (options on the spec, candidates to unify later with the owner's OK): 4 = Saved layouts store the Lo/Med/Hi label and old ones load from it, a packet after the speed loads, whole-square taps in the editor, snap guides under the buttons; 8 = at most two presses at once (a third finger is ignored with a click), light tap before the buzz, edit toolbar buzz. (Near-collision warning and pinch-resize were here too; the same on every pad since section 26.)
- Made the same with no visible change: undo/redo clears the warning highlight, a drag redraws at once, reset clears held input; 4 BTN's clamp of a centre to the pad was dropped (layouts are fitted first).
- Internal names unchanged: `ControlMode.fourButton` / `eightButton`, `last_control_mode` values, routes `/gamepad-4-button` / `/gamepad-8-button`, mode-switch log sources, owner names `gamepad_4` / `gamepad_8`, every `gp4_*` / `gp8_*` key. **No user data migration.** New key `last_gamepad_mode` (the layout Gamepad offers when coming from Joystick).
- Names users see: `controlModeName` = "Gamepad · 4 buttons" / "Gamepad · 8 buttons" / "Joystick"; Settings section "Layout · Gamepad · 8 buttons".

### Verified
Parity tests (packets, CMD text, default layouts at 800x360 / 914x411 / 640x360, keys and payloads) pass after every phase; renders of both layouts (play + editor, 3 sizes) and Settings (3 modes, 4 sizes) are pixel-identical to before P4 (Settings changed on purpose in P2). `flutter test` 616 passing, `flutter analyze lib test` clean.

### Not yet verified on a real device
Settings → 4 / 8 buttons → Joystick and back; switching while driving (Start needed again, robot stays connected); each layout keeping its arrangement and Saved layouts; three fingers on 8 buttons.

### Next
- PR #2 leftovers (spacing `4b8276d`, editor commits) now port once, into `gamepad_page.dart` (+ Joystick).
- Settings, Buttons sheet and the editor toolbar are still Lavender; the Gamepad tile gets its own art when Settings moves to the clean style.

---

## 16. Settings page (`lib/features/gamepad/control_mode_settings_page.dart`) — DONE (clean style)

Owner approved "ตามที่แนะนำ" (S1 grey-disc Back like the BLE page, S2 Material icons in grey wells, S3 short hints, S4 ink for the picked mode).

- Before (Lavender): black/pink cat Back (50 px), "Settings" in a glowing violet pill, violet section tabs with 13 px white text (about 4.0:1 contrast), four paw decorations behind the page, cat art icons (Gamepad borrowed the 8 BTN art), violet selection, titles without hints, sizes off the token scale.
- Now:
  - `cleanAppBar` with `CleanBackButton` and "Settings" (56 px bar when the screen is under 650 x 900, else 64). Back still goes through `PopScope`, so it returns the picked mode as before.
  - `CleanSectionLabel` "CONTROL MODE" / "LAYOUT"; the layout label names the mode in a `CleanChip` ("Gamepad · 4 buttons", "Joystick"). The control mode label carries an invisible chip so both labels are the same height and the two columns' cards start level (test).
  - Control mode card: Gamepad row (`sports_esports`, "Hold a button to drive.") with the `[4 buttons | 8 buttons]` bar under it, a hairline, Joystick row (`control_camera`, "Move the joysticks to drive."). Rows are 64 px+, picked = 24 px ink ring with a tick. The bar is the Speed panel's Lo/Med/Hi style: grey well, picked = ink pill with white text, the remembered layout while Joystick is picked = white pill; each half takes taps over its full 48 px, the pill drawn inside is 42 px.
  - Layout: `CleanNavRow` Edit layout (`dashboard_customize`, "Add, move and size your buttons.") and Saved layouts (`bookmarks`, "Save your buttons. Use them again later."). Edit layout's icon is not the four-arrow one from the plan: next to Joystick's `control_camera` the two looked the same.
  - Kept: two columns from 600 px of content and text scale <= 1.3, else one column (layout first in landscape or at large text); all behaviour (Edit layout / Saved layouts for another mode switch there, last Gamepad layout remembered); semantics labels used by tests ("Back", "Gamepad, selected. …", "4 buttons").
- Removed from the page: `lavender_glass` import, cat Back image, paws, `_CatSettingsTile`, `_SettingsSection`, `_SettingsHeader`. The `AppAssets.settings*` images are no longer used by any page (left in `assets/` for now).
- Tests: `control_mode_settings_responsive_test.dart` now also checks 48 px Back / mode rows / layout rows and level cards at 5 sizes x 3 text scales; `widget_test.dart` follows the new labels.
- Not yet verified on a real device.

---

## 17. Edit layout (layout editor) — DONE (clean style)

Owner approved "ตามที่แนะนำ" (E1–E4; D1 Done keeps its word, D2 Reset asks, D3 12 px top edge later, D4 no layout name on the page). Branch `edit-layout-clean`, one commit each: `8c49562` (E1), `2a19094` (E2), `12a5cb6` (E3), `3945a29` (E4); after the branch review (Opus subagent): `352e5dd` (tip came back only after a drag ended normally: a drag cut off by Lock or Done kept it hidden; now Done, Lock and Delete clear the drag state) and `fd4646d` (Reset question fits Joystick).

- Before (rendered 800×360, 914×411, 640×360, text ×1 and ×2): ten violet glass pills (36 px tall, 52–79 px wide by screen) with seven icon colours and no words, Done a tick like the rest, Reset next to Redo with no question; Grid off looked like on; disabled tools almost invisible (35 % ink × 0.5); the tip was Lavender, 12.5 px, "Tap a control to select it · Long-press a tool to see its name", and covered the top 36 px of the pad (y 62–96 at 800×360, touching ↑'s selection); the selected control glowed neon cyan `#00F0FF` (≈ 1.3:1 on the canvas) with a dashed cyan circle, almost invisible on Joystick.
- Now:
  - **Toolbar** (`gamepad_edit_toolbar.dart`): `GamepadEditDoneButton` = ink capsule "✓ Done" (48 px ✓ circle when narrow); `GamepadEditToolButton` = 44 px white disc, hairline, ink icon, 48 px slot taking taps over the whole slot; Delete red; active (Grid on, locked) = ink ring on grey; disabled = `inkMuted`. Groups [Done] [Buttons] [Lock − +] [Grid] [Undo Redo] [Reset Delete], gaps `roomyGaps` 6 / 16 px, else `tightGaps` 4 / 10 px, else Done drops its word. Fits one row with the word at 640×360 (Roboto), at text ×2 the ✓ only. Slot height comes from `GamepadToolbarLayout.calculate` as before, so the editor pad still equals the driving pad. `GamepadToolIconPill` removed.
  - **Reset** asks: "Put everything back?" / "Everything goes back to where it started.", red Reset + Cancel (`showCleanConfirmDialog`). Undo still works after.
  - **Tip** (`gamepad_edit_hint.dart`): white card, hairline, grey icon, 13 px ink text; "Tap a button to pick it." (Joystick: "Tap a joystick or button to pick it."), then "Drag to move it. Tap − or + to change size."; fades out while a control is dragged (Gamepad `_editDragging`, Joystick `_dragCount > 0`). 227–313 px wide instead of 400 px.
  - **Selection** (`GamepadEditSelectionVisual`): solid 2.5 px ink ring (`GamepadTouchAreaOutline`) on the control's whole box, outside the 1.03 selected scale, on both pages; no shadow (a box shadow greyed the control under it). Warnings keep the red glow / ring. The dashed painter is gone.
- Unchanged: tool order, tooltips and semantics labels, sizes and behaviour of every tool, the pad, the grid, the Arduino-facing data.
- Tests: `gamepad_toolbar_responsive_test.dart` (groups and gaps; Done word at 800 and 640, ✓ at 640 text ×2), `gamepad_edit_layout_test.dart` (Reset asks; Cancel keeps; sheet Done scoped to the sheet), `control_chrome_test.dart` (new words, tip fades while dragging and comes back after a drag cut off by Lock or Done), `widget_test.dart` (ink ring, red warning).
- Known limit: below about 546 px of toolbar width (smaller than the 640×360 minimum) the row would overflow; the old toolbar also stopped at 48 px slots.
- Still Lavender in the editor: the Buttons sheet it opens (next candidate).
- Not yet verified on a real device.

---

## 18. Saved layouts (dialog + name dialog) — DONE (clean style)

Owner approved "ตามที่แนะนำ" (D1 words Use / Save here / Delete, D2 Delete asks, D3 keep a centred dialog). Branch `saved-layouts-clean`: `80aea29` (dialog), `de1b74f` (name dialog + words), `f3a0e08` (Delete asks), `5bb6b74` (keyboard), `0df131c` (tests), `82d7a98` (fixes from the Opus branch review: one action at a time so two quick Use taps cannot close the control page, plainer words, name dialog cannot get stuck).

- Before (rendered 800×360, 914×411, 640×360, 411×914, 1280×800, text ×1 / ×2): Lavender glass, title "Presets" while Settings says "Saved layouts"; below 600 px of height (every phone held sideways) Load / Replace / Save / Clear were 24×22 px icons with no words; Saved / Empty pills in 8 px text; text ×2 overflowed 19 px; 3.5 of 5 slots showed; Clear deleted at once; "Rename Preset" showed red "Enter a preset name…" before typing and the keyboard covered the field and Save sideways (field y 142–190, keyboard from y 160 at 800×360).
- Now:
  - **Dialog** (`control_preset_dialog.dart`): ink 32 % backdrop, white card (max 560 px), header = `CleanIconWell(bookmarks)` + "Saved layouts" (+ "Save your buttons. Use them again later." when the dialog is 480 px+ tall) + `Close`. Rows: number in a 32 px circle (ink when saved), name or grey "Empty", word pills Use (ink) / Save here / Delete (red word); an empty slot has Save (ink). Pills are 40 px drawn in a 48 px tap slot. One line from 440 px × text scale, else buttons go under the name (portrait, text ×2). The list scrolls; sideways it shows 4.5 rows. Only Use shows a spinner; one action at a time in the whole dialog. Words in `ControlPresetText`.
  - **Name dialog** (`layout_name_dialog.dart`, `showLayoutNameDialog`; the old `showCatPresetNameDialog` is gone): "Name this layout", hint "For example: Race day", helper "Letters, numbers and spaces.", 24 letters max, Cancel / Save pills; Save waits for a name; errors only after typing: "Type a name.", "Use only letters, numbers, spaces, - and _.", "Add a letter or number.". It sits above the keyboard; under 230 px of room it is one row (field with "Name this layout" as hint, Cancel, Save), the field keeps focus across the switch (GlobalKey), as the PIN dialog does.
  - **Delete** asks: "Delete this layout?" / "\"<name>\" will be deleted. You cannot get it back.", red Delete + Cancel (`showCleanConfirmDialog`).
  - A saved layout without a stored name (older app) shows "Layout N" (was "Preset N").
- Unchanged: what is saved and where (`gp4_preset_N`, `gp8_preset_N`, `joy_preset_N`, same JSON), five slots, the name rules, the flows from the toolbar and from Settings.
- Tests: `saved_layouts_dialog_test.dart` (5 sizes × text ×1 / ×2: every button ≥ 48 px, no overflow, all slots reachable; 4 slots show sideways; name field / Cancel / Save above the keyboard and ≥ 48 px; focus kept; two quick Use taps), `control_preset_slots_test.dart` (Delete asks, Cancel keeps), `widget_test.dart` (dialog flow, name dialog waits for typing). Renders: `build/presets_review/before` and `after` (not committed).
- Found while rendering: with the keyboard up at 640×360 and text ×2 the Gamepad pad behind the dialog threw "BoxConstraints has NaN" in `CircularHoldDetector`. Fixed in section 19.
- Not yet verified on a real device.

---

## 19. Pad with no room / keyboard over the control pages — DONE

Owner approved "ตามที่แนะนำ" (A: guard the size maths, B: control pages do not shrink for the keyboard). Commits `7d217ad` (A), `2ec3a7b` (B), `b7079dd` (test of the default layouts).

- Cause: the control pages' `Scaffold` shrank for the keyboard (default `resizeToAvoidBottomInset: true`). The PIN dialog opens by itself on the control page with `autofocus`, and Flutter sets `IME_FLAG_NO_FULLSCREEN`, so a landscape keyboard really squeezes the page. When the pad reached **0 px** tall, `_eightDefaultLayout` did `btn / s` and `y / h` with 0 / 0 → NaN size → NaN diameter → assertion; 4 BTN placed its buttons at a NaN y with no error; Joystick showed no error.
- Before (sweep of 4 BTN / 8 BTN / Joystick × 640×360, 732×412, 800×360, 914×411 × text 1 / 1.3 / 1.5 / 2 × keyboard 0 / 150 / 200 / 250): every error row had a 0 px pad. 8 BTN failed at 640×360 text ×2 with keyboard ≥ 150, at text 1–1.5 with 250, at 732×412 text ×2 with ≥ 200, at 800×360 text ≥ 1.3 with 250.
- Now:
  - A: `_LayoutPadPanel` and `_EditablePadPanel` draw nothing for an empty pad (edit mode keeps its last real `_panelSize`); `_fitLayoutToPanel` returns the layout unchanged for an empty pad; the 4 BTN / 8 BTN default layouts use `_padFraction` (0.5 for a zero side) and size 0.30 when the pad unit is 0.
  - B: `GamepadPage` and `JoystickPage` set `resizeToAvoidBottomInset: false`; the dialog's keyboard covers the pad, which keeps its size and place (e.g. 8 BTN at 800×360 with a 200 px keyboard: pad 784×292 instead of 784×92).
- Unchanged: BLE packets, button IDs, telemetry, saved layouts. Renders without a keyboard are pixel-identical before/after (`build/pad_nan/before`, `after`, not committed).
- Tests: `control_short_pad_test.dart` (4 BTN / 8 BTN / Joystick at a 0 px pad: no exception, no NaN box, buttons back inside the pad when there is room; pad keeps its rect under a 200 px keyboard; 4 BTN / 8 BTN default layouts finite at 640×0, 0×360, 0×0).
- Found by the Opus branch review, not fixed (pre-existing):
  - The editor on a very short pad (Joystick under 32 px, NaN on a 0 px Joystick pad, 4 / 8 BTN drag under 16 px): fixed in section 20.
  - A button held when the pad drops to 0 px is unmounted without a release (same as any unmount; now only on a window resize).
- Not yet verified on a real device.

---

## 20. Layout editor on a pad too short for a control — DONE

Owner approved "ตามที่แนะนำ" (A–C plus D). Commits `cef6558` (A), `b97b138` (B), `345ed38` (D), `fd6feee` and `67ba379` (tests).

- Before (review with a temporary harness, 640 px wide window):
  - Joystick Edit threw `ArgumentError` whenever the editor's pad was under 32 px: text ×1 with a window of 84 px or less (pad 0–28 px), text ×2 with 164 px or less (pad 0–30 px). Cause: the control's diameter is capped at `max(0, h − 32)`, so `clamp(16 + half, h − 16 − half)` had max < min.
  - Joystick with the face buttons on, Edit on a 0 px pad: `buildDualClusterDefaultLayout` and `_fitToPanel` divided by 0, NaN went into the layout, and the next save failed in `jsonEncode` (nothing saved). The pad still showed finite spots, so nothing looked wrong.
  - 4 / 8 BTN: a button on a pad under 16 px is 0×0, so a drag cannot start there; a drag that goes on while the pad shrinks to 10 px threw `ArgumentError` (`safeEdgePad` 12: min 4, max h − 12).
  - Joystick Edit on a 14 px pad stored all four face buttons on one spot (0.72, 0.5); they stayed stacked after the window grew.
- Now:
  - A: `GamepadEditMetrics.clampCentre(value, min, max)` gives the middle when max < min (what `fitLayout` already did). Used by the Joystick editor's build and drag (`_EditableJoystick`, `_EditableButtonItem`) and the 4 / 8 BTN drag.
  - B: the face buttons' default layout uses 0.5 for a zero side and a 0.40 size when the pad unit is 0; the Joystick size mapping skips 0 / 0; `_fitToPanel` returns the layout unchanged for an empty pad; the Joystick pad with no room keeps its `ControlInputGate` but draws no controls and keeps the last real `_panelSize` (as the 4 / 8 BTN pads do since section 19).
  - D: Joystick Edit writes the fitted spots back into the layout only when the pad's shorter side is at least 80 px (16 + 48 + 16: one pressable control inside the editor margin). Below that the saved layout stays and only what is drawn is fitted.
- On a 30 px editor pad (640×164, text ×2) the editor now opens without an error; the sticks are 0 px and only their small "Y-" labels show (before: the red error screen).
- Unchanged: BLE packets, button IDs, axes, telemetry, saved layout format. Renders at 914×411 (Joystick, 4 BTN, 8 BTN, drive and Edit), 640×360 Joystick Edit and 640×360 text ×2 are pixel-identical before/after (`build/short_pad/before`, `after`, not committed).
- Tests (`control_short_pad_test.dart`): `clampCentre`; face-button default layout finite at 640×0, 0×360, 0×0; Joystick Edit with the editor's pad 0 / 14 / 30 / 86 px, then room again: no exception, no NaN box, no two face buttons overlapping, finite saved JSON after a drag and Done; 4 / 8 BTN drag while the pad shrinks to 10 px. All fail on the old code.
- Branch review (fresh Opus subagent): the fixes hold; no inverted clamp or division by a zero side is left on the build, drag, fit, default-layout or preset paths. It also raised:
  - The 80 px threshold might still let face buttons stack on an 80–87 px pad. Measured: not so. Edit at every Joystick pad height from 0 to 184 px (text ×1 and ×2), then room again, leaves at least 8.7 px between face buttons, so 80 px stays.
  - Not fixed (pre-existing, waits for the owner): size − / + and pinch still call `clamp(min, max)` with min > max on a short pad: Joystick `_adjustSelectedSize` and pinch when the pad's shorter side is under about 133 px (sticks) or 121 px (face buttons), 4 / 8 BTN size − / + and pinch when the pad unit is under 60 px. Found by reading the code, not yet run.
  - Not fixed (low risk): the Joystick pad with no room now unmounts its controls like 4 / 8 BTN; a stick or face button held at that moment is not released (no `onPanEnd` / release on dispose). A guard would be `resetInputState()` when the pad first goes empty.
- Not yet verified on a real device.

---

## 21. Pad buttons and joysticks (clean style) — DONE

Owner approved "ตามที่แนะนำ" (D1 direction B "ink key", D2 disc 86 % of the box, D3 accent while held, D4 no dark mode now, D5 delete the cat PNGs, D6 no rim chevrons) and asked again to delete the PNGs. Branch `pad-style-clean`: `bbdad69` (face), `15ab4f2` (4 / 8 BTN), `6b3e717` (Joystick face buttons), `0de1eed` (sticks), `2bc2499` (PNGs deleted).

- Before (rendered 914×411 and 640×360, text ×1 / ×2, drive and Edit): 8 dark neon "cat" PNGs (1024 px, 8.1 MB) in 8 glow colours; the visible disc was ~72 % of the touch box and off-centre (ears, tail), e.g. 8 BTN at 640×360 text ×2: 48 dp box, ~35 dp disc, ~14 dp arrow; pressed = 20 % brighter + coloured glow that hardly showed on the canvas; locked = muddy grey-brown; sticks were vector but Lavender (violet / pink rims), so the Joystick page mixed two styles.
- Now:
  - `lib/core/ui/pad_button_face.dart`: `PadGlyph` (↑ ↓ ← → △ ○ ✕ □), `PadButtonFace` / `PadButtonPainter` (ink disc with a slight top light and a soft shadow, white symbol, stroke 7.5 % of the box; held = accent `#2F6BFF`, no shadow), `kPadButtonDiscFraction` 0.86, `kPadButtonPressedScale` 0.96, `PadControlColors` (every pad / stick colour in one place for a later dark set).
  - 4 / 8 BTN: `GamepadPadHoldButton` (was `GamepadImageHoldButton`) and the editor's `_EditableButton` draw the face; `GamepadButtonSpec` has a `glyph` instead of an asset path. Joystick: `_JoyPressHoldButton` (was `_JoyImagePressHoldButton`) and `_EditableButtonItem` likewise. The Buttons sheet tiles (`GamepadControlChoice.glyph`) show the same face; the sheet itself is still Lavender.
  - Sticks (`joystick_view.dart`): grey well base with a hairline, lighter travel area, cross guides (an axis-locked stick shows its axis line), ink knob that turns the accent while dragged (`JoystickView.knobKey`); Y- / Y+ / X- / X+ chips grey with inkSoft text (5.2:1). `JoystickTheme` keeps only the geometry (size 200, knob 60); the unused knob / base image options are gone.
  - Contrast: disc edge vs canvas 16.9:1, symbol 18.2:1, white on accent 4.5:1.
- Unchanged: send values, button IDs and names, packets, axes (Y- up), the △ ○ ✕ □ symbols, CMD / DRV / TRN / X / Y text, touch boxes and hit-testing (`CircularHoldDetector`), saved layouts, haptics, the locked look (`ControlInputGate`), the editor's selection ring on the touch box (now 3–7 dp outside the disc).
- Tests: `pad_button_face_test.dart` (colours idle / held, 86 % disc, every symbol, 48 dp and 0 size), `joystick_values_kept_test.dart` (X / Y for 7 drags × 4 sizes × 3 axis locks follow the old maths; passes on the old and the new code), `hold_button_reset_test.dart` uses `kPadButtonPressedScale`, `joystick_send_test.dart` finds the knob by key; image precaching removed from five tests. Renders: `build/pad_style/before`, `after` (not committed).
- Seen in the renders, not changed (layout, pre-existing): at 914×411 the Joystick editor's default △ sits under the tip card's right end; at 640×360 text ×2 the right stick's X+ chip is under ○. The bigger disc makes these easier to see.
- Not yet verified on a real device (sunlight, feel of the held colour, Android text scale).

---

## 22. "Tap Start to drive" hint — DONE

Plan: `docs/START_HINT_PLAN.md`. Owner approved "ตามที่แนะนำ" (H1–H4, 2 s, two expanding rings, point at Bluetooth with no robot). Branch `start-hint`: `ff66d85` (plan), `69e5655` (H1), `13b1d2d` (H2), `d82f80b` (H3), `21b8735` (H4).

- Before: a tap on the locked pad always said "Tap Start to drive." (3 s + 0.2 s slide), also with no robot, where Start then failed with "Connect your robot first…" (two messages before the child knew what to do); each new tap slid a new card in (flicker, and it stayed up); nothing on Start or Bluetooth showed where to tap; no haptic.
- Now (`ControlPageMixin.showStartFirstNotice`):
  - H1: robot connected (`BleManager.isConnected`): "Tap Start to drive." (info). Not connected: `controlStartFailureMessage(state)` (Bluetooth style), the same words Start would fail with.
  - H2: `lib/core/widgets/control_attention_ring.dart` (`ControlAttentionSignal`, `ControlAttentionRing`): two rings grow 2 → 8 px out of the control's rounded shape and fade, 1 s; with animations off one still 3 px ring for 1 s. Drawn in the root overlay at the control's rect (the app bar clipped it when drawn in place), `IgnorePointer`, the child's tree is untouched. Start rings green (`startColor`), the Bluetooth badge accent blue; `ControlPageMixin.startAttention` / `bluetoothAttention`, `withBluetoothAttention(badge)` on both pages.
  - H3: "Tap Start to drive." stays 2 s (`startHintDuration`); the Bluetooth wording keeps its 5 s (52 letters, read to the end). `showGamepadTopNotice` with the same message and style while its card is up keeps the card and restarts its time (no slide-in). `hideGamepadTopNotice()` from `startControl` and the badge's `_openSheet` (also LineSonic's badge, where nothing is up).
  - H4: `HapticFeedback.lightImpact` on each locked tap.
- Unchanged: packets, button IDs, telemetry, Start / Stop, the locked look, every other notice and its time.
- Tests: `control_attention_ring_test.dart` (shows ~1 s around the control, same rect, taps go through, still ring with animations off, a second ping restarts; 8 BTN and Joystick ring Bluetooth with no robot and Start when connected), `control_start_stop_test.dart` (Bluetooth wording with no robot on 4 BTN and Joystick; one card for repeated taps, gone 2 s after the last; Start and Bluetooth take it away; one light haptic). Renders 914×411 / 640×360, text ×1 / ×2, connected and not: `build/start_hint/before`, `after` (not committed).
- After the branch review (fresh Opus subagent, no bugs found): no hint or ring while Start is already on its way (`startInProgress`); the ring is dropped when the screen changes size (it was measured once); tests for a notice shown again while it slides out, leaving while the ring shows, and a new screen size. Left as is: a stale Bluetooth failure reason ("Bluetooth is off. …, then tap Start.") still rings Bluetooth (same words Start shows); a kept card keeps its first position (rare).
- Not yet verified on a real device (ring visibility in sunlight, haptic strength on Android).

### Follow-up: Start with no robot connected — DONE
Plan: `docs/START_FAIL_HINT_PLAN.md`. Owner approved "ตามที่แนะนำ" (S1–S3, S4 Start stays tappable). Branch `start-fail-hint`: `7ea6287` (plan), `91ecf3d` (S1 + S2), `6c1eae2` (S3).

- Found while checking: Start with no robot connected reconnects to the last robot by itself (`acquireControlForStart` → `autoConnectLastDevice`, spinner up to 8 s). Only with no last robot, or when that fails, does it show the failure wording.
- Before: a failed Start showed "Connect your robot first. Tap Bluetooth at the top." in a red error card with nothing ringed; a locked-pad tap with no robot pointed at Bluetooth even when Start alone would reconnect.
- Now:
  - `controlStartFailureNeedsBluetooth(state)` (next to `controlStartFailureMessage`): true for "Connect your robot first…" and the PIN mismatch ("Forget it in Bluetooth"), false for Bluetooth off, permission, Location and the software update.
  - `ControlPageMixin.showStartBluetoothNotice(failed:)`: a failed Start that points at Bluetooth shows the Bluetooth-look card (not red) and rings the badge; the others stay red, no ring. The locked-pad tap uses the same rule for its ring.
  - Locked-pad tap: "Tap Start to drive." and Start rings when a robot is connected **or** a last robot is known (`state.lastDeviceId`); Bluetooth only with neither.
- Unchanged: the connect flow, all wording, notice times.
- Tests (`control_attention_ring_test.dart`): the rule; Start failing with no robot (Bluetooth look, badge rings) and with Bluetooth off (red, no ring) on 8 BTN and Joystick; a locked tap with a last robot known rings Start. Renders: `build/start_fail/before`, `after` (not committed).
- After the branch review (fresh Opus subagent, no bugs): a locked tap pointed back at Start right after Start had failed to reach the last robot (or the saved PIN was rejected), a loop. The page now remembers its own failed Start (`_startFailed`, cleared by a Start that works or any connection change) and then points at Bluetooth. Tests added for that, the PIN-rejected failure (Bluetooth look + ring), an unknown reason and a red reason combined with a PIN outcome. Left as is: busy / timeout reasons (`ble_busy_in_control`, `management_timeout`, `secure_control_required`) fall under "Connect your robot first…" and now ring Bluetooth (that wording was already used for them on `main`); a stale "Bluetooth is off" from the Bluetooth sheet makes a locked tap show it with no ring.
- Not yet verified on a real device (Start reconnecting to the last robot, then the hint when it cannot).

---

## 23. LineSonic pages (menu, PID Tuning, Read Sensor) — DONE (clean style)

Plan: `docs/LINESONIC_CLEAN_PLAN.md` (findings F1–F16 with renders). Owner approved "ตามที่แนะนำ" (D1 send bar fixed at the bottom, D2 one Presets dialog like Saved layouts, D3 ↑ ↓ visible with Duplicate / Delete in ⋯, D4 keep KP / KD / CheckSum / SUM / SW1, D5 keep speed chips 0–100, D6 Reset board asks nothing, D7 step settings show whenever a mode is set, D8 Auto interval as 0.1 / 0.2 / 0.5 / 1 s). Branch `linesonic-clean`: `ab90ba6` (plan + send-text test), `77822ba` (L1 menu), `7780aed` (L2 sensor), `9360e0b` (L3 + L4 PID frame and step card: one commit, the old step header did not fit the new card on its own), `d5ed523` (L5 Undo and preset questions), `3e3bc76` (L6 messages), L7 (cleanup, this section).

- Before (main @ `1955cd6`, rendered 914×411, 640×360, 411×914, a tall 411, text ×1 / ×2): three Back buttons (cat PNG on the menu, plain chevrons 56×44), four palettes (Lavender glass cards, Material purple, own blue / green / teal / red), PID step cards painting a band across the screen, 40×40 step actions, 37×28 speed chips, 32 px segments, switches at 65 %, 10–11 sp text, "Add Step" floating over the fields in landscape, Send buttons off screen after the steps, a 34 px overflow at text ×2, no Undo, no question before a preset replaced steps, words like "Mission Timeline", "BLE not connected", "Command not sent: notConnected".
- Now:
  - `lib/features/linesonic/linesonic_chrome.dart`: `lineSonicAppBar` (cleanAppBar, round Back, title left; the Bluetooth badge drawn as the control toolbar's white pill through a one-item `GamepadControlScope`, short wording when Back + title + badge do not fit), `LineSonicBody` (scrolled hairline), `lineSonicGutter` (20 px, content centred at 560), `LineSonicSegments<T>` (48 px choices in a grey well), `LineSonicFieldLabel`.
  - Menu: "TOOLS" + two `CleanNavRow`s, like Home.
  - Read Sensor: one card with Read now, Auto: on / off and "Auto reads every 0.1 s … 1 s"; sensor tiles (big number, level bar only on the 0–100 scale), "LIGHT (0–100)" or "RAW NUMBERS" with "SUM n"; LOG card with "Read last reply" (was Read (force)).
  - PID Tuning: "PRESETS" row → `showControlPresetDialog(title: 'Presets', …)` with 10 slots (Use / Save here / Delete) and `showLayoutNameDialog(title: 'Name this preset', …)`; "STEPS n of 20"; white step cards (chip coloured by how the step ends, ↑ ↓ ⋯ Show / Hide at 48 px, the header wraps at large text); 48 px fields, chips, segments and switches; "Add step" and "BOARD" (SW1, Reset board) in the list; Send PD + speed / Send all in a bar fixed at the bottom (stacked at large text on a phone).
  - Undo after Delete step (`_pendingDeleted`, disposed when the snack bar closes or with the page); questions before Use, Save here over a preset with steps, Delete preset.
  - Every message in `cleanSnackBar`, plain words; a new message replaces the one on screen.
  - Shared, defaults unchanged for the control pages: `showControlPresetDialog` and `showLayoutNameDialog` take `title` / `hint`; `cleanSnackBar` takes an optional action (`persist: false`, so Undo still times out).
  - Removed: `portrait_background.dart`, `cat_back_button.dart`, `assets/icons/HomeUnified/LineSonic-*.png`, the PID `AlertDialog` name dialog (`492d29d` was already on `main` as `736d2b8`; the clean name dialog owns its field).
- Unchanged (owner rule 1): `linesonic_protocol.dart`, every command and its text, cooldowns, the traffic-mode claim, Auto's stop and lifecycle rules, saved keys and JSON (`showOptions` is still written; old data loads). `test/linesonic_send_text_kept_test.dart` pins the exact `SEQ=` / `SEQPD=` / `SW1=1` / `RESET=1` / `SENS=1` text recorded on `main` before the work.
- Tests: `linesonic_send_text_kept_test.dart`, `linesonic_pid_clean_test.dart` (Undo, the three questions and Cancel, cards inside the gutter, 48 px at ×1 / ×2), LineSonic tests updated for the new words, `widget_test.dart` (clean Back, canvas, no images on the three pages). Renders: `build/linesonic/before`, `mock`, `after_l1`, `after_l2`, `after_l4` (not committed).
- Not done here: `lavender_glass.dart` and `cat_glass_popup.dart` stay, the Buttons sheet (`gamepad_controls_sheet.dart`) and `control_background.dart` still use them. `assets/Back.png` stays (`gamepad_appbar_controls.dart` still points at it).
- Seen, left as is: at 640×360 the send bar takes 64 px of the screen (planned trade-off, D1).
- After the branch review (fresh Opus subagent, no crash or data-loss bugs; owner rules hold): the Undo snack bar outlived the page (Back left a dead Undo on the menu), Undo after Use preset put an old step into the preset's steps, and step ids repeated after Undo + Add step. Fixed: the PID page has its own `ScaffoldMessenger` (its snack bars go with it), Use closes a pending Undo, ids come from a counter that only goes up. Tests for each. The three nits it listed were fixed after the merge (owner asked), see below.
- Nits fixed (branch `linesonic-nits`): `showControlPresetDialog(confirmUse:)` asks before Use starts spinning, and Cancel keeps the Presets dialog open (the control pages pass nothing, so they are unchanged); "Save here" when saving is off says "Saving is off. Your saved steps could not be opened."; the Presets row says 'From "X", with changes' once the steps differ from the preset (folding a card is not a change) and 'Using "X"' again if they match. The row rebuilds only when those words change.
- Review of the nits (fresh Opus subagent): no bugs; two Use taps in one frame opened two questions and Use's pop closed the wrong one. The dialog now asks one question at a time (`_confirming`). Left as is: the "Saving is off" snack bar shows dimmed under the Presets dialog; "5" → "05" counts as a change.
- 721 tests passing (the earlier 720 counted two temporary render harnesses).
- Not yet verified on a real device (keyboard over the fields with the send bar, the badge pill, Undo timing).

---

## 24. Buttons sheet (clean style) and the end of Lavender Glass — DONE

Plan: `docs/BUTTONS_SHEET_CLEAN_PLAN.md` (findings F1–F7 with renders). Owner approved "ตามที่แนะนำ" (D1 words "On pad" / "Hidden", D2 no hint below 480 px tall, D3 delete the unused PNGs, D4 remove Kanit). Branch `buttons-sheet-clean`: `55eafba` (plan), `8cc058d` (B1 sheet), `3229704` (B2 Lavender files), `5de21a6` (B3 PNGs), `92b5063` (B4 Kanit), B5 (this section).

- Before (rendered Gamepad and Joystick groups at 914×411, 640×360, 411×914, text ×1 / ×2): lilac glass with a blur, violet handle, tint, border and ✓ / ⊕ icons, violet joystick icons, a violet Done, the Kanit title; on / off shown only by the violet tint and a 24 px icon; 640×360 ×2 showed 2 tiles.
- Now (`lib/core/widgets/gamepad_controls_sheet.dart`): white sheet with a hairline, grey handle, ink 32 % barrier; header "Buttons" + hint "Tap to show or hide one. Undo brings it back." + ink "Done" (48 px); below 480 px tall the hint and header icon are left out, at large text the icon is. Tiles: on the pad = white, 1.5 px ink border, "On pad" ink pill; hidden = grey, symbol faded, "Hidden" grey pill; joystick choices in a grey `CleanIconWell`. Words in `GamepadControlsText`. Same height rule, columns, choices, ids, toggling, Undo and screen-reader words. 640×360 ×2 now shows 3 tiles.
- Removed: `lib/core/ui/lavender_glass.dart`, `lib/core/widgets/cat_glass_popup.dart` (`control_background.dart` reads `CleanPalette.canvas`, the same colour); 18 PNGs no code showed (~14 MB: `assets/icons/AppBar/` control_start / stop / speed / speed_low / medium / high, speed_panel_*, speed_slider_thumb, speed_value_cat; `assets/icons/settings/`; `assets/icons/control_mode_*`) and their `AppAssets` names; the Kanit font (pubspec, 4 files, the tutorial test's loader). Kept: `Back.png`, `Settings.png`, `control_ble.png`, `control_cmd.png`, `HomeUnified/`.
- Unchanged (owner rule 1): no BLE, button id, name, symbol or layout change.
- Tests: `gamepad_controls_sheet_test.dart` (state words, no overflow at ×2 on 640×360 and 411×914, the hint only on tall screens), `gamepad_edit_layout_test.dart` finds "Hidden" tiles; 725 passing. Renders: `build/buttons_sheet/before`, `mock`, `after` (not committed).
- Branch review (fresh Opus subagent): no bugs; no deleted asset is referenced anywhere (lib, test, tool, android, ios, splash / launcher-icon config) and the pubspec asset list is valid. Left as is (same as before): the sheet's height cap leaves out its 56 px padding (the route still keeps it on screen); a tap in the 16 px band around the card does not close it.
- Not yet verified on a real device.

---

## 25. Unused UI code removed (structure clean-up, step 1) — DONE

Owner asked for a structure review (2026-12-03) and approved its steps in order: (1) remove unused code, (2) one layout editor shared by Joystick and Gamepad, (3) reading / saving layouts in one shared place. Step 2 is done (section 26); step 3 is done (section 27). Branch `remove-unused-ui`.

- Removed: about 1,470 lines that nothing reachable from `main()` uses: `gamepad_cat_controls.dart` and its test; the old hold / tap / command card widgets in `gamepad_components.dart`; `GamepadEditMoreButton`, `GamepadModeSelector`, `GamepadSizeToolPill` in `gamepad_appbar_controls.dart`; the old editable panel, shell, grid painter, gesture controller and 4-button default layout in `gamepad_edit_shared.dart`.
- Only deletions: no look, behaviour, BLE or saved data change.
- Left on purpose: helpers in `core/ble` that only tests call (check each one first); `Back.png`, `Settings.png` (2.4 MB; still referenced in code through `AppAssets`, but the toolbar no longer draws them: remove the references first) and 8 icons in `assets/icons/HomeUnified/` no code uses. Both need before / after renders.
- Branch review (fresh Opus subagent): no bugs, nothing deleted is still referenced; its handoff notes are fixed.

---

## 26. One layout editor for Gamepad and Joystick (structure clean-up, step 2) — DONE

Owner approved `docs/EDITOR_MERGE_PLAN.md` "ตามที่แนะนำ" (D1 merge first with nothing visible changed; D2 then the same behaviour on every pad; D3 edge margins stay). Branch `editor-merge`, one commit per step (E0–E5).

- **Where things are now** (all in `lib/core/widgets/`):
  - `editable_pad_control.dart`: `EditablePadControl`, the one draggable control (button or stick). It replaced three copies.
  - `pad_edit_rules.dart`: `PadEditRules`, what differs per pad (edge margins, size limits, drawn size), and the shared fit / free spot / resize maths. Gamepad's rules come from `GamepadVariantSpec.editRules`, Joystick's are `kJoyEditRules`.
  - `pad_layout_editor.dart`: `PadLayoutEditor`, the layout being edited: selection, lock, add / remove, reset, undo / redo. No BLE and no storage inside.
  - The pages keep what they send, their default layouts, which controls exist and their saved keys.
- **Changed for the user** (E4), the same on 4 buttons, 8 buttons and Joystick: two fingers resize the selected control; a dragged control moves onto the pad's centre lines and in line with other controls within 5 px, with a yellow line; while the Grid is on, the grid and the centre lines are used instead of other controls; only a real overlap warns; Undo also undoes Lock.
- A control does not move for a drag of up to 5 px off a line it is on (default layouts are lined up); that is what D2's 5 px means. If the owner finds it sticky, lower `PadEditRules.snapPx`.
- Found here, fixed in section 27: a move cut off by Lock or Done was lost.
- Branch review (fresh Opus subagent): nothing serious. Fixed: lining up could push a control into a neighbour and block it; a guide could show for a line the control was not on; the Grid test could not fail.
- Small differences kept: Gamepad's red glow after a refused − / + stays until the next action, Joystick's fades after 0.9 s; edge margins (Gamepad 4 px top, 12 px other sides; Joystick 16 px).
- Unchanged: BLE, button IDs, telemetry, `gp4_*` / `gp8_*` / `joy_*` keys and their format, default layouts.
- **Tests:** `pad_editor_parity_test.dart` plays a long editing script on all three pads at two sizes and compares every step with `test/fixtures/pad_editor_trace.json`. After a change on purpose: `flutter test test/pad_editor_parity_test.dart --dart-define=UPDATE_PAD_EDITOR=true`, then read the fixture's diff. `pad_editor_shared_rules_test.dart` checks D2 on each pad. E1–E3 left every step and 72 renders identical.
- Not yet verified on a real device.

---

## 27. One place that saves and loads pad layouts (structure clean-up, step 3) — DONE

Owner approved `docs/LAYOUT_STORAGE_PLAN.md` "ตามที่แนะนำ" (D1 a cut-off move is kept and saved; D2 save only on a real change; D3 pad layouts and Saved layouts only). Branch `layout-storage`, one commit per step (S0–S5).

- **Where things are now** (`lib/core/storage/`):
  - `pad_layout_store.dart`: `PadLayoutStore`, one per pad: load, save, clear (Reset), save / load a Saved layout. Gamepad's is `GamepadVariantSpec.store`, Joystick's is `_store` in `joystick.dart`.
  - `control_preset_store.dart`: `ControlPresetStore` (moved from `core/ui`), the five Saved layouts slots of a pad. It stayed as a small class inside the new store instead of going away as the plan said; the Saved layouts window now reads and deletes through it.
- **Fixed on all three pads:** a control dragged with one finger while another finger taps Lock or Done, or the page closes, went back to its old place. `_moveUnsaved` in both pages marks a move that no drag end has saved yet.
- **Gamepad now works like Joystick:** opening the page saves nothing (a layout the app cannot read was replaced with an empty one); hiding a button also saves where the others are. Old left / right half layouts of 8 buttons are still read, and are saved in the new form at the first change.
- Unchanged: every saved key (`gp4_*`, `gp8_*`, `joy_*`) and its format, BLE, button IDs, telemetry, how anything looks.
- **Tests:** `pad_layout_storage_test.dart` holds the exact stored texts, written by hand. If it fails, users' layouts are at risk: do not just update the texts.
- Not yet verified on a real device.
- Branch review (fresh Opus subagent; old and new code gave the same pads for 111 stored-data cases): nothing serious. Fixed: Undo tapped right after Reset could lose which buttons were on the pad.

---

## 28. Layout editor: controls can be dragged over each other — DONE

Owner asked (2026-12-03): a dragged control stopped at its neighbours and felt stuck; let it pass over them, but never be left closer than the allowed gap. Branch `drag-through`. Same on 4 buttons, 8 buttons and Joystick.

- A dragged control follows the finger, drawn over the others, with the red glow while there is no room (gap under 6 px). Letting go there slides it to the **nearest free spot** (owner's choice; it may be off the grid while the Grid is on). Pinching and − / + still stop at a neighbour.
- Only the picture follows the finger (`_held` in `editable_pad_control.dart`): the layout always holds a spot with room, so Lock, Done or leaving the page in the middle of a drag cannot save overlapping controls.
- `GamepadEditMetrics.nearestFreeSpot` finds the exact nearest spot. `EditablePadControl.selectedOnTop` draws a dragged control last, so in tests find controls by id (`findEditVisual`, `findSelectedVisual`), not by position, during a drag.
- Branch review (fresh Opus subagent), fixed: with the Grid on, a nudge or a pinch could throw a button up to 155 px away; controls that were already too close could be left too close.
- Known, small: touching a held control with a second finger drops it on its free spot at once; Undo with another finger during such a drag only shows after letting go; the control goes behind its neighbours for the 150 ms slide.
- Not yet verified on a real device.
