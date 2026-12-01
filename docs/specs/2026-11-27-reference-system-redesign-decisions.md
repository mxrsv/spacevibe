# SpaceVibe: redesign on one reference system, decision ledger

Date: 2026-11-27
Status: active ledger, last row ND39 on 2026-12-01. Every collision with the multi-CLI spec of 2026-11-19 is settled (see "Compared with the multi-CLI spec"); that spec was rewritten in place for them on 2026-11-28. The Skills page is approved by the owner's eye in dark (ND12); nothing is built. Where this ledger and an older interface document disagree, this ledger wins for the pages it covers, and the older document is fixed or frozen when that page is rebuilt.
ID namespace: `ND<n>` is a decision of this ledger. `NDS<n>` is a line settled by the agent and shown to the owner, who corrected none of them. `NDF<n>` is a fact read from the core or from a vendor's documentation.

Source: one working session with the owner on 2026-11-27 (three rounds on what the Skills page shows, then a question-by-question round with the repo's vocabulary and the core's code open). Owner's words are quoted verbatim in Vietnamese (W20).
Mock and screens: [`mocks/redesign-2026-11-27/`](../../mocks/redesign-2026-11-27/README.md). Requirements for the first page: [Skills page spec](2026-11-27-skills-page-redesign.md).

## Problem

More than ten mock rounds for the Skills page were judged correct but not beautiful. The cause found on 2026-11-27: there was no visual reference, and each round carried the previous mock's structure along. The owner then picked one reference design system (two screens of one author: a light review-inbox page and the same system in dark) and asked for a redesign of the whole window in it, dark first, keeping only page names, real data and real actions.

## Decisions

| ID | Decision | Owner's words |
| --- | --- | --- |
| ND1 | Reading order of a list page: how many items there are, which ones, which agents have each, then how often it is used and the rest. The main element of the Skills page is one list of every skill; a row reads name, agents, sessions. | "đầu tiên là xem đang có bao nhiêu skills, thứ 2 là đang có những skill gì, skill đó đang apply cho những agent nào rồi mới đến số lần sử dụng skill đó và các thông số khác" |
| ND2 | The row of four stat tiles under the page header stays. | "giữ" |
| ND3 | A skill some agent lacks is raised only when the skill is used a lot; the rest is behind "see all". | "b" (option: only when used a lot and missing elsewhere) |
| ND4 | List rows carry little text: a few important numbers only. | "trong danh sách không cần hiển thị text quá nhiều, một vài con số quan trọng thôi" |
| ND5 | The list is ordered most used first, and the top three look ranked. | "dùng nhiều nhất trước và top 1,2,3 có màu khác biệt trông như kiểu rank ấy" |
| ND6 | Things to decide (never used, worth adding) live on the list and in the right panel, not in separate cards under the list. Guess accepted: the owner answered the question with ND4 and picked no other option. | (ND4, in answer to this question) |
| ND7 | The only number on a row is the session count. | "số phiên đã có rồi mà, nên giữ như hiện tại" |
| ND8 | The top three rank tiles use medal colours: gold, silver, bronze; rank 4 and below are grey. | "A" |
| ND9 | The frame is accepted: one ranked list, the right column as one continuous panel, the two task lists shown in that panel when nothing is selected. | "ok bộ khung đã ổn hơn nhiều rồi" |
| ND10 | Buttons in the right panel are only as large as they need to be and sit as one group at the bottom of the panel. | "các button này không cần size to lớn quá, chỉ vừa size đủ dùng là đủ, và cụm button cho xuống dưới đáy của cột phải đó" |
| ND11 | Replaced by ND34 on 2026-11-28. Was: the list is narrow and the right panel wide. | "thu hẹp danh sách lại, cho cột phải rộng thêm" |
| ND12 | The look of the Skills page is approved, dark theme, as drawn in the mock's `skills-c` states. Not covered: the light theme, the other pages, any code. Given on the Geist typeface, before ND23; the owner has not yet looked again in Inter. | "ok giao diện ổn rồi đó" |
| ND13 | Kind marks on every page: the page's sidebar icon beside the page title, the same icon before the selected item's name in the right panel, and the kind word leading the panel's sub-line. No colour per page. | "Áp dụng" |
| ND14 | Six review points on the Skills page are accepted: a violet ring on the selected row; a close control on the panel; a "see all" way to the skills some agent lacks; the skill's `SKILL.md` reachable in the panel; no dashed ring on a missing agent tile; fixed-height rows with the list scrolling inside its card. | "nhận cả O1–O6 đi" |
| ND15 | For this work the agent may read the core (`core/`), `GLOSSARY.md`, `PRODUCT.md` and the two decision ledgers. Interface code under `Sources/`, `docs/DESIGN-LANGUAGE.md`, `mocks/` of earlier rounds and older scratch folders stay unread, so that the old interface cannot leak into the new one. | "đồng ý nới theo ba dòng trên" |
| ND16 | The word for Claude Code, Codex, Cursor and the like is "agent". Several supported tools are not command-line tools, so "CLI" no longer fits. "Subagent" stays the word for a delegated worker. | "theo đề xuất" |
| ND17 | "Dead" names a hook whose command points at a script file that no longer exists. "Never ran" is an intact hook with zero runs. A dead hook is counted as dead and not again as never ran. | "giữ Dead theo đề xuất" |
| ND18 | "Wide allow" is the one term for an `allow` rule that opens a whole tool with no narrowing (`Read`, `Edit`, `Read(*)`). A wide `ask` or `deny` is not called that and is not flagged. | "wide allow theo đề xuất" |
| ND19 | The six-part summary of a rule file is called "capabilities". It stays on the Rules panel as one compact row, a summary and not the main part. | "capabilities theo đề xuất" |
| ND20 | Found, tracked, pinned. Pinning needs tracking, tracking needs the agent to be found. Turning tracking off for a pinned agent unpins it, after asking once. Pinning a sixth never pushes one out silently: the person chooses which one it replaces. Main pages show and count only the pinned agents; a tracked agent that is not pinned appears only in the "All agents" menu and on the Agents screen. | "nhận cả bốn luật theo đề xuất" |
| ND21 | The first version built from this design has five agents, as the approved Skills page shows, so the core learns the agents beyond Claude Code and Codex before or together with the interface. Chosen against the agent's recommendation (two agents first). | "5 agents" |
| ND22 | The five are Claude Code, Codex, Gemini CLI, Cursor, OpenCode. The three new ones are supported for Skills only in the first version; on Subagents, Hooks and Rules they read "not supported yet". | "giữ ba tên theo đề xuất" |
| ND23 | The typeface is Inter, the file the app already bundles. | "Inter theo đề xuất" |
| ND24 | Every interface icon comes from Lucide. | "chốt lucide" |
| ND25 | An agent "has" a skill when it can read it, from its own folder or from another agent's folder it also loads; not when a folder sits in its own directory. | "đọc được theo đề xuất" |
| ND26 | "Add" copies the skill into the target agent's own folder, not into the shared `~/.agents/skills`. Copies are never hidden: an agent that reads one skill from several folders says so. SpaceVibe does not keep copies in sync. | "theo a" |
| ND27 | Gemini CLI stays among the five as the one easiest to swap, and nothing is built specially for it: the core describes an agent as one configuration row (name, own skills folder, the other folders it also reads). | "giữ Gemini CLI theo đề xuất" |
| ND28 | The supported set is the ten of the multi-CLI spec (MC4): Claude Code, Codex, OpenCode, Copilot CLI, Antigravity CLI (with `~/.gemini` for remaining Gemini CLI users), Cursor CLI, Qwen Code, Goose, Cline CLI, Droid. The five of the first version are Claude Code, Codex, OpenCode, Cursor CLI and Antigravity CLI. This amends ND22 (Cursor is Cursor CLI; "Gemini CLI" is Antigravity CLI with `~/.gemini`) and settles what ND27 left open; the mock's twenty placeholder names are gone. The wave order of MC19 and MC20 has to change so that OpenCode, Cursor CLI and Antigravity CLI come first. | "Theo đề xuất gộp" |
| ND29 | "Agent" stays the word, confirmed with the multi-CLI spec open: this replaces MC13 and MC-R14 there. The reason is the owner's own usage (also in the words behind MC1) and `PRODUCT.md`, not that some tools are not command-line tools: all ten are. | "Giữ \"agent\"" |
| ND30 | Two passes. Pass one: Skills for the three new agents of the first version together (OpenCode, Cursor CLI, Antigravity CLI), so the Skills page ships with five. Pass two: each agent to full depth, one per wave, as the multi-CLI spec orders. Kept from that spec in both passes: a real-install check before shipping (MC6) and no guessed numbers (MC1), so in pass one the new agents' session counts read "not measurable". This amends MC1 and MC2 and settles the depth of ND22. | "ok chốt" |
| ND31 | An agent has no identity tone. It is recognised by its own mark, drawn in one treatment for all; an agent with no usable mark shows a letter tile. This replaces the identity tones of MC3 and MC14, the specimen sheet of MC23 and the tone half of MC-R12. | "agent không cần tông, nhận diện theo logo của chính nó" |
| ND32 | Where agents are managed, and what is compared. The list of agents is its own screen, "Agents", not a group in Settings. Main pages show, count and compare the pinned agents only; an agent that is tracked and not pinned is reached through the "All agents" menu. A newly found agent is tracked by itself (MC9 stays) and is never pinned by itself: when fewer than five are pinned the app suggests pinning it. On the interface "installed" and "enabled" read "found" and "tracked". This replaces MC-R4 and the comparison clause of MC3. | "nhận" |
| ND33 | Build first, improve later: launching early has priority. The question round stops here; what is still open (the "Open" list, the lines under "Settled by the agent", the unread interface records) is handled while building or after, and does not hold the build back. Reading the interface code and the older interface records is needed to build and is allowed from here on; ND15's limit was for drawing the mock. | "tạm thời cần build trước đi rồi tối ưu nhiều cái sau, vì ưu tiên ra mắt sớm" |
| ND34 | The list takes 60% of the page's width beside the sidebar and the right panel 40%, at every window width. It replaces ND11: seen in the built app on 2026-11-28, the wide panel left an empty band between a task's name and its buttons. To check again when five agents are pinned (ND21): the selected skill's panel has one row per agent and less room. | "tôi nghĩ chia 60/40 vẫn là đẹp hơn", then "làm" |
| ND35 | On the Skills page a skill that appears in no scanned log is labelled "Never used", as the approved mock says. The glossary's "Never ran" stays the term on every other page until that page is redrawn. | "dùng Never used" |
| ND36 | An agent's logo keeps its brand colour. This amends ND31: still no identity tone and still the mark only, but the marks are not redrawn in one treatment. | "dùng logo agent màu thương hiệu" |
| ND37 | The first version has five agents (ND21 stands). Where launching early (ND33) pulls against it, the five agents win. | "5 agents" |
| ND38 | A skill or subagent that an agent SpaceVibe cannot count also reads (OpenCode, Cursor CLI, Antigravity CLI, or an agent with no logs scanned) is not called "Never used" and is never suggested for removal: zero counted sessions elsewhere say nothing about that agent. It reads "not known". Asked after the build review of 2026-11-28 showed such a skill suggested for removal from three agents at once. This replaces "Never ran is judged over measured CLIs only" in RD-R10 of the redesign spec of 2026-11-20. | "Không gợi ý xoá" |
| ND39 | The first launch (no `<data>/agents.json` yet) pins only the agents with evidence of real use: for Claude Code and Codex, at least one non-empty session log where the usage scan looks for it. An agent found only by its folder or its command is tracked and not pinned; the three skills-only agents keep no countable log yet, so they are never pinned by default. When no agent has such evidence, every found agent is pinned as before, so a fresh install is not empty. An existing `agents.json` is never rewritten. Asked on 2026-12-01 after an owner with `cursor-agent` installed and no Cursor subscription found Cursor CLI pinned. This narrows the agent's first-launch choice recorded under "Inferred, not decided" in the multi-CLI spec, and ND32 ("never pinned by itself") now holds for every agent without that evidence. | "ok" to the proposal "chỉ tự pin agent nào có dấu hiệu đã dùng thật (có session log), không pin agent chỉ có thư mục hoặc binary" |

Also decided in the same session, outside the numbered rows: an earlier option with a comparison table (five agent columns) was dropped by the owner ("với option B phải ngước lên trên để xem logo nào xong phải ngước xuống nhìn logo agent đó có đang được checked không, thì đây là 1 option failed"); agent logos identify an agent wherever one is shown, because a logo is recognised faster than text ("trong các design những chỗ cần thêm logo agent hãy thêm vào, logo agent nhận diện tốt hơn là text"); and writing these decisions into the repo on a branch ("theo rec").

## What this ledger replaces

Rows of the [Linear identity ledger](2026-11-06-spacevibe-linear-identity-decisions.md) that no longer hold for the pages of this redesign. Each keeps its text there; this table is the pointer.

| Old | What it said | Replaced by |
| --- | --- | --- |
| D3, D4 | The single reference is the Linear desktop app, colour included. | The reference system of 2026-11-27 (Problem, above) |
| D39, D46 | `CLI` is Claude Code or Codex and is never called an agent; `Agents` names a page only. | ND16 |
| D43 | One page `Agents` holds Skills, Subagents, Hooks and Rules. | Skills, Subagents, Hooks and Rules are pages of their own in the sidebar; "Agents" is the configuration screen (ND16, ND20) |
| D9, D19, D32, D58, D72 | Icon sets: MingCute for categories, Phosphor for sidebar and content, own verdict glyphs. | ND24 |
| D21, D31 | A strip of CLI logos ends each row; a logo is a toggle that adds or removes. | The strip stays but is not a control; add and remove are in the right panel (ND25, ND26, NDS3) |
| D23, D33 | Run counts appear only in the detail pane; the list has no count or bar. | ND1, ND5, ND7 |
| D68 | The mock of 2026-11-07 is approved and frozen as the build reference. | ND12 for the Skills page |

D7 ("Inter stays") is confirmed by ND23. The states of D24 and D63 (Ran, Never ran, Dead, Missing, Unmeasurable) keep their meaning; ND17 and ND25 sharpen Dead and Missing.

Not compared, because ND15 keeps them unread: the redesign spec of 2026-11-20 and its build plan, the design-system spec of 2026-11-21, the Skills and Subagents rework spec of 2026-11-24 (`SK1` to `SK17`), and `docs/DESIGN-LANGUAGE.md`. Each of them is likely to overlap with this ledger. They must be read and reconciled before anything is built; until then their `Status` lines are unchanged.

## Compared with the multi-CLI spec

The [multi-CLI spec](2026-11-19-multi-cli.md) (decided 2026-11-19, `MC1` to `MC29`) was read on 2026-11-27 with the owner's leave ("Đọc đi"), after ND1 to ND27 were settled without it. The two records were decided eight days apart by the same owner and disagree in the places below. Every row was settled by ND28 to ND32, and the multi-CLI spec was rewritten in place for them on 2026-11-28.

| Topic | Multi-CLI spec | This ledger | State |
| --- | --- | --- | --- |
| The word | MC13, MC-R14: "CLI" means any supported CLI; "agent" means a subagent only; no label calls a CLI an agent. | ND16, ND29: the word is "agent". | Settled by ND29: MC13, MC-R14 and its acceptance check are replaced. |
| Which tools | MC4: ten: Claude Code, Codex, OpenCode, Copilot CLI, Antigravity CLI (with `~/.gemini` for remaining Gemini CLI users), Cursor CLI, Qwen Code, Goose, Cline CLI, Droid. Amp, Kiro CLI and Aider are out; IDEs (Cursor IDE, Windsurf) are out of scope. | ND22: five for the first version: Claude Code, Codex, Gemini CLI, Cursor, OpenCode. The mock's Agents screen lists 20 names, among them Aider, Amp, Kiro, Windsurf, Zed, Warp. | Settled by ND28: the set is MC4's ten; the first five are Claude Code, Codex, OpenCode, Cursor CLI, Antigravity CLI. |
| Gemini | MC4 and its facts: the Gemini CLI consumer tier ended on 2026-06-18; Antigravity CLI replaced it; `~/.gemini` stays for enterprise and API-key users. | ND22, ND27: "Gemini CLI" is one of the five, easy to swap. NDF10 rediscovered the same fact. | Settled by ND28: the fifth is Antigravity CLI with `~/.gemini`. |
| Order | MC19, MC20: Copilot CLI first, then OpenCode, Qwen Code, Droid, Cursor CLI, Goose, Cline CLI, Antigravity. One tool per wave, each in a normal release. | ND21, ND28, ND30: pass one brings Skills for OpenCode, Cursor CLI and Antigravity CLI together; pass two follows the waves. | Settled by ND30. The multi-CLI spec now says it: pass two keeps the order of MC19 and MC20, and a wave whose agent already has Skills adds the rest. |
| Depth | MC1: each tool at full depth (view, write, usage, cost, limits). | ND22, ND30: Skills only in pass one, full depth in pass two. | Settled by ND30: MC1 and MC2 are amended, not dropped. |
| On, off, shown | MC3, MC8, MC9, MC-R3, MC-R4: a tool is installed when its folder or binary exists; installed means on by default; Settings lists all, with a switch; comparisons use the enabled ones. | ND20, ND32: found, tracked, pinned; at most five pinned; main pages count the pinned only; a screen named Agents. | Settled by ND32: detection (MC8, MC-R3) and on-by-default (MC9) stay; the Settings group (MC-R4) and comparison over enabled tools (MC3) are replaced. |
| Shared folders | MC10, MC-R7, MC29: a file several tools read is one row naming every tool reading it (`readBy`); a write names each tool it affects. | ND25: an agent has a skill when it can read it. NDS7: the removal review says how many agents read the folders. | Agree. ND25 is MC10 seen from the page. |
| Copy | MC5, MC-R8: copy only between tools that read the same format; no conversion; an explicit target (MC29). | ND26: "Add" copies into the target agent's own folder; copies are shown, not synced. | Agree; ND26 adds where the copy goes. |
| A concept a tool lacks | MC-R5: a cell state `absent`, distinct from `missing`, never 0, never an add target. | NDS9: "not supported yet", never drawn as missing, never with numbers. | Agree; the label differs. |
| Identity | MC3, MC14, MC23, MC-R12: each tool has its own mark in one colour, or a letter mark, and an identity tone; ten tones on a specimen sheet for the owner's eye. | ND31: the mark only, one treatment for all, no tone. NDS8 fixes what each colour means. | Settled by ND31: the marks stay as MC14 says; the tones, the specimen sheet and its acceptance check are replaced. |
| Registry | MC-R1, MC27, and the plan's port onto `core/internal/cliregistry`: one registry holds every per-tool fact; no code outside an adapter branches on a tool id. | ND27: an agent is one configuration row with no per-agent code. | Agree; ND27 restates MC-R1 without having read it. |

## Settled by the agent, shown to the owner

No owner decision stands behind these lines beyond not correcting them. The mock follows them.

| ID | Line |
| --- | --- |
| NDS1 | The right panel shows one item's detail only when an item is selected; with nothing selected it holds the task lists (never used, worth adding). |
| NDS2 | "Used a lot" in ND3 means 20 sessions or more in the logs' window, and some pinned agent cannot read the skill. The threshold 20 is the agent's. |
| NDS3 | The strip of agent logos always shows the pinned agents in their order. A missing one is the same logo dimmed. There is no control on the strip. |
| NDS4 | A row holds exactly: rank tile, name, logo strip, session meter and number. No second line and no text badge. A plugin item has a lock glyph, a newly added one a clock glyph, each with a title. |
| NDS5 | Only items that were used get a rank number; never-used and unknown ones sit at the end without one. A never-used item is dimmed and shows "0"; unknown usage shows a dash, never 0. |
| NDS6 | Panel actions: the one or two actions that fit the selected item are text buttons on the left, the first one filled only when the page recommends that action; removal of an item that is in use is an icon button. |
| NDS7 | Selecting several items turns the right panel into "Review removal": the ticked items, how many folders move to the Trash, how many agents read them. Plugin items cannot be ticked. |
| NDS8 | A missing tile of a "worth adding" skill has a violet dashed ring. Violet means "worth adding" and nothing else; green is for usage meters; amber marks something that needs attention; red is for failures only. |
| NDS9 | On pages whose items exist for some agents only, the others are named once in a muted line at the foot of the list card ("… not supported yet"), never drawn as missing and never with numbers. |
| NDS10 | Read-only items carry a lock glyph on the row and say so in the panel's sub-line; only the actions that really exist are drawn. |
| NDS11 | Monospaced text (paths, commands, rule patterns) uses the system monospace, so no second font ships. |
| NDS12 | A list longer than its region scrolls inside it. |

## Facts this ledger rests on

| ID | Fact | Evidence |
| --- | --- | --- |
| NDF1 | The core's registry holds only Claude Code and Codex. Found, tracked and pinned do not exist in the core. | `core/internal/cliregistry/registry.go` |
| NDF2 | The core already reads `$HOME/.agents/skills` as a second Codex skills folder; Claude Code does not read it. | `core/internal/roots/roots.go` |
| NDF3 | Rules in a project's shared and local settings files are writable; project-scoped hooks and subagents are not. | `core/internal/rules/store.go`, `core/internal/mutate/items.go` |
| NDF4 | A rule file's capabilities are computed by the core: `Bash(git push *)` counts for Push and deploy only; a bare `Bash` counts for Run and Push; a wide `Read` also opens Secrets. Setting a capability is refused while it is mixed. | `core/internal/rules/grid.go`, `capability-write.go` |
| NDF5 | A hook's runs and errors are totals over all scanned logs. A separate 7-day series exists, and "failing" means errors in the last 7 days. Codex hook runs are unmeasurable. | `core/internal/usage/aggregate.go`, [inventory.md](../internals/inventory.md) |
| NDF6 | Copying a hook from Codex to Claude Code is never refused, also when an identical hook exists; the other direction is refused. | `core/internal/mutate/hook-edit.go`, `items.go` |
| NDF7 | Each of the three new agents has skills as a folder with `SKILL.md`, in a global folder of its own: OpenCode `~/.config/opencode/skills`, Cursor `~/.cursor/skills`, Antigravity CLI `~/.gemini/antigravity-cli/skills`. Re-read from the vendors' pages on 2026-11-28; the earlier row named `~/.gemini/skills` for Gemini CLI. Not checked on a real install. | opencode.ai/docs/skills, cursor.com/docs/context/skills, antigravity.google/docs/skills.md |
| NDF8 | Global folders an agent also loads (2026-11-28): OpenCode `~/.claude/skills` and `~/.agents/skills`; Cursor `~/.agents/skills`, `~/.claude/skills` and `~/.codex/skills`; Antigravity CLI `~/.gemini/config/skills` (shared with the Antigravity app and IDE) and `~/.gemini/skills`, and neither `~/.agents/skills` nor `~/.claude/skills`. Each also loads project folders (`.opencode/skills`, `.cursor/skills`, `.agents/skills`, and for OpenCode and Cursor `.claude/skills`). This corrects the earlier row: Cursor does read `~/.agents/skills`, and Antigravity CLI does not. | as NDF7, antigravity.google/docs/customization-discovery |
| NDF9 | Front matter (2026-11-28). Cursor requires `name` and `description`, and `name` must match the parent folder. OpenCode takes a skill's id from its path and enforces neither a `name` match nor a pattern, so the earlier row was wrong about OpenCode. Antigravity CLI requires `description`; `name` is optional and defaults to the folder. Claude Code requires neither. So a copy can be rejected by Cursor only. | as NDF7 |
| NDF10 | Antigravity CLI has skills: its page says the CLI has "full support for local and global agent skills" (2026-11-28). Among same-named skills it prefers `~/.gemini/antigravity-cli/skills` and `~/.gemini/skills` over the workspace and over `~/.gemini/config/skills`. | antigravity.google/docs/skills.md, antigravity.google/docs/customization-discovery |
| NDF11 | Cursor's CLI pages say the CLI attaches a skill from its `/` menu and reads `.cursor/rules`, `AGENTS.md` and `CLAUDE.md`; they name no skills folder for the CLI, so that it reads the folders of NDF7 and NDF8 is taken from the skills page, which does not mention the CLI. `CURSOR_CONFIG_DIR` moves the CLI's config folder (2026-11-28). | cursor.com/docs/cli/using, cursor.com/docs/cli/reference/configuration |
| NDF12 | OpenCode also takes single Markdown files at a skills root (`skills/review.md`), nested `SKILL.md` up to six folders deep, and extra folders or HTTP catalogs from the `skills` array of `opencode.json`. Among same-named skills the later source wins: `.claude/skills`, then `.agents/skills`, then `~/.config/opencode/skills`, then project `.opencode/skills`, then config entries (2026-11-28). | opencode.ai/docs/skills |
| NDF13 | None of the three vendors' skills pages describes a local record of skill use (2026-11-28). | as NDF7 |

## Open

- The owner has not looked at the Skills page again since the typeface changed to Inter (ND23), nor commented on the pages Subagents, Hooks, Rules and the Agents screen, which are drawn in the mock from the same parts.
- The app mark in the mock is a placeholder; SpaceVibe's own mark is meant to replace it.
- The Lucide paths in the mock were typed from memory and have not been compared with the Lucide package.
- Codex has no mark in the icon source used for agent logos and shows a letter tile.
- Answered on 2026-11-28 by NDF7, NDF8 and NDF10: Antigravity CLI has skills. What is still open is the check on a real install of each of the three (MC6).
- A skill copied to Cursor whose `name` does not match its folder is rejected by Cursor (NDF9): what the app says before copying.
- The documents listed under "Not compared" above.
- Settled by ND37 on 2026-11-28: ND33 (launch early) pulled against ND21 (five agents in the first version); the five agents win. The core still knows two agents; that work is RS-T14, and its requirements are owned by the [multi-CLI spec](2026-11-19-multi-cli.md), which is updated in place (one spec per scope).
