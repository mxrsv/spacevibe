# SpaceVibe: redesign on one reference system, build plan

Started 2026-11-27. Status: in progress; RS-T1 to RS-T3 done (palette, type, sidebar), RS-T4 and RS-T5 (Skills header and ranked list) next.
Spec: [Skills page](../specs/2026-11-27-skills-page-redesign.md) (`SP-R1` to `SP-R19`) and the [decision ledger](../specs/2026-11-27-reference-system-redesign-decisions.md) (`ND1` to `ND33`). This plan does not repeat the requirements.
Checkout: worktree `simplify-5ff734`, branch `redesign/reference-system-build`, cut from `docs/redesign-2026-11-27-decisions`. Not pushed. Commit with `git commit -- <paths>` only.

## Approach

The owner wants an early launch: build first, improve later (ND33). So the plan takes the shortest correct route and leaves polish out.

- **Build on the frame that exists.** The redesign frame behind `SPACEVIBE_REDESIGN=1` (`Sources/SpaceVibe/Shell`, one `FrameStore`) already has all eight pages, its own role tokens (`Tokens/ColorRole.swift`, `TypeRole.swift`, `LayoutRole.swift`) and components. This plan changes what those tokens hold and replaces the Skills region; it does not start a third interface.
- **Tokens first, then the Skills page, then the pages that share its parts.** A token change restyles all eight pages at once. The Skills page becomes its own region, so the Subagents region and its tests stay green until its turn.
- **Two agents now.** The core knows Claude Code and Codex. Every part is built for however many agents the core reports: the logo strip shows two today and five when the core has five. No placeholder agent and no invented number reaches the app. Five agents (ND21, ND28, ND30) is core work with its own plan, after the Skills page runs on two; ND33 and ND21 pull against each other and the owner has not said which gives way.
- **Each task ends in a check**: a test, a build, or a screenshot of the frame beside the mock's screen.

Choices taken to keep moving (ND33). Each is the agent's, recorded here so the owner can overturn it:

| Choice | Why | What it sets aside |
| --- | --- | --- |
| The label stays "Never ran" on Skills. | It is the glossary's term, and 17 test files pin it. | The mock's "Never used" (flagged in the spec's Inferred list). |
| Icons stay Phosphor and the own page set for now. | Lucide needs a generator entry, a new icon data file, two policy tests and a credit; none of it changes what a person can do. | ND24 (Lucide), kept as task RS-T12. |
| The dark theme only. | The owner approved dark; the light theme is out of scope of the spec. | Light values keep what they are and will look wrong against the new dark ones until RS-T13. |
| "Remove" keeps the app's wording. | The core moves a removed folder to its own trash folder, not the macOS Trash; the mock's "Move to Trash" would be untrue. | The mock's wording. |
| Category tones stay as they are for now. | Removing colour per page (ND13, NDS8) touches every page's icon. | Done with RS-T12. |
| The older interface records keep their `Status` lines. | Rewriting four specs does not ship anything. | The redesign spec of 2026-11-20, the design-system spec of 2026-11-21, the Skills rework spec of 2026-11-24 and `docs/DESIGN-LANGUAGE.md` contradict the ledger in the places listed below; the ledger wins. |

Where the older records contradict the ledger (found by reading them on 2026-11-27): stat tiles (ND2 keeps them; SK10, SK-R2 remove them), the logo strip as a control (NDS3 says no; RD-R11, RD14 say toggle), the inspector's content (SP-R10, SP-R11; RD15, RD-R12 use a tile grid; SK12 rows with a switch), the typeface (ND23 Inter; DS-R2, RD6 SF Pro with rounded figures), the palette (ND12; DS-R1, RD9 graphite and blue), pins (ND20 five; RD-R10 and `CLIPreferences` three), the sidebar group named "Agents" (ND32 makes Agents a screen; RD-R1 a group), the panel width (ND11 wide; DS-R3 336pt).

## Tasks

Each task names what it serves. One task is one session or less.

- [x] **RS-T1. Palette.** Put the mock's dark values into `ColorRoleValues` (surfaces, text levels, state colours, primary, link) with Increase Contrast twins that pass; update the pins in `RoleTokenTests` and `RoleContrastTests`. Serves ND12, SP-R18. Check: both suites pass; a dark shot of the frame beside `skills-c.png` shows the same surfaces and accent.
- [x] **RS-T2. Type.** Map `TypeRole` to Inter, figures included; monospaced roles stay the system monospace. Serves ND23, NDS11, SP-R17. Check: `RoleTokenTests`; a shot.
- [x] **RS-T3. Sidebar.** Groups and order as the mock; Skills, Subagents, Hooks, Rules as pages of their own; no group named "Agents". Update `AppFrameTests`. Serves ND32. Check: tests; a sidebar shot.
- [ ] **RS-T4. Skills: header, tiles, pills.** A Skills-only region replaces the `EquipFrame` delegate. New blocks in `Components`: stat tile, filter pill. Counts from a pure model. Serves SP-R1, SP-R2, ND13. Check: model tests; top half beside `skills-c.png`.
- [ ] **RS-T5. Skills: ranked list.** Rank tile with medal colours, name, logo strip as display, session meter and count; fixed row height; the list scrolls in its card; selected ring. Serves SP-R4 to SP-R8. Check: beside `skills-c.png`.
- [ ] **RS-T6. Skills: panel, a skill selected.** Wide panel; kind icon, name, close; description; figures; one row per agent with where it reads the skill from (`folders.readBy`, `ownedBy`); small buttons at the bottom; open `SKILL.md` and reveal. Serves SP-R3, SP-R10, SP-R11, SP-R13, SP-R14. Check: beside `skills-c.png` and `skills-c-unused.png`.
- [ ] **RS-T7. Skills: panel, nothing selected.** "Never ran" and "Worth adding" task lists; the worth-adding rule (NDS2); "see all". Serves SP-R9. Check: rule tests; beside `skills-c-idle.png`.
- [ ] **RS-T8. Skills: actions.** Add (`loadout.copyTo`), remove from one agent (`loadout.removeFrom`), remove (`loadout.removeItem`), keep (`findings.keep`), each with undo through the frame's write path. Serves SP-R11, SP-R12, SP-A4. Check: write tests on the fixture.
- [ ] **RS-T9. Skills: select several and review.** Select mode, review panel with folder and reader counts, `loadout.removeMany` with one undo. Serves SP-R15, SP-A5. Check: a test for one undo; beside `skills-c-select.png`.
- [ ] **RS-T10. The log window.** Keep the window that `usage.scan` returns so the list can say "last N days". Serves SP-R4. Check: a store test.
- [ ] **RS-T11. Subagents, Hooks, Rules on the same parts.** After the owner has looked at their screens in the mock. Needs a spec line per page first.
- [ ] **RS-T12. Lucide and no colour per page.** Generator entry, icon data, policy tests, credit; category tones go neutral. Serves ND24, ND13, NDS8.
- [ ] **RS-T13. Light theme.**
- [ ] **RS-T14. Five agents.** Core work: registry rows, roots and readers for OpenCode, Cursor CLI and Antigravity CLI (Skills only, ND30), an open agent id in the shell, found, tracked and pinned with a cap of five, the Agents screen. Its own spec and plan, reconciled with the multi-CLI plan.
- [ ] **RS-T15. Owner's eye.** The frame on the synthetic home beside the mock's screens; then the cut-over from the shipped interface, which needs the owner's approval of its own.

## Verification

- Suites named in each task, run with `scripts/test.sh --filter <Suite>`; the whole `scripts/test.sh` before a task is called done.
- Shots: `SPACEVIBE_REDESIGN=1 SPACEVIBE_SHOT_SCREEN=skills scripts/dev-fixture.sh --shots <dir>`, compared by eye with `mocks/redesign-2026-11-27/screens/`.
- Nothing ships to users from this plan before RS-T15: the frame stays behind the development switch.

## Handoff

- 2026-11-27. Plan written after a read-only survey of the shell. Findings that shaped it: the frame is built end to end to an earlier design; most Skills data already reaches the shell through `loadout.rows` (presence per agent, sessions per agent, first seen, owner, description, the `SKILL.md` path, `folders.readBy`); `usage.scan` returns the log window and the store drops it; keep exists as `findings.keep` with no button on Skills; the shell's agent id is a closed two-case enum; pins are capped at three in `CLIPreferences`. No code changed yet.
- 2026-11-27, RS-T1. The mock's dark palette is in `ColorRoleValues`; light values are untouched; the primary is `0x7256F6` in both themes. Five target values moved by the smallest step that keeps the contrast thresholds: `ink` 0xF4F2F3 to 0xF7F5F6 and a new Increase Contrast twin 0xFEFCFD, `ink3` 0x959294 to 0x9E9B9D, and the two control inks split from `ink2` and `ink3` (0xBFBCBE, 0xADAAAC). No threshold was lowered and no test removed. Observed: `scripts/test.sh --filter "RoleTokenTests|RoleContrastTests"` ends `Test run with 17 tests in 2 suites passed`; a dark shot of the Skills page shows the new surfaces and text levels. The whole `scripts/test.sh` ends `Test run with 1134 tests in 111 suites failed ... with 3 issues`: two wire-decode tests (`CoreWireTests`, `CoreTypesTests`) that touch no colour; `CoreWireTests` fails the same way on an export of the commit before this task, `CoreTypesTests` was not re-checked there. That failure is open and not caused by this plan. The shot does not draw a primary button or a state colour, so the accent and the state colours are not yet seen in the frame. A build beside another session's build failed once with "no such module 'Sparkle'" in the shared scratch path; `SPACEVIBE_BUILD_PATH=<own folder>` avoids it.
- 2026-11-27, RS-T2. Every non-mono `TypeRole` is Inter at its old size and weight, through the app's one Inter registration (`InterFont`); figure roles and `FigureText` digit runs are tabular, prose roles are proportional (before, every role had monospaced digits); mono roles keep the system monospace; SF Rounded is gone from the frame. A new test pins the face name, size, tabular digits on figures and fixed pitch on mono for every role. Observed: `scripts/test.sh --filter "RoleTokenTests|InterFontTests|StyleBoundaryTests|RoleContrastTests"` ends `Test run with 37 tests in 4 suites passed`; the whole run ends `1135 tests in 111 suites failed ... with 3 issues`, the same two wire-decode tests as before and nothing else. A shot was taken; Inter and SF are too close at this size to tell apart by eye, so the test, not the image, is the evidence. Rows sit about 3px lower than in the SF shot because Inter's line is taller. To watch on other pages: a number set in a plain text role is now proportional.
- 2026-11-27, RS-T3. The frame's sidebar is Inbox on its own, then Equipment (Skills, Subagents, Hooks, Rules), then Upkeep (Clean, Limits, Activity), Settings at the foot; no group is named Agents. Shortcuts follow the order: Command-1 Inbox, 2 Skills, 3 Subagents, 4 Hooks, 5 Rules, 6 Clean, 7 Limits, 8 Activity (before: 2 Clean, 3 Skills). No page is stored by index, so nothing stored breaks. Not built, by intent: the brand row, the sidebar search, the Setup group with the Agents screen, the footer card. Observed: `scripts/test.sh --filter "AppFrameTests|FrameRouteTests|StyleBoundaryTests|LaunchModeTests"` ends `Test run with 57 tests in 5 suites passed`; the whole run fails only on the two wire-decode tests; the sidebar shot shows the three groups in order.

/goal The redesign frame shows the Skills page as in mocks/redesign-2026-11-27/screens/skills-c*.png on the synthetic home with the agents the core reports, every number equal to the core's, add, remove, keep and multi-remove each undone by one undo, and scripts/test.sh passing.
