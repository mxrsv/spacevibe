# SpaceVibe design language

The interface is the frame: the sidebar, the page header, an optional hero row (the hero figure and three stat tiles), an optional filter row and the split of list and right panel, for ten pages (Inbox, Skills, Subagents, Hooks, Rules, Clean, Limits, Activity, Agents, Settings), plus the Journal window and the session glance widget. The v5 shell is deleted (RB-X1, 2026-11-30). Requirements and decisions: the [redesign spec](specs/2026-11-20-spacevibe-redesign.md) and the [design-system spec](specs/2026-11-21-spacevibe-design-system.md); how the frame gets its data and routes: [shell-data-flow.md](internals/shell-data-flow.md). The v5 colour and metric tokens below stay until the files that still use them move onto the design-system roles (`StyleBoundaryTests.v5Files`).

## Screens compose shared components

Visual decisions belong in [Tokens](../Sources/SpaceVibe/Tokens) and [Components](../Sources/SpaceVibe/Components). Agents, Skills, Subagents, Hooks, Rules, Activity, Limits, Shell and Settings only compose them. [StyleBoundaryTests](../Tests/SpaceVibeTests/StyleBoundaryTests.swift) rejects local fonts, colours, spacing and paint; [PointerCursorPolicyTests](../Tests/SpaceVibeTests/PointerCursorPolicyTests.swift) requires shared controls to own the pointer. Inventory models remain shared under [Agents](../Sources/SpaceVibe/Agents).

## Type and colour

Inter is the only bundled font. Each [text role](../Sources/SpaceVibe/Tokens/SpaceVibeType.swift) owns its size, weight, line box, tracking and font features; [TypeScale](../Sources/SpaceVibe/Tokens/TypeScale.swift) applies the Settings font-size choice. Screen code chooses a semantic role rather than supplying a size.

The design-system roles carry the approved dark mock's values ([port spec](specs/2026-12-05-dark-mock-to-swiftui.md), PT-R1): [ColorRole](../Sources/SpaceVibe/Tokens/ColorRole.swift) its palette and violet primary, [TypeRole](../Sources/SpaceVibe/Tokens/TypeRole.swift) its seven Inter sizes at 400 and 500, with figures in Inter's tabular digits (no SF Pro Rounded), and [LayoutRole](../Sources/SpaceVibe/Tokens/LayoutRole.swift) and [FrameRole](../Sources/SpaceVibe/Tokens/FrameRole.swift) its spacing, radii, heights and window skeleton. The app draws dark only (PT4): [AppearanceStore](../Sources/SpaceVibe/Tokens/AppearanceStore.swift) pins the window to dark whatever Theme holds, and Settings shows no theme control. Glass and Solid both stay (PT5). The light values are kept but not drawn.

[Palette](../Sources/SpaceVibe/Tokens/Palette.swift) owns dark and light colours. Green, amber and red communicate state; category identity and CLI identity remain distinct from state. `sessionWorking`, `sessionWaiting` and `sessionDone` in [Palette](../Sources/SpaceVibe/Tokens/Palette.swift) are state colours too: they belong to Activity's session states as the glance widget draws them, and unmeasurable or idle sessions use `mute`. [ContrastTests](../Tests/SpaceVibeTests/ContrastTests.swift) checks composite surfaces and visible focus; [HuePolicyTests](../Tests/SpaceVibeTests/HuePolicyTests.swift) checks category and state separation.

## Colour tokens

What each colour token is for. The values, dark and light, live only in [Palette](../Sources/SpaceVibe/Tokens/Palette.swift), so this page never drifts from the code. A token marked † departs from the frozen v5 mock, for contrast or for hue separation; the reason and the mock's value are on its line in `Palette.swift`. The ink twins (`cat*Ink`, `cat*CountInk`, `accentInk`, `accentCountInk`, `successInk`, `warnInk`, `dangerInk`, `claudeInk`), the shadows and the product mark's colours are in `Palette.swift` only. What was specified, and the accent and category candidates that were not built, are in the [v5 spec](specs/2026-11-06-spacevibe-design-language-v5.md#token-table).

### Surfaces and lines

| Token | Job |
| --- | --- |
| `bgSide` | Sidebar and window |
| `bgApp` | Search field ground |
| `bgPanel` | Content panel, the Skills list and pane |
| `bgRaise` | Cards, buttons, meters, chips |
| `bgSunk` | Verdict box |
| `bgPop` | Menu, popover, toast, bottom bar, palette, dialog |
| `bgBand` | Band header |
| `bgBandHover` † | Hovered band header |
| `bgBandFocus` | Focused band header; hovered and focused together take this one fill |
| `hair` | Hairline border of cards and panels |
| `hair2` | Control outline, overlay edge, chart base |
| `rowDivider` | Divider between rows |
| `hi` | 1 px top-edge highlight of panels, cards, buttons and overlays |
| `hover` | Hover fill |
| `sel` | Current row, current sidebar item, and the focus fill |
| `track` | Meter and bar track |
| `trackHi` | Stronger track |
| `kbdBg` | Key cap fill |
| `kbdBorder` | Key cap edge |
| `kbdOnSolidBorder` † | Key cap edge on a solid button |
| `hiOnSolid` | Top-edge highlight of a solid button |
| `scrim` | Ground behind a dialog |

### Text

| Token | Job |
| --- | --- |
| `fg` | Primary text |
| `fg2` † | Secondary text |
| `fg3` † | Tertiary text |
| `fg4` | Disabled and separators; never text a user must read |

### Accent, state and identity

| Token | Job |
| --- | --- |
| `accent` | Indicators and fills: the current row's bar, a picked checkbox, Activity's active tab, the system tint |
| `accentText` † | The accent as text: links, `Show more`, `Clear`, the toast's `Undo` |
| `accentSolid` † | Solid accent fill under white text: primary button, switch, the product mark |
| `accentBg` | Picked row and filter count |
| `accentCountText` † | Count of picks beside a field in the Filter menu |
| `onAccent` | Text on a solid accent fill |
| `ok` † | State: fine |
| `warn` † | State: needs attention |
| `bad` † | State: danger |
| `badSolid` † | Solid danger button fill under white text (Stop) |
| `badText` † | Danger button text while hovered |
| `mute` | Off dot of a CLI status row; unmeasurable and idle sessions |
| `onVerdict` | Cut-out inside a verdict glyph |
| `sessionWorking` | Session state: running (glance widget) |
| `sessionWaiting` † | Session state: waiting for the user (glance widget) |
| `sessionDone` | Session state: idle and written to within the last 10 minutes (glance widget) |
| `claude` | Claude Code identity (clay) |
| `codex` | Codex identity: the text colour |

### Category colours

| Token | Job |
| --- | --- |
| `catSkill` | Skills |
| `catSubagent` | Subagents |
| `catHook` | Hooks |
| `catRule` † | Rules |

A tab chip's fills are shares of one colour, `fg` for an inactive tab and the category (the accent on Activity) for the active one (`TabChipAlpha` in `Palette.swift`): 7% at rest, 12% hovered, 26% active, 34% active and focused; the count circle is 12% inactive and 40% active. The active tab's text and count use the category's ink twins.

## Layout and interaction

The frame is [AppFrame](../Sources/SpaceVibe/Shell/AppFrame.swift), the dark mock's window skeleton (PT-R3 in the [port spec](specs/2026-12-05-dark-mock-to-swiftui.md)): [FrameSidebar](../Sources/SpaceVibe/Shell/FrameSidebar.swift) (240 wide: traffic lights, brand row, search, the nav as Inbox, then Equipment, Upkeep and Setup with Agents and Settings, and the footer), then the main column with 32 at its sides: the page header ([PageTitleBar](../Sources/SpaceVibe/Components/PageTitleBar.swift): icon tile, title, one-sentence subtitle, the search and one header button), the page's filter row (filter pills, the agent dropdown at the right; Inbox has none: its job tiles filter the list and its agent dropdown sits in the list card's head, mock S62), and the split of the page's body (584; the Agents table 680, 560 below 1360) and its right panel (the rest). The panel is always docked from 1100 pt; below, it is a sheet from the right (`min(460, column)`, over a scrim on the list) that opens on a row click, Return or ⌘I and closes with Esc or its close button, and only while the panel holds one item or the removal review: an idle panel (the task lists, the Agents pins) has no sheet (`FramePageContent.panelIsIdle`, mock S96); the hero row then spans the window, hero 2fr and three tiles 1fr. Below 1360 wide, or when collapsed (⌃⌘S, the brand row's toggle), the sidebar is the 76 pt icon rail (no counts; Activity's dot on its icon) and the column's sides are 24, the list 520; below 700 high the subtitle, the sidebar search, the workspace card and the small tiles' sub-lines go, the hero figure is 44 and the gaps 12. In a compact window (below 1360 wide or 700 high, `FrameRegionLayout.isCompact`) a list card that scrolls its rows fades its bottom 28 pt (`isCompactWindow`, mock S98); lists and panels scroll inside their cards and the panel's action group stays at its bottom, from 960 x 600 up. Glass changes only the sidebar's material. The sidebar order follows `FramePage.allCases` and ⌘1 to ⌘9 follow `FramePage.shortcutPages` (every page but Settings, which keeps ⌘,); there is no page help popover and no toolbar. Settings is a page with no hero row (PT7, mock D49; [SettingsRegion](../Sources/SpaceVibe/Settings/SettingsRegion.swift)): the list of panes, and the selected pane's rows in the right panel; General's Appearance picks Glass or Solid (PT5, `AppearanceStore.look`) and there is no theme choice (PT4). The Journal is its own window ([JournalWindow](../Sources/SpaceVibe/Settings/JournalWindow.swift)), opened from Settings › Data.

Visual decisions are the design-system roles in [Tokens](../Sources/SpaceVibe/Tokens) (`ColorRole`, `TypeRole`, `SpaceRole`, `RadiusRole`, `SizeRole`, `OpacityRole`, `ShadowRole`, `MotionRole`) and the blocks in [Components](../Sources/SpaceVibe/Components); a page composes blocks and adds no value of its own. A page that needs something new gets a new block first, never a local variant. Every block and role is drawn in the gallery (see below).

Writes go through [FrameWrites](../Sources/SpaceVibe/Shell/FrameWrites.swift): one toast, one Undo on the journal reference, drawn by [FrameToastHost](../Sources/SpaceVibe/Shell/FrameToastHost.swift) as the mock's toast card. Stop identifies the process and the consequence and has no Undo. Toasts, confirmations and menus are the overlay parts in [OverlayCards](../Sources/SpaceVibe/Components/OverlayCards.swift) (`ToastCard`, `ConfirmCard`, `MenuCard`); a confirmation's action is red only for Stop (PT9). The page state, routing and derivations are in [shell-data-flow.md](internals/shell-data-flow.md).

## Gallery and verification

[ComponentGallery](../Sources/SpaceVibe/Gallery/ComponentGallery.swift) renders the design system's Tokens and base specimen and the frame's blocks in every state. Gallery and screenshot launch modes remain development-only through [LaunchMode](../Sources/SpaceVibe/App/LaunchMode.swift); promoting the UI does not enable those modes in distributed builds.

Use `SPACEVIBE_SHOT_SCREEN=<screen> scripts/dev-fixture.sh --shots <dir>` with `shell` (every page, then the gallery), a page key (`inbox`, `clean`, `skills`, `subagents`, `hooks`, `rules`, `limits`, `activity`, `agents`, `settings`), `overlays`, `states`, `gallery` or `glance`: the page keys draw the [frame](../Sources/SpaceVibe/Shell/AppFrame.swift) ([`framePages`](../Sources/SpaceVibe/Gallery/ShotRenderer.swift)) in both looks, dark only, at the mock's 1440 x 900 unless a state names another size (`frame-<page>-<state>-<width>-<glass|solid>-dark.png`). Each page key also draws the compact window (`system.md` section 6) as `frame-<page>-compact[-<suffix>]-960-…` at 960 x 600 with the panel sheet open where a row is selected: Skills `compact`, `compact-idle` and `compact-long` beside `out/compact-skills*.png`, Inbox `compact` at 1100 x 700 (the docking edge, `compact-inbox`) and `compact-sheet` (`compact-inbox-sheet`), Clean, Limits and Activity `compact` beside `compact-<page>.png`, and Subagents, Hooks, Rules, Agents (`frame-agents-config-compact-…`) and Settings with no mock pair. A shot hands `AppFrame` its window size before the first layout (`windowSize`): `ImageRenderer` keeps a text's first-pass line, so a pass at width 0 left long names uncut. A state is named after the mock shot it pairs with: `frame-<page>-1440-…` beside `out/<page>.png` and `frame-<page>-<suffix>-1440-…` beside `out/<page>-<suffix>.png`; Skills and Subagents use the `skills-c*` suffixes (`c`, `c-idle`, `c-select`, `c-unused`, `c-add`), Activity also draws the Stop confirmation as `frame-overlay-stop-…` and a session's context menu as `frame-overlay-context-…`, `overlays` draws every overlay over the page the mock draws it on (`frame-overlay-<undo|toast-partial|menu|context|stop>-…` beside `out/overlay-*.png`, [OverlayShots](../Sources/SpaceVibe/Gallery/OverlayShots.swift)), `states` draws the shared states sheet (`frame-states-<scanning|failed|stale|controls>-1440-…` beside `out/states-*.png`: Skills in the first three, and rows, pills, buttons and nav items in each state, [StatesShots](../Sources/SpaceVibe/Gallery/StatesShots.swift)), and states the mock does not draw (`failed`, `stale`, `worst`, …) keep their own names. Each page's synthetic data sits in its own shot file (`*Shots`, `*Synthetic`, `*ShotData` in the page folder). `settings` draws the Settings page beside `out/settings*.png` (`settings`, `update`, `update-failed`, `checking`, plus `off`, `clis`, `limits`, `data`) and the Journal window's states (`journal-window-<state>-…`), from [SettingsFrameShots](../Sources/SpaceVibe/Settings/SettingsFrameShots.swift). The [fixture wrapper](../scripts/dev-fixture.sh) supplies synthetic roots, and the [renderer](../Sources/SpaceVibe/Gallery/ShotRenderer.swift) rejects real-screen shots without the test guard. Static checks and headless shots do not establish live keyboard, VoiceOver or owner visual acceptance.
