# SpaceVibe: port the approved dark mock set to SwiftUI

Date: 2026-12-05
Status: decided 2026-12-05; the owner asked for the spec and the build in one command ("ok viết spec đi, xong create 1 session mới và làm với các subagent sonnet medium"). Building starts in a new session; see `## Status` at the end.
Parent: [PRODUCT.md](../../PRODUCT.md) (all four jobs). Amends the [redesign spec](2026-11-20-spacevibe-redesign.md) where listed under "Replaces".

## Reference

The mock set and its records live outside the repo, in `~/scratch/spacevibe-reins/2026-11-27-kanu-redesign/`:

- `out/*.png` (80 shots) and `out/*.html`, built from `src/` with `src/shoot.sh all`. Each screen's target is its shot at the size in its `shot-size` meta, 1440x900 unless named otherwise.
- `system.md`: the design sheet. Section 1 is the token set, section 2 the window skeleton, section 3 the components, section 4 the rules of use, section 6 the compact window.
- `decisions.md`: the mock ledger. Its owner decisions are cited here as "mock D<n>", because a bare `D<n>` in this repo belongs to the Linear identity ledger (see [ID namespaces](../README.md#id-namespaces)). Its agent calls are cited as "mock S<n>", "mock C<n>" (Clean) and "mock L<n>" (Limits).
- `notshown.md`: the states the mock does not draw, each with its intended behaviour.

The mock's earlier decisions D1 to D34 were also written into the repo as ND1 to ND33 on the unmerged branch `docs/redesign-2026-11-27-decisions` (`681697d`). That branch is not part of this spec; the scratch ledger is the source.

## Intent

- **Outcome:** the shipped SwiftUI app looks and is laid out like the approved dark mock set, page by page, built on one token set and one component set.
- **User:** the owner, a daily user of Claude Code and Codex.
- **Why:** the owner approved the whole dark set by eye on 2026-12-05 (mock D51, "ok giao diện ổn"), and mock D36 holds the app back until then.
- **Success:** each built screen, shot at the mock's size on the synthetic fixture home, matches its mock shot side by side in structure, order, edges and type, and the owner approves the built app by eye.

## Decisions

| Id | Decision | Source |
| --- | --- | --- |
| PT1 | The mock set in the Reference section is the target for look and layout. Where it and the redesign spec differ on look or layout, the mock wins. | mock D35, D51 |
| PT2 | In place, no feature flag: each layer lands on `main` as soon as its check passes, and the old view it replaces is deleted in the same change. Main may show old and new pages side by side for a while; releases are batched, so a release waits until the pages are done. | owner, 2026-12-05: "mới ngay cho tôi" (chose replace in place over a hidden switch) |
| PT3 | Build order: tokens first (one place, the whole app changes), then the components of `system.md` section 3, then the screens one at a time. | owner, 2026-12-05 (agreed to the order) |
| PT4 | Dark only for now. The theme choice is hidden and the app always draws dark until a light set is drawn and approved. | owner, 2026-12-05: "Chỉ tối, ẩn nút chọn"; mock D37 |
| PT5 | Glass stays as an option beside Solid. Solid is the mock; Glass is derived from it by the agent (only the sidebar shows the desktop through its material, as the redesign's RD4 had it) and is not covered by the eye approval. | owner, 2026-12-05: "Giữ Glass làm lựa chọn" |
| PT6 | The build is run from a new session whose lead briefs and checks; Sonnet subagents at medium effort do the coding. | owner, 2026-12-05 |
| PT7 | Settings opens inside the main frame as a page with the sidebar, not as a separate window, and has no hero row. | mock D48, D49 |
| PT8 | Interface icons are Lucide (lucide-static 1.87.0, the set the mock uses). | mock D24 |
| PT9 | Button labels are Title Case; other copy is sentence case. Stop is the one red action. | mock D50, mock S109 |
| PT10 | Spacing, radius and height scales, the 20px card inset and the rhythm are exactly mock D47 (`system.md` section 1). | mock D47 |

## Requirements

- **PT-R1. Tokens.** The token files in `Sources/SpaceVibe/Tokens` carry the values of `system.md` section 1: colour, the seven Inter sizes with their line heights, tabular figures for number columns, the spacing scale 2 to 32, radii 4, 6, 8, 10, 14, pill and circle, heights 16 to 56. A token the new screens no longer read is deleted when its last reader goes (PT2). The theme setting is hidden and the app draws dark (PT4).
- **PT-R2. Components.** Each part in `system.md` section 3 is one SwiftUI component in `Sources/SpaceVibe/Components` that reads only tokens: hero tile, stat tile, hero row, filter pill, dropdown pill, badge, agent logo tile and strip, ranked list row (rank tile, meter, idle, selected, select mode), list group head, right panel (title section, prose, agent block, task rows, note, action group), header and small buttons with their states, sidebar nav item, table row and switch, meter with a pace tick, pending parts (skeleton, reading foot, pending dot), and the overlays (Undo toast, confirmation, menu). A part the mock draws that has no component yet is added here, not inside a screen.
- **PT-R3. Window skeleton.** The frame follows `system.md` section 2: sidebar 240 with traffic lights, brand row, search, grouped nav and footer; main column with header, hero row, optional filter row and the split of list 584 plus panel. The compact rules of `system.md` section 6 apply from 960x600 up.
- **PT-R4. Screens.** Each page composes components only and matches its mock shots, in this order: Skills, Inbox, Clean, Limits, Activity, Subagents, Hooks, Rules, Agents, Settings, then the shared states sheet, the overlays and the compact sizes. Every state the mock draws for a page is drawn by the built page; states in `notshown.md` follow the behaviour written there.
- **PT-R5. Data, never guessed.** A screen shows only what the core reports or the shell derives from it today (hero figures, rank, share left and pace are shell-derived). Agents are the ones the core reports: Claude Code and Codex today (`core/internal/cliregistry/registry.go`); strips and per-agent rows hold those, and grow when the multi-CLI work wires more. A mock element whose data the core lacks is listed under "Needs engine data" and not drawn with made-up values.
- **PT-R6. Icons.** `scripts/generate-icons.mjs` and the icon lookups move to Lucide (PT8); the Phosphor, MingCute and own Bold sets are deleted with their last reader, and `Credits` lists Lucide's ISC notice.
- **PT-R7. Settings.** The separate Settings window scene goes; Settings is a frame page under Agents in the sidebar, with the panes General, CLIs, Limits, Data and Updates as the mock draws them, the theme control hidden (PT4) and the Glass / Solid control kept (PT5).

## Acceptance

- **PT-A1.** For every page and every state the mock draws, a shot from `scripts/dev-fixture.sh --shots` at the mock's size, placed beside `out/<name>.png`, matches it in structure, order and type; the inner text edges sit at 293 and 893 at 1440 wide, as in the mock (mock D47).
- **PT-A2.** `scripts/test.sh` passes with N above 0, and `StyleBoundaryTests` passes with no new entry in its `allowed` map or its `v5Files` list (the list only shrinks).
- **PT-A3.** The app draws dark with the theme setting hidden; Glass and Solid both render without clipped or overlapping regions.
- **PT-A4.** Every write the pages offer (remove, add, keep, clean, Stop, Undo) still goes through the core and its journal; `build-review` passes once, before the owner's eye pass, because the build rewires actions that delete or move user files.
- **PT-A5.** No screen shows an agent, a figure or a row the core did not report (PT-R5); the fixture with two agents renders every page without empty tiles.
- **PT-A6.** The owner approves the built app by eye, page by page, against the mock.

## Inferred, not decided

- **Agents shown:** the mock draws five agents (mock D21, D29); the core reads two. The build draws what the core reports (PT-R5) and does not wait for the engine; mock D34 put launching early first.
- **Screen order** after Skills follows the order the mock pages were drawn and approved.
- **Glass look:** derived by the agent from the Solid mock (PT5); the sidebar material and nothing else changes.
- **Agents page:** the mock's `agents-config` becomes a ninth frame page (mock D33); the frame has no Agents page today.

## Replaces

- Redesign spec RD4, the separate Settings window (by PT7) and the glass toolbar (by PT1; glass is now only the sidebar option, PT5).
- Redesign spec RD6, SF Pro text and SF Pro Rounded figures (by mock D23: Inter for all text, tabular figures).
- Redesign spec RD9 and RD11, the Graphite background and the blue primary (by PT1: the mock's palette and violet primary).
- The own Bold page icons and the Phosphor content icons (by PT8).

## Needs engine data

- Per-day session counts (the mock draws none, but a sparkline would need them; `usage.scan` gives `days` as presence only).
- Every agent beyond Claude Code and Codex (the [multi-CLI spec](2026-11-19-multi-cli.md); mock D31 orders Skills for OpenCode, Cursor CLI and Antigravity CLI first).

## Out of scope

- The light theme (PT4) and any change to the Go core beyond what a screen's existing RPC already needs.
- Merging the branch `docs/redesign-2026-11-27-decisions`.
- The public site in `site/`.

## Status

- 2026-12-05: spec written. Nothing built. Next: a new session runs PT3 with Sonnet subagents at medium effort (PT6), starting with the tokens.
- 2026-12-05, layer 1 on `main` (`c42e7d3`..`3e29a92`): `dev-fixture.sh --shots` loads Sparkle again; tokens carry `system.md` section 1 (PT-R1), the app pins dark and Settings drops the Theme row (PT4); frame shots render at 1440x900, dark only; interface icons are Lucide 1.87.0 (PT-R6: own Bold, Phosphor Bold and Fill, and MingCute sets deleted; Phosphor Duotone `ContentGlyph` and Bold `StateGlyph` stay until their v5 readers go). Pre-existing fix: the Swift transcript checks unmask the `$D` disk size (`5c799e5`). Checks: `scripts/test.sh` Go all ok, Swift `894 tests in 88 suites passed`; `SPACEVIBE_SHOT_SCREEN=skills scripts/dev-fixture.sh --shots` writes `frame-skills-*-1440-*-dark.png` (layout still the old frame, expected). Known flake, not fixed (outside scope): `CoreClientTests` "after kill -9 …" failed once under full-suite load, passed 3 of 3 alone; the read retry in `CoreConnection.request` can land on the same dead session. Settings has no Glass / Solid control today (PT-R7 adds it in the Settings layer). Next: layer 2, the components of `system.md` section 3.
- 2026-12-05, layer 2 on `main` (`83669a0`, `1dc9d77`, `33b02ad`, merged at `e648912`): every part of `system.md` section 3 is a new component in `Sources/SpaceVibe/Components` reading tokens only (PT-R2): A chrome and buttons (`CommandButton`, `MiniAddButton`, `SidebarParts`, `PageTitleBar`), B figures and lists (`FigureTiles`, `FilterPills`, `AgentTiles`, `RankedList`, `PaceMeter`, `DataTableRow`), C panel, states and overlays (`RightPanel`, `ReadStateParts`, `OverlayCards`). New token files `ChromeRole`, `FigureListRole`, `PanelPartRole`. Specimens: `SPACEVIBE_SHOT_SCREEN=parts-a|parts-b|parts-c scripts/dev-fixture.sh --shots <dir>`. No screen uses them yet; old components stay until layer 3 moves their readers. Checks: `scripts/test.sh` Go all ok, Swift `913 tests in 91 suites passed`; the three specimen shots exit 0. Open follow-ups: the rank tile token names read inverted (fill holds the ink colour); skeletons do not shimmer (no looping motion); the compact panel uses the system scrollbar. Next: layer 3, the frame skeleton (PT-R3), then the Skills page.
- 2026-12-05, layer 3a on `main` (`a7d8aa5`): every page sits in the mock's skeleton (PT-R3): sidebar groups and order (⌘1…⌘8 follow), header with subtitle, search and one header button, filter row with the old toolbar's pills and agent menu, panel docked from 1100 and a sheet below, icon rail below 1360, Glass on the sidebar only. Toolbar and inspector toggle deleted. Not drawn for lack of data: "last 24 days" spans, the Agents nav entry (comes with its page), the workspace picker. Checks: `scripts/test.sh` Swift `910 tests in 91 suites passed`, Go all ok.
- 2026-12-05, Skills on `main` (`4949c17`): hero Installed, tiles In use / Never used / Worth adding (Balance gaps), pills, ranked list, panel (task lists, agent block, Review removal), scanning / failed / stale; the Skills and Subagents sidebar counts are now the installed count (hero = sidebar). Open SKILL.md opens only a regular, non-executable plain-text file (AGENTS.md S-R4). Shots `SPACEVIBE_SHOT_SCREEN=skills scripts/dev-fixture.sh --shots <dir>` → `frame-skills-{c,c-idle,c-select,c-unused,scanning,failed,stale}-1440-*-dark.png`, compared beside `out/skills-c*.png`. Checks: Swift `920 tests in 92 suites passed`, Go all ok. `4949c17` also carried an untracked local research note by mistake; `4724fcd` takes it out of the tree, it remains in history until the owner decides on a force-push. Next: Inbox, Clean, Limits, Activity, Subagents, Hooks, Rules, Agents, Settings.
- 2026-12-05, Inbox and Limits on `main` (`b646e0c`, `c0ec07b`, merged at `a17ec5b`): Inbox's job tiles filter the list (no pill row), severity groups, a panel per finding kind, kept foot and clear state; Limits' Window rows with pace meters grouped by agent, the panel's big meter and verdict, edge and measuring states. Inbox and Limits share `ListCard` options (`headTrailing`, `headControl`, `hugsRows`) and one `PaceSectionHead`. Not drawn for lack of data: "last 24 days", Control's bulk Change to Ask, per-agent limit reading progress. Checks: Swift `926 tests in 92 suites passed`.
- 2026-12-05, Clean and Activity on `main` (`d44a649`, `8ba9de6`, merged at `9250b9d`, `ceabdd1`). Activity: hero waiting sessions, sessions grouped by agent, two-line rows, the session panel with Show Terminal and the one red Stop, Stop answers (stopping, stopped, still alive, gone, refused with the core's sentence) and the Stop confirmation, unmeasurable reasons, failures, empty and reading states; no agent dropdown (the mock has none); Failures has no select mode yet. Checks: Swift `932 tests in 92 suites passed`. Clean: hero can be cleaned in MB (= sidebar, D47), tiles Logs / Caches / Equipment, list card grouped Equipment, Logs, Caches with MB totals and the log age menu (one age for every CLI), sized rows with meters, locks in the core's words, Unknown sizes and read-only rows, a panel per row (clean-hook, clean-logs), select mode with its review (Move to Trash, Remove, both places when mixed, S101, S102), measuring, empty, failed and stale states. Old list, row and band views deleted. Shots `SPACEVIBE_SHOT_SCREEN=clean scripts/dev-fixture.sh --shots <dir>` → `frame-clean[-<suffix>]-1440-*-dark.png` beside `out/clean*.png`. Not drawn for lack of data: an unmeasurable cache (the core has no such state; `clean-unknown` uses unreadable Codex logs), per-row runs and "last 24 days", per-agent measuring progress. Long names overran the agent strip in the shots (`clean-long`); fixed in layer 4. Backlog: BL-CLEAN-2, 3, 4. Next: Subagents, Hooks, Rules, then Agents and Settings.
- 2026-12-05, Subagents, Hooks and Rules on `main` (merged at `a391968`): each page on the shared hero, ranked list and panel. Hooks: dead hooks lead, the hook panel shows its command (masked by `redact.Command`), runs and errors. Rules: rule files and wide allows; the capability preview is still a popover. The Hooks hero and sidebar count dead hooks and the Rules sidebar counts wide allows, where the mock's sidebar shows the totals (9, 21): the frame keeps hero = sidebar (D47), so the mock's totals are not drawn.
- 2026-12-05, Settings as a frame page (PT7, merged at `802a1bb`), Agents page (`f4079e4`) and overlays (`d26b19a`, merged at `cbf9d20`): Settings sits in the Setup group, not the sidebar foot, and keeps Glass / Solid (PT5, PT-R7); ⌘9 opens Agents, ⌘, Settings. Agents: the 2 agents the core reads (PT-R5), pins up to 3, no drag order. Toasts, confirmations and menus are the mock's cards; the Undo toast has no second line. Checks: Swift `939 tests in 92 suites passed`, Go all ok.
- 2026-12-05, layer 4 on `main` (`5128c9f`): compact windows (960, 1100) and the states sheet. Below 1100 the panel opens as a sheet only for a single item or a review, ⌘I is off while the panel is idle, compact cards fade at the bottom. The Clean long-name overrun was a shot-only fault: the frame first laid out at width 0 under `ImageRenderer`; shots now pass the window size up front, and long names end in an ellipsis. Glass checked on every page. Shots `SPACEVIBE_SHOT_SCREEN=<page>|states scripts/dev-fixture.sh --shots <dir>` → `frame-<page>-compact-{960,1100}-*-dark.png` and the states sheet. Checks: Swift `941 tests in 92 suites passed`, Go all ok. Still not drawn: "last 24 days" spans, Trash size, Failures select mode; the countdown control is a segmented control. Next: `build-review` (PT-A4), then the owner's eye pass (PT-A6).
- 2026-12-05, `build-review` (PT-A4): a fresh read-only reviewer traced writes, Stop, Clean, Open SKILL.md, the compact sheet, PT-R5 and S-R1. Fixed: Clean's search hid ticked rows that Move / Remove still took (now every figure and the action use shown ticks only); below 1100 select mode had no visible way to its review (the header button reads `Review N` once a row is ticked); the panel sheet closes on an outside click; Open SKILL.md opens only a Markdown file not typed as a script (a link to `run.py` passed before, S-R4); Activity's reading line names no path; Return respects an idle panel; "toolbar's search" and ⌘1…⌘8 wording. Checks: Swift `945 tests in 92 suites passed`, Go all ok. Left as checks for the running app: keyboard focus inside the sheet, Glass on every page at 960x600, sleep and relaunch during a Clean move. The default look was Glass while the approved mock is Solid; the owner chose Solid on 2026-12-07 (commit below). Activity's select mode below 1100 may share the old gap (not checked). Next: the owner's eye pass (PT-A6).

/goal Port the approved dark mock set to SwiftUI in place (tokens, then components, then screens): every page and state matches its mock shot side by side (PT-A1), `scripts/test.sh` and `StyleBoundaryTests` pass (PT-A2), dark only with Glass kept (PT-A3), writes still journaled and `build-review` passed (PT-A4), no made-up data (PT-A5), then the owner's eye pass (PT-A6).
