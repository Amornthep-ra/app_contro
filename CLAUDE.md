# PB Controller (app_contro): rules for every session and subagent

Read `docs/UI_HANDOFF.md` first (section 0 "Start here", then the section for the page you touch). It holds the current state, the history and the tooling notes.

## Owner rules (never break)
1. Do not change anything the Arduino library (github.com/Amornthep-ra/PB-BLE) reads: BLE packets and commands, button IDs and names, joystick axis directions (Y- up), the △ ○ ✕ □ face buttons, the CMD / DRV / TRN / X / Y telemetry text and numbers.
2. No background artwork: pages sit on `CleanPalette.canvas`.
3. English-only UI, in plain words for young and non-native readers (short sentences, "robot", "PIN", no computer words such as "resize" or "load"; see the wording rules in the handoff).

## How the owner works
- Answer the owner in Thai; code, commits, docs and PR text in English.
- Review first (render real sizes, measure, list findings with numbers) → written plan with recommended defaults and the decisions to make → implement only after "ตามที่แนะนำ" or explicit choices.
- Work on a short branch from `main`, one commit per fix, with tests and before/after renders. Never push the short branch. On the owner's "Merge, push, ลบ": `git switch main && git merge --ff-only <branch> && git push origin main && git branch -d <branch>`. Merge and push only when the owner says so.
- Before asking to merge, have a fresh subagent review the branch diff (give it the diff and the rules here, not your conclusions) and report what it found.
- Update `docs/UI_HANDOFF.md` when a piece of work lands.

## Line endings
`core.autocrlf=true` and the repo mixes LF and CRLF files. Decide a file's endings from its HEAD blob (`git show HEAD:<file>`), not from the working copy, write it with those endings, stage with `git -c core.autocrlf=false add <file>`, and check `git diff --cached --stat` stays small before committing.

## Checks
`flutter analyze lib test` must be clean and `flutter test` must pass. Temporary render harnesses (`test/zz_*`) and PNGs under `build/` are never committed.

## Choosing a model for subagents
Pick the cheapest model that does the job well; say which one you used when you report.

| Model | Use for |
|---|---|
| **Sonnet 5.5** (`sonnet`) | Finding and reading code, listing usages, running tests or renders and summarising them, mechanical edits (renames, wording, imports), doc and handoff updates, reading web pages. |
| **Opus 5.5** (`opus`) | Independent review of a branch diff, implementing an approved plan, UI work that needs judgement (layout, sizes, states), debugging a failing test, medium refactors. |
| **Fable 5.2** (`fable`) | Only the hard, high-risk cases: large refactors that touch the control pages' behaviour, BLE / control-loop timing or anything near the Arduino protocol, a second opinion when a review and the plan disagree. Use sparingly. |

Do the work inline instead of spawning when it is a handful of tool calls. Forks inherit the parent's model.

## pstack skills
pstack (Lauren Tan's skills, `/pstack:<name>`) is installed for all projects. Here, use a pstack skill only when the owner types it or an approved plan names it.
The rules in this file win over any pstack skill: wait for the owner's go-ahead before changing code, merge only on the owner's word, and pick subagent models from the table above.
Do not run `/pstack:setup-pstack` (it writes model choices for every project) or `/pstack:poteto-mode`.
