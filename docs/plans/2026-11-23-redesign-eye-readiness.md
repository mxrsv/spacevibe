# SpaceVibe: redesign fixes before the owner's eye pass, build plan

Started 2026-11-23. Status: built on branch `fix/redesign-eye-readiness` (BL4, BL1, BL3 committed, build-review run and its confirmed findings fixed; BL2 not changed, see its verdicts); waiting for the owner's eye and keyboard pass, then the merge.
Spec: [redesign spec](../specs/2026-11-20-spacevibe-redesign.md) (RD26, RD29, RD36, RD39, RD40, RD41, RD44, RD46, RD-R16, RD-R17) and [design-system spec](../specs/2026-11-21-spacevibe-design-system.md) (DS-R5, DS-R8). This plan does not repeat the requirements.
Checkout: worktree `~/scratch/spacevibe-reins/wt-agents` on branch `fix/redesign-eye-readiness`, cut from `main` at `05bb2d6` with `origin/main` (`496c0e2`) merged in. A branch, because another session was editing `InboxList.swift`, `MenuPanel.swift` and `ActivityPageData.swift` in the shared `main` checkout when this started.

## Intent (confirmed by the owner in chat, 2026-11-23)

- **Outcome:** the four backlog items BL4, BL1, BL3, BL2 (in that order) done on the redesign frame, one commit per item. The backlog is `docs/BACKLOG.md`, an untracked file in the `main` checkout on 2026-11-23.
- **User:** the owner, trying the redesign (`SPACEVIBE_REDESIGN=1`) to decide the cut-over RB-X1.
- **Success:** the owner opens the real app, walks the 8 pages and no longer meets a defect of the four items. Green tests are necessary, not sufficient.
- **Constraint:** Swift only; no decided `D`, `RD` or `DS-R` line changes. Each backlog claim is checked against the code before it is fixed; a false one is dropped and reported.
- **Out of scope:** BL5, Waves 2 and 3, BL15, BL16, the housekeeping list, deleting v5 code. A sub-item that turns out to touch a decision is left and reported.

## Approach

Each claim was read against the code and the reference mock (`~/scratch/spacevibe-reins/2026-11-20-redesign-v2/src`) first. A claim the mock already draws that way is not a defect (RD46: the build follows the mock) and was left. Logic lives in the pure models with tests; views only call it. Every visible addition is listed by name below, because a batch approval covers only the lines the owner saw named.

## Tasks

### Claims and verdicts

| Item | Claim | Verdict | What was done |
| --- | --- | --- | --- |
| BL4 | Keeping the Balance finding hides every other gap | confirmed (code path: one gap picked, then filtered by the Keep list) | `Findings.balances`: the open finding is the first gap not kept; kept ones stay under kept |
| BL4 | Keep is drawn over the evidence column on a selected Inbox row | not reproduced: in the shots the widest pair (`Keep` + `Remove from Claude Code`) clears the longest evidence the app emits by 35 px at 1280; the mock has the same geometry | nothing |
| BL4 | Remove sends the Inbox selection back to row 0 | confirmed (RD44's first-row rule runs as soon as the row leaves the list) | the write names its neighbour to the router first (`FrameRouter.expectLeaving`), and the first-row rule selects it; Keep goes the same way |
| BL4 | `Clear Selection` on Skills and Subagents is unreachable | confirmed; the mock has the same dead branch | the button sits in the `N selected` head |
| BL4 | An empty `Never ran` filter says "No Skill is loaded by these CLIs." | confirmed; the mock's sentence, false in that case | "Every Skill loaded by … ran." / "… ran or is Unmeasurable." |
| BL4 | The Hooks strip ignores the CLI pick; a 0 node opens a blank table | confirmed; the mock counts every CLI | nodes count the picked CLI; the table says why it is empty |
| BL4 | 7-day errors hide `dead` in the Hooks Status cell | confirmed; the mock's order | dead reads `Script missing` first |
| BL4 | The sidebar marks Hooks critical for Never ran rows | not a visible defect: the figure's tone is drawn only for Inbox | nothing |
| BL4 | Rules cannot reach projects that share a folder name | false as written: `RulesScopes.projects` already shows `parent/name`; only two projects with the same parent name and folder name collided | the menu picks by folder |
| BL4 | Activity offers only `Stop…` on a waiting session | confirmed for the context menu, the Item menu and accessibility actions; the inspector has Show Terminal | Show Terminal as a menu-only action, disabled as "Terminal app not found" without a host app (RD36) |
| BL4 | A blank line in Current tool when the tool has no target | confirmed | one line |
| BL4 | Failures rows have no tooltip and no Dismiss in menus | tooltip: it showed the Hook's short name, the mock shows the whole command; Dismiss: confirmed | tooltip is the whole command; Dismiss as a menu-only action |
| BL1 | Toolbar inside the main column (RD57), heroes bottom-aligned (RD58) | stale: on `origin/main` since `5b302fb` (#7) | nothing |
| BL1 | Inspector and Hide Sidebar draw the same glyph | confirmed; the mock draws `sidebar-simple` for both | the inspector button's glyph is mirrored |
| BL1 | Journal window toasts are 340 wide | confirmed by code (`FrameToastHost()` with the main window's 160 margin in a 660 window); no shot draws a toast there | the Settings margin |
| BL1 | Raise `TypeRole.hero` line height to 48, `PageHero` gap to `step4` | not a defect: DS-R2 fixes the hero at 40 / 44 | left for the owner |
| BL3 | ↑↓, j/k and Space are dead after a page switch or a closed dialog | code path only: the keys are read on the list, the focus was put on the wrapper around the page or left on nothing | `FrameChrome.focusList()`; not checked on a live window |
| BL3 | No list scrolls the selected row into view | confirmed (no `ScrollViewReader` in the frame) | keyboard moves scroll the row in; an outside route centres it; not checked on a live window |
| BL3 | Space does not tick on Skills | confirmed, and the same on Subagents, Hooks, Rules and Activity | Space ticks on all of them (changed 5 of 5 pages that lacked it) |
| BL3 | The search field has no clear button | confirmed | a clear button while it holds text |
| BL3 | The focus bar is a crescent on capsule controls | as designed: the bar is clipped to the control's shape, as the mock's inset shadow is | left for the owner |
| BL3 | `FrameSwitch` is a 20 pt target | confirmed against DS-R5 (28 hit cell) | 28 pt hit cell, the track drawn as before |
| BL2 | `MenuPanel` and `PopoverPanel` draw their own surface inside a system popover | hypothesis, unverified: the code does both, but a headless shot draws neither a system popover nor glass | nothing; check on a live window (All CLIs menu, Solid and Glass) |
| BL2 | The Solid inspector should be `groupSurface` | not a defect: the approved mock sets the Solid inspector to `canvas` (`style.css` `.in`) | left for the owner |
| BL2 | Glass leaks into sheets, Settings and the Rules scope bar | partly: the mock's `.ctl` is glass wherever it sits, the scope bar included; the sheet's `Cancel` is glass where the mock draws a plain control; glass does not render headless | nothing; needs a live Glass window |
| BL2 | Hairlines on `GroupSurfaceGround` and sticky heads, sidebar cut-out animation, full-screen clearance | additions without a decision, or behaviour only a live window shows | nothing |

### What changed on screen, by name

1. Skills, Subagents: a `Clear Selection` button in the `N selected` head, before `Add to…` and `Remove from…`.
2. Skills, Subagents: with `Never ran` picked and nothing to show, the table line reads "Every Skill loaded by these CLIs ran." (or "… ran or is Unmeasurable.").
3. Hooks: with an event or CLI pick that leaves no row, the table line reads "No Hook fires on Stop.", "No Codex Hook fires on Stop." or "Codex has no Hooks."
4. Hooks: under a CLI pick, each lifecycle node shows that CLI's count and state.
5. Hooks: a dead Hook with errors in the last 7 days reads `Script missing` in red, not `N errors · 7 days` in amber.
6. Activity: the context menu and the Item menu of a live session hold `Show Terminal` (⇧⌘T), disabled and reading "Terminal app not found" when the session has no host app; those of a failure hold `Dismiss` (⇧⌘D). No button was added to a row.
7. Activity inspector: Current tool is one line when the tool has no target.
8. Activity › Failures: a row's tooltip is the whole command (and the Hooks table's, which had the same nested tooltip).
9. Inbox: after Keep on the Balance finding, the next gap is the Balance finding.
10. Inbox: after Remove, the row next to the removed one is selected.
11. Toolbar: the inspector button's glyph has its panel on the right.
12. Journal window: a toast is as wide as in the Settings window.
13. Search field: a clear button (the `x` glyph) while it holds text.
14. Every list: the keyboard works without a click first, and a row the arrows reach scrolls into view.
15. Skills, Subagents, Hooks, Rules, Activity: Space ticks the selected row.
16. Settings: a switch also takes a click up to 4 pt above or below its track (the 28 pt hit cell of DS-R5); nothing is drawn differently.

### Inferred, not decided

Each line is the agent's choice with no owner decision behind it; on approval it moves to the redesign spec's list.

- `Clear Selection` sits in the `N selected` head. Source: the app's block, as on Inbox.
- The wording of the lines in 2 and 3. Source: agent's choice.
- Lifecycle nodes follow the CLI pick, not the search (FE-D3: the number on a node is the number of rows a press shows). Source: agent's choice; the mock counts every CLI.
- Dead before failing in the Hooks Status cell. Source: agent's choice; the mock puts 7-day errors first.
- `Show Terminal` and `Dismiss` are menu-only on Activity; the alternative is a second button on the row. Source: the mock draws one button per row.
- ⇧⌘D for Dismiss. Source: agent's choice (RD-R16 asks for a shortcut per row action). After a Dismiss the first failure is selected (RD44), so ⇧⌘D pressed again dismisses that one; each Dismiss has its Undo on its own toast.
- The inspector glyph is `sidebar-simple` mirrored; the inspector's empty state still draws the unmirrored glyph. Source: agent's choice.
- The clear button's glyph and its place at the field's trailing edge. Source: macOS search fields.
- The list takes the focus on every page change, also with Full Keyboard Access on (the sidebar button then loses it). Source: agent's choice.
- A route from outside the window centres the selected row. Source: agent's choice.

### Final task

The owner's eye and keyboard pass on the live app (below), then the merge to `main`.

## Verification

- `scripts/test.sh` on the branch: `Test run with 1164 tests in 111 suites failed … with 3 issues`. The 3 issues are the baseline's (1150 tests, the same 3, in `CoreTypesTests` and `CoreWireTests` decoding `clean_scan.jsonl`, already reported in the [redesign build plan](2026-11-21-spacevibe-redesign-build.md)); 14 tests are new.
- Build-review (W24) by a read-only agent that did not build it, 2026-11-23. Fixed: the selection after Remove lost a race with the re-read (the row left the list and the first-row rule ran before the write's task resumed), now decided inside the first-row rule and tested in both orders; Show Terminal in Activity's menus stayed enabled without a host app, against RD36; a route from outside the window never scrolled to its row when the page was not the one showing; a tooltip set around `MiddleTruncatedText` sat behind the block's own. Nothing found in Balance, the Rules project menu, the Hooks strip counts, the Item menu and the scroll ids.
- Headless shots before and after (`SPACEVIBE_REDESIGN=1 SPACEVIBE_SHOT_SCREEN=<page> scripts/dev-fixture.sh --shots`, Solid dark, 59 images of Inbox, Skills and Hooks), compared pixel by pixel: every image differs only in the 144 px of the inspector glyph, and `skills-ticked` also in the head with `Clear Selection`. No region moved.
- Settings window shots with the old and the new `FrameSwitch`: 52 of 52 byte-identical.
- Not verified, and why: keyboard focus, scrolling by arrows, Space, the selection after Remove and Keep on the live list, the search field's clear button and Esc, the Journal toast, the context and Item menus, the tooltips. They need key presses or a pointer in a live window, which this session could not send. No shot draws the new table lines of 2 and 3 or a dead Hook with 7-day errors; their models are tested.
- Open hypotheses from the build-review, each with its check: with Full Keyboard Access on, Space on a focused button inside a list (`Remove from…`) may tick the selected row instead of pressing the button, as on Inbox and Clean before this plan (Tab to the button, press Space); a click on the strip between the toolbar and the list may leave the focus on the page's wrapper, where the arrows do nothing (click there, press ↓); whether the list takes the focus when the window opens, before it is key (launch, press ↓).

Owner's pass, on `build/SpaceVibe.app` from this branch with a synthetic home:

1. Launch and press ↓ at once; switch pages with the sidebar and with ⌘1–⌘8, then press ↓ at once: the selection moves each time.
2. On Skills press ↓ until past the window's bottom: the list follows. Space ticks; `Clear Selection` clears.
3. On Inbox select the third finding and Remove it: the fourth is selected, not the first. Open a Remove confirmation, press Esc, press ↓: the selection moves.
4. ⌘F, type, press the clear button; Esc twice, then ↓.
5. Hooks: pick Codex in `All CLIs`, press a node; press a node with 0.
6. Activity: right-click a session and a failure; ⇧⌘T on a waiting session.
7. Settings › Data › Show Journal, Undo a row: the toast's width.

## Handoff

- 2026-11-23: BL4 `0be7e2c`, BL1 `dc5bb1a`, BL3 `fda52a5`, then the build-review fixes in the commit after this plan's, on `fix/redesign-eye-readiness`, not pushed, not merged. BL2: no change, verdicts above. Shots in `/tmp/sv-eye/before` and `/tmp/sv-eye/after`. Left: the owner's pass; then the merge, and the BL2 claims on a live Glass window.
- 2026-11-24: still waiting for the owner's seven-step pass; not pushed, not merged. `build/SpaceVibe.app` of this worktree was opened on a synthetic home with `SPACEVIBE_REDESIGN=1` for that pass. Before the merge: (1) `main` moved on (the backlog is tracked now and ids are `BL-<DOMAIN>-<n>`; AGENTS.md rule B10 asks that a commit shipping a backlog item ticks it in `docs/BACKLOG.md` and names it with a `Backlog:` line), so merge `main` in, map BL4, BL1 and BL3 to the new ids and tick what shipped in the merge's own commit; (2) the [Skills and Subagents rework spec](../specs/2026-11-24-skills-subagents-rework.md) on `main` (decided 2026-11-24) redraws two of this plan's Skills changes, `Clear Selection` in the `N selected` head and the empty-filter sentence; the other changes stand. The link resolves once `main` is merged in.

/goal On the live redesign app from `fix/redesign-eye-readiness`, the owner's seven-step pass finds the keyboard working after every page switch and closed dialog, each of the 15 named changes as described, and no region moved; `scripts/test.sh` shows only the 3 baseline issues; then the branch is merged to `main`.
