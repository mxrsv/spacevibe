> Written on 2026-11-27 from the mock as it stood when the Skills page was first approved. Later decisions changed some values and are NOT reflected below: the typeface is Inter, not Geist (ND23); right-panel buttons are 30px (ND10); a missing agent tile has no dashed ring (ND14); an agent has a skill when it can read it (ND25); kind marks beside titles (ND13). Where this page and the [ledger](../../docs/specs/2026-11-27-reference-system-redesign-decisions.md) or the screens disagree, they win. Decision ids in this page (`D…`, `S…`) are the working ids of the session; `D<n>` there is `ND<n>` in the ledger.

# SpaceVibe dark system: the approved Skills page (option C), written down

Approved by the owner: D12 ("ok giao diện ổn rồi đó"). Scope of D12: Skills page, dark theme, `out/skills-c*.html`. Not covered: option A, light theme, SwiftUI. The Agents page (`src/pages/agents-config.mjs`) is built from the same parts but was never eye-approved (D12 excludes it).

Source of every value: `src/base.css` (later rules win; this file states the value that applies to option C) and `src/build.mjs`. Values marked "≈" are measured from `out/skills-c.png`, not in source. Do not re-interpret: pick a named part, use its helper, add nothing that is not listed.

## 1. Tokens

### Colour (CSS variables in `:root`)

| Token | Hex | Role |
| --- | --- | --- |
| `--bg` | #1B191A | window and sidebar background (sidebar has no fill of its own) |
| `--surface` | #211F21 | every card, tile, field, secondary button, sidebar search, workspace card |
| `--raised` | #2A282A | selected nav item, selected row, rank tile, meter track, `kbd`, grey badge, `.pill.on`, icon-tile |
| `--line` | #2F2C2E | 1px card borders, hairlines between rows and sections |
| `--line-2` | #3B383A | borders of controls (button, pill, tag) |
| `--text` | #F4F2F3 | level 1: titles, names, numbers |
| `--text-2` | #B6B3B5 | level 2: subtitle, secondary labels, inactive nav, button icons |
| `--text-3` | #959294 | level 3: units, captions, markers, idle rows, placeholders |
| `--accent` | #7256F6 | filled primary button, checked box, switch on |
| `--accent-hi` | #AC9CFF | violet text: "Worth adding" tile line, violet badge, mini-add, worth-adding glyph |
| `--green` | #49DE80 | top-3 meters, live dot |
| `--green-dim` | #378855 | all other meters |
| `--amber` | #F2A94B | note text, amber badge text |
| `--red` #F2575D, `--teal` #3FD0C4 | | defined, not used by C (Appendix A) |

Fixed colours outside the variables (all used by C):

| Hex | Role |
| --- | --- |
| #E9B949 on #2A1E02 | rank 1 tile (gold) |
| #C5C9D1 on #1D2027 | rank 2 tile (silver) |
| #C58853 on #261403 | rank 3 tile (bronze) |
| #3A383A | selected row: rank tile fill and meter track |
| #3D3A3C | installed agent tile fill (`.ag.on`) |
| #666365 | dashed ring of a missing agent tile |
| #8672F0 ring, #2B2543 fill | "worth adding" missing tile (glyph `--accent-hi`) |
| #6A58C9 | dashed border of the Add (`.mini-add`) button |
| #5A5759 | checkbox border (`.cb`) |
| #3E3122 / #312D3E / #27392E | badge fills: amber / violet / green (text = the matching token) |
| #33291D | note fill (text `--amber`) |
| #8B6CFF to #6247EA | brand logo gradient, 145deg |
| #FF5F57 #FEBC2E #28C840 | traffic lights (inline in `sidebar()`) |
| #fff | text and icon on `--accent` |

### Type: Geist 400 and 500 only, Geist Mono 400 for `code`. Body 14px/1.4. No other weight.

| Size / weight | Where |
| --- | --- |
| 25px / 500, line 1.2, tracking -.015em | page title (`.head h1`) |
| 24px / 500, tracking -.01em | stat number: tiles (`.tile.stack strong`) and panel `.stats strong` |
| 17px / 500, line 1.3 | panel title (`.rail.one .rail-title h2`) |
| 15px / 500, tracking -.01em | brand name |
| 14px / 400 | page subtitle (`--text-2`), nav items, header button |
| 13.5px | list rows, card-head `h4` (500), pills, agent rows, prose (line 1.55) |
| 13px | small buttons (500), note, sidebar counts and status, subtitle in panel |
| 12.5px | units, captions, stat labels, tile sub-line, nav group label, card-head right label |
| 12px / 500 | rank tile number, badge, mini-add |
| 11.5px | `kbd`; 11px / 500: letter fallback inside an agent tile |

### Radii
14px cards, tiles, right panel · 12px workspace card · 10px field, button, sidebar search, nav item, note · 9px list row (only place) · 8px small button, brand logo · 7px mini-add · 6px badge, rank tile, agent tile · 5px `kbd`, checkbox · 3px meter · 999px pill · 50% dots.

### Spacing (the steps C actually uses; there is no scale, see Appendix B)
2 nav gap · 3 strip gap, tile sub-line gap · 5/6 small gaps · 8 filter gap, button gap · 10 header tools, row gaps · 12 tile gap, panel-row gap · 14 split gap, list column gap, card top padding · 16 page top rhythm, panel first section · 18 card side padding (list) · 20 stats divider padding · 22 panel side padding · 24 main bottom · 32 main side padding.

### Control heights
| Height | Control |
| --- | --- |
| 40px | header search field and header button (`.field`, `.btn`) |
| 38px | sidebar search; one agent row in the right panel |
| 36px | nav item; every button inside `.rail` (see Appendix B 1) |
| 32px | filter pill, dropdown pill |
| 30px | `.btn.sm` as declared (applies only outside `.rail`); width of icon buttons |
| 22px | badge, mini-add, rank tile (24 wide) |
| 20px | agent logo tile; 16px checkbox; 6px meter |

Icons: Lucide outline, stroke 1.7, sizes 12 to 17 (nav 17, buttons 14/15, markers 13, tile label 15).

## 2. Window skeleton, 1440x900 (body is fixed, `overflow:hidden`)

`.app` = grid, 240px sidebar + one column.

| Zone | Rule |
| --- | --- |
| Sidebar `.side` | 240px, padding 0 12px 12px, right border 1px `--line`. Top to bottom: traffic lights (42px tall, 12px dots, 8px gap) · brand row (44px: 28px gradient logo, name, panel-toggle icon at right) · search (38px, `⌘K` kbd) · `nav` (36px items, 2px gap; counts right, 13px `--text-3`) · footer pinned to bottom. |
| Nav groups | no label: Inbox · "Equipment": Skills, Subagents, Hooks, Rules · "Upkeep": Clean, Limits, Activity (green dot + "1 running") · "Setup": Agents. Label 12.5px `--text-3`, padding 16px 10px 6px. Active = `--raised` fill, weight 500, white icon. S10: unchanged. |
| Sidebar footer | status row (46px, top hairline, "Usage · last 24 days", green dot) · workspace card (`.ws`: 5-logo strip, "5 pinned · 6 tracked · 8 found", chevrons). |
| `.main` | padding 0 32px 24px, column flex. Content width ≈1136. |
| Header `.head` | padding-top 16px; left: title 25px + subtitle 5px below (one sentence, 14px `--text-2`); right: search field 260px wide + one 40px button, 10px gap, 4px down. |
| Tiles `.tiles` | margin-top 22px, 4 equal columns, 12px gap (≈275 each, ≈102 high, first at y≈93). |
| Filter row `.filters` | margin-top 20px, 8px gap, pills left, `.gap` spacer, one dropdown pill at the right edge (y≈215). |
| Split `.split-c` | margin-top 14px, `flex:1`, grid `minmax(0,3fr)` + `minmax(0,2fr)`, 14px gap (ND34, which replaces D11): list 60%, panel 40%. Ends at y≈876 (24px bottom margin). |

## 3. Components

All helpers below are in `build.mjs` unless noted; CSS in `base.css`.

**Stat tile** (`tileB(icon,label,value,unit,sub,tone)` → `.tile.stack`). Answers "how many". Card (surface, 1px `--line`, 14px radius, padding 15px 18px 14px). Rows: label 12.5px `--text-2` with 15px icon in `--text-3`; number 24px + unit 12.5px `--text-3` (baseline, 8px gap); sub-line 12.5px `--text-3`, tone `v` = `--accent-hi`, `g` = green, `a` = amber. C: Installed / In use / Never used / Worth adding (D2, S11).

**Filter pill** (`pill(label,on)` → `.pill`). 32px, padding 0 13px, 1px `--line-2` border, 999px, 13.5px `--text-2`. On: `--raised` fill, border `--raised`, `--text`, 500. Label "Name · count". **Dropdown pill** (`drop(label)` → `.pill.drop`): text `--text`, padding-right 10px, 14px chevron in `--text-3`. One per row, at the right (S5).

**Badge** (`badge(label,tone,icon)` → `.badge.<tone>`). 22px, padding 0 8px, 6px radius, 12px/500, optional 12px icon. Tones: amber, violet, green (tinted pairs above), grey (`--raised` + `--text-2`). Use for a state that has no action ("Too new" + clock, "Open only" + lock, "Pinned 1" + pin).

**Agent logo tile** (`chip(key, has)` → `i.ag`). 20x20, 6px radius, one-colour mark (Simple Icons path, 13px, `currentColor`) from `vendor/marks.json`; no mark: first letter, 11px/500. `has`: `true` installed = `#3D3A3C` fill, `--text`; `false` missing = same mark at 75% opacity, `--text-3`, 1px dashed `#666365` ring, no fill; `null` neutral (identity only: sidebar, agent rows, config) renders as installed. Name is always in `title`. **Worth adding** (list rows with `.worth`, missing tiles only): ring `#8672F0`, fill `#2B2543`, glyph `--accent-hi`. **Strip** (`strip(skill)` → `.strip`): 5 tiles in pinned order, 3px gap (S9, S16). Order from `AG`: Claude Code, Codex, Gemini CLI, Cursor, OpenCode.

**Ranked list row** (`rowAll(st)`, in `build.mjs`, not in `lib`; `ol.all > li`). Card `.all-card` (padding 14px 18px 8px) holds a card-head ("All skills · most used first" left, "Sessions · last 24 days" right) and `ol.all` where rows share the height (`flex:1`, ≈40 each at 14 rows). Grid `26px | name 1fr | strip auto | 84px | 30px`, 14px column gap, padding 0 10px with margin 0 -10px so the highlight bleeds out, 9px radius, 13.5px. Hairline between rows = `box-shadow 0 -1px 0 --line`.
- Rank tile `.num` 24x22, 6px radius, 12px/500, `--raised` fill, `--text-2`. Ranks 1 to 3 `.r1 .r2 .r3` = gold, silver, bronze (D8); 4 and up grey; unranked `.num.none` (empty, transparent).
- Name `.nm` 13.5px, one line, ellipsis; full name in the `li` `title` (S30). Marker `.mk` after the name: lock (plugin) or clock (new), 13px `--text-3`, wording in its `title` (S20).
- Meter `.r-bar` 6px, 3px radius, track `--raised`, fill = sessions/67 of the track: `--green` for the first 3 rows, `--green-dim` after. Number `b` right-aligned 500.
- Idle row `.idle` (0 sessions): name and number `--text-3`, weight 400, no bar. Unknown sessions: "–" (S19).
- Selected row `.on`: `--raised` fill, hairline removed, name 500, rank tile and track `#3A383A`.
- Select mode (`.all-card.picking`): grid gains `18px` first column with `.cb` (16x16, 5px radius, 1.5px `#5A5759` border; checked = `--accent` fill + white check; `.cb.dis` 35% opacity for plugin skills). Ticked rows render as `.on` (S32).

**Right panel** (`panel(sections, actionsHtml)` → `aside.rail.one > section.card`). One card, border 1px `--line`, 14px radius, padding 0 22px, flex column. Sections `.sec` (padding 13px 0, first 16px top) separated by 1px `--line` hairlines (S27). Parts, in order, each optional:
1. Title section `titleSec(name, sub, rankNo)`: `h2` 17px (wraps) + rank tile at the right (same medal rules); sub-line 13px `--text-2` "Most used skill · editable" / "Never used · editable" / "Worth adding · editable".
2. Prose (`.prose.flush`): description, 13.5px, line 1.55, `--text-2`, max 62ch. Only when a description exists.
3. Agent block `agentBlock(name, act)` (in `build.mjs`, not in `lib`): `.stats` row = 2 or 3 figures (label 12.5px `--text-3`, number 24px, unit 12.5px; divided by 1px hairline + 20px padding): "Sessions · last 24 days", "Installed in N of 5 agents", "Added Nd ago" only when known (S3). Then `.a-head` ("Agent" / "Sessions" when a split exists) and `ul.agents`: one 38px row per pinned agent, hairline above: logo tile, name 13.5px (missing = `--text-2` + "Not installed" unless `act`), `.a-use` (190px: 6px meter `--green-dim` + number; "–" when no split, S2/S35), then the agent's action: trash icon (`.row-act`, `--text-3`) or **Add** (`.mini-add`: 22px, dashed `#6A58C9`, `--accent-hi`, 12px/500, plus icon).
4. Idle sections (task lists): card-head ("Never used" / "Worth adding" + "4 skills") then `ul.acts` of **task rows** `rowAct(name, subHtml, rightHtml)`: 9px vertical padding, hairline between, name 13.5px (ellipsis), under it 12.5px line "strip + short value" (`41d`, count), buttons at the right (6px gap): Keep + Remove, or `Add to` (+ caret), or a grey badge (S28).
5. Note (`.note`): amber text on `#33291D`, 10px radius, 13px, info icon (removal review).
6. Action group (`.sec.actions`, `margin-top:auto`, 6px gap, padding 12px 0 14px, top hairline): text buttons left (first is `.primary` filled), `.gap` spacer, icon buttons right (D10, S29).

**Buttons.** Header: `btn(icon,label,cls)` = `.btn` 40px, padding 0 15px, 10px radius, 14px/500, surface fill, `--line-2` border; `.primary` = `--accent`. Panel: `sbtn(label,icon,cls,caret)` = `.btn.sm`, 13px, padding 0 11px, 8px radius, natural width, 36px high there (declared 30px, Appendix B 1); `ibtn(icon,title)` = `.btn.sm.icon`, 30px wide, 15px icon, `title` carries the name. Icon-button set: file (Open SKILL.md), folder (Reveal in Finder), trash (Remove), x (take out of selection).

**Sidebar nav item** (`nav(key,icon,label,em,active,extra)` → `nav a`). 36px, 12px gap, padding 0 10px, 10px radius, 17px icon `--text-3`, label `--text-2`, count `em` 13px `--text-3` pushed right; `.on` as above.

**Table row** (Agents page, `.tr/.td`, grid per page). Header row 12.5px `--text-3`; rows 13.5px, hairline above; agent = neutral logo + name; found = dot + word; track = `.sw` switch (30x18, `--accent` on); pin = violet badge or `Pin` small button. Page-local CSS lives in the page module.

## 4. Rules of use

| Rule | Id |
| --- | --- |
| Page reads: how many, then which, then which agents, then sessions, then the rest. A row reads name, agents, sessions. | D1 |
| Four stat tiles stay, in this order. No "Most used" tile (the list says it). | D2, S11 |
| "Missing somewhere" is raised only for used-a-lot skills; the rest is behind "see all". Used a lot = 20 sessions or more. | D3, S12 |
| Rows carry little text. A row is exactly: rank tile, name, strip, meter, number. No second line, no text badge. | D4, S18 |
| Most used first. Ranks 1 to 3 wear gold, silver, bronze on the rank tile; 4 and up grey; only used items are ranked; no sort control. | D5, D8, S23, S6 |
| Things to decide live on the list and, when nothing is selected, in the panel as two task lists. | D6, S28 |
| One number per row: the session count. No "2/5", no days column. | D7 |
| Buttons small, natural width, grouped at the bottom of the panel; first text button filled; open / reveal / remove are icon buttons with `title`. | D10, S29 |
| List 60% of the split, panel 40%. | ND34 (replaces D11) |
| Wherever an agent is identified, use its logo tile; the name is text in the panel and `title` on strips. One treatment for every agent: one colour, no brand colours. | ledger intro, S9 |
| Missing agent = same logo dimmed with a dashed ring, never an add button on the strip. Worth adding = violet dashed ring plus tint. | S16, S21, S31 |
| Idle item: name and number dimmed, no bar, no badge. Unknown count shows "–". Amber is for medals and the note. | S19 |
| Plugin item: lock after the name; new item: clock; full wording in `title` and in the panel. Plugin items cannot be ticked. | S20, S32 |
| Hidden until selected: description, SKILL.md and Reveal actions, per-agent split (only when data exists), "Added" (only when known), rank number in the panel title, folder paths (behind Reveal). | S1, S2, S3, S4, S24 |
| The agent filter is one dropdown ("All agents"), not pills. | S5 |
| Select mode: checkbox column, header button reads "Done", panel becomes "Review removal" with the move-to-Trash and Cancel buttons at the bottom. | S32 |
| Sidebar and footer unchanged between pages. | S10 |

## 5. How to draw the next page

1. Create `src/pages/<name>.mjs`: `export default (lib) => [{ file, title, active, body, css }]`. `file` = output name without `.html`; `title` = `<title>`; `active` = nav key (`inbox skills subagents hooks rules clean limits activity agents`); `body` = HTML placed inside `main.main`; `css` = page-local CSS appended after `base.css` (prefix every selector with a page class, as `.split-agents` does).
2. Body skeleton, in order: `head(sub, tools, title, searchLabel)` · optional `section.tiles` of `tileB(...)` · `div.filters` of `pill()` and a final `drop()` after `<span class="gap"></span>` · `div.split-c` with a `section.card` list on the left and `panel([...],actions)` on the right. Do not change the 584px / rest split or the vertical rhythm (22 / 20 / 14).
3. Per row or tile, find the part in section 3 first. If none fits, state the missing part to the owner before drawing; do not invent a variant.
4. Every agent mention is a `chip()`; every count is a `title`d number; copy uses " · " separators and sentence case.
5. Draw each state the page has (idle, selected, select mode) and the bad-data row (long name, 0, unknown).
6. Rebuild with `src/shoot.sh <file>`; compare against `out/skills-c.png` side by side.

`lib` helpers (returns a string unless noted):

| Helper | Returns |
| --- | --- |
| `I(name,size,cls)` | inline SVG icon; `P` = the path dictionary (add `P.name = '<paths in 24x24>'`) |
| `AG` (array), `NAME` (key → agent name), `SK` (skill → [has x5, sessions]), `LONG`, `cnt(skill)` | data (not strings) |
| `chip(key,has)` | one agent logo tile (`true`, `false`, `null`) |
| `strip(skill)` | the 5-tile strip for a skill in `SK` |
| `inst(skill,{path,act})` | `ul.inst` agent list (older form of the panel agent block) |
| `head(sub,tools,title,search)` | page header |
| `btn(icon,label,cls)` | 40px header button |
| `pill(label,on)` / `drop(label)` | filter pill / dropdown pill |
| `badge(label,tone,icon)` | tinted badge |
| `tileB(icon,label,value,unit,sub,tone)` | stat tile |
| `panel(sections[],actionsHtml)` | the right panel; sections are HTML strings |
| `sbtn(label,icon,cls,caret)` / `ibtn(icon,title)` | small text button / small icon button |
| `rowAct(name,subHtml,rightHtml)` | task row for a panel list |

Not in `lib` (copy-prone, see Appendix B 6): `rowAll`, `agentBlock`, `titleSec`, `cols`, `sidebar`, `page`.

## Appendix A. CSS in `base.css` not used by the approved pages

Checked against option C states, the helpers, and `pages/agents-config.mjs`. Nothing deleted.

- **Option A (decision queue):** `.split-a .list .item .item-ic .item-body .item-top .item-time .item-meta .item-line .list-foot .detail .d-head .d-title .d-actions .chips .chip .d-body .d-main .inner .inner-head .prose(.sub) .code .c-dim .c-key .c-head .d-side .minor .tile` (plain `.tile`, `.tile-ic` and its colour variants `.amber .violet .green .teal`), `.steps`, `.kv` family (`.kv .kv.flush .kv.after .kv.legend`), `.links` family (`.links .links.two .links.tail`), `.link .link.hi`, `.btn-row`, `.btn.wide`, `.badges`, `.tag`, `.sel-count`, `.filters.tight`.
- **Option B (coverage table):** `.split-b .table.five .tr/.th variants .c-check .c-name .c-ag .c-use .c-flag .cell-yes .cell-add .cell-add2 .cell-plus .nope .lockbox .cb.mixed .panel .panel-top .h-row .muted-s .btn.ghost`, `.table .tr.on`.
- **Earlier option C and its right rail:** `.rank` family (`.rank li .num .r-cli .r-bar b`), `.split-c .rail .card:last-child` rules, `.rail .card` rules for the non-`one` rail (still used only as a base), `.big .stack-bar .pair .col`, `.cols` (CSS and `cols()` in `build.mjs`: never called), `.rail .steps/.links` overrides, `.inst` (kept only by `inst()` in `lib`).
- **Dead since the Agents page moved:** `.split-cfg`, `.table.cfg .tr` grid (the page overrides it), `.c-use`-style cfg leftovers, `.menu .menu-host .menu-item` (never drawn), `.ws-av`, `.dot.v`, `.dot.a`, `.ic.g`, `.ic.dim`, `.badge.green`, `.badge.amber`, `.tile.stack em.g/.a`, `--red`, `--teal`, `--inset`.

## Appendix B. Open items

1. **Small button height.** D10 says 30px and `.btn.sm` declares 30px, but `.rail .btn{height:36px}` (later, same specificity) wins, so every panel button renders 36px; the Agents table overrides to 26px. Decide one small height (30 or 36) and delete the other rule.
2. **Row height is not defined.** List rows are `flex:1` shares of the card (≈40 at 14 rows); another count changes the height, and the body is fixed at 900px with `overflow:hidden`, so a longer list is clipped with no scroll. Next pages need a fixed row height plus a scroll rule.
3. **Greys outside the tokens.** Seven one-off greys (`#3A383A #3D3A3C #4A4749 #5A5759 #666365 #6E6B6D #D0CDCF`) and two violet dashed colours for one idea (Add button `#6A58C9`, worth ring `#8672F0`; an older `#7B66E0` is overridden). Promote to tokens or merge.
4. **Panel padding.** List card 18px at the sides, right panel 22px; list rows bleed 10px, panel hairlines do not.
5. **Meter colour logic.** List: bright green by row position (first 3, not by rank class), so it stops being "top 3" if an unranked row sorts there; selected row does not brighten (the rule exists only for dead `.rank`); panel meters are always dim green, even for rank 1.
6. **Builders outside `lib`.** `rowAll`, `agentBlock`, `titleSec`, `sidebar` live in `build.mjs`; a new page that needs a ranked row must copy it. `tileB` carries the option B name; `head` defaults to "Skills"; nav counts are hard-coded.
7. **Type scale is noisy.** 11, 11.5, 12, 12.5, 13, 13.5, 14 are all in use; 12.5 / 13 / 13.5 are doing the same job in different places. `.tile strong` is 23px in the dead A tile and 24px elsewhere.
8. **Radii and heights with one use each:** 9px row, 7px mini-add, 38px side search and agent row (next to 36 and 40), 26px cfg button.
9. **Missing states.** No hover, pressed, focus, keyboard-selected or loading state exists for rows, pills, buttons or nav; only `.cb.dis` and `.sw.dis`. The SwiftUI build needs them drawn first.
10. **Strip meaning differs by place.** The violet "worth adding" ring appears only on list rows; the same missing tile in the panel agent block and in task rows is plain grey. Neutral (`null`) tiles look identical to installed ones.
11. **Agents page vs Skills.** List 680px (Skills 584px), `.dot.n` and `.sw` colours defined in the page or base without tokens, long override selectors (`.split-agents .rail.one ...`); not covered by D12.
12. **Duplicates.** `.btn.sm.primary` re-sets a border already set by `.btn.primary`; `.btn.icon` (flex `!important`, 36px width) and `.btn.sm.icon` (30px) both exist; `.num` is defined twice (`.rank .num`, `.num`); `.rail .steps li:last-child{padding-bottom:0}` is written twice.
