# SpaceVibe: Skills page in the reference-system redesign

Date: 2026-11-27
Status: decided, 2026-11-27; see "Status" at the end for what is built. The look is approved by the owner's eye in dark on the mock (ND12). The older specs that cover the same page are not yet reconciled with this one (see the ledger, "Not compared").
Parent: [redesign decision ledger](2026-11-27-reference-system-redesign-decisions.md) (`ND`, `NDS`, `NDF` ids). Plan: [build plan](../plans/2026-11-27-reference-system-redesign-build.md).

## Intent

A person opens Skills to see, in this order, how many skills there are, which ones, which agents can use each, and how often each is used (ND1). From the same screen they clean up skills nobody uses and add a much-used skill to an agent that lacks it. The page is the first one drawn in the reference system chosen on 2026-11-27, and the others are assembled from its parts.

The drawn reference is [`mocks/redesign-2026-11-27/`](../../mocks/redesign-2026-11-27/README.md): screens `skills-c` (a used skill selected), `skills-c-idle` (nothing selected), `skills-c-unused`, `skills-c-add`, `skills-c-select`. The system those screens are built from is written down in that folder's `system.md`.

## Decisions

The decisions are rows of the [ledger](2026-11-27-reference-system-redesign-decisions.md); this spec cites them by id and does not copy them.

## Requirements

Page frame
- SP-R1. The page has, top to bottom: a header (page icon and title, one-line subtitle, search field, "Select"), a row of four stat tiles, a row of filter pills with an "All agents" menu, then a list card on the left and one right panel. (ND2, ND9, ND11, ND13)
- SP-R2. The stat tiles describe skills, not agents: installed, in use, never used, worth adding. (ND1, ND2, NDS2)
- SP-R3. The list card takes 60% of the width beside the sidebar and the right panel 40%, at every window width. (ND34, which replaces ND11)

List
- SP-R4. The list holds every skill, most used first. A row is: rank tile, name, the strip of pinned agents' logos, a session meter and the session count. No second line and no text badge. (ND1, ND4, ND5, ND7, NDS4)
- SP-R5. Ranks 1, 2 and 3 use gold, silver and bronze tiles; lower ranks are grey. Only skills that were used are ranked; never-used and unknown ones follow, dimmed, with "0" or a dash. A skill with no counted session that an agent SpaceVibe cannot count also reads is "not known", not "Never used", and is not offered for removal as unused. (ND5, ND8, ND38, NDS5)
- SP-R6. A logo in the strip is lit when that agent can read the skill, whichever folder it reads it from, and dimmed when it cannot. The strip shows the pinned agents only, in their order, and is not a control. (ND20, ND25, NDS3)
- SP-R7. The selected row has a violet ring. Rows have a fixed height; a list longer than the card scrolls inside it. (ND14, NDS12)
- SP-R8. A skill from a plugin carries a lock glyph and a newly added one a clock glyph, each with its meaning in a title. (NDS4)

Right panel
- SP-R9. With nothing selected the panel holds two task lists: "Never used" (keep or remove per row, a marker where the skill cannot be removed or is too new to judge) and "Worth adding" (a way to add per row, and a "see all" link to every skill some agent cannot read). (ND3, ND6, ND9, ND14, NDS1)
- SP-R10. With a skill selected the panel is one continuous surface: the kind icon and name with a close control; the description when one exists; key figures (sessions, "available in N of 5 agents", added when known); then one row per pinned agent. (ND9, ND13, ND14, ND25)
- SP-R11. An agent row says where the agent reads the skill from: its own folder, another agent's folder, or several copies. It shows the agent's own session count only where the logs give one. It offers "Add" only to an agent that cannot read the skill, and remove only where the agent has its own folder. (ND25, ND26)
- SP-R12. "Add" copies the skill into the target agent's own folder. An agent that then reads the skill from more than one folder says so; copies are not kept in sync and the page does not pretend they are. (ND26)
- SP-R13. Buttons in the panel are small and form one group at its bottom. A button is filled only when it is the action the page recommends for this skill. (ND10, NDS6)
- SP-R14. The skill's `SKILL.md` can be opened from the panel. (ND14)

Removing several
- SP-R15. "Select" lets a person tick several skills; the right panel becomes a review that lists them, how many folders move to the Trash and how many agents read those folders, before anything is removed. Plugin skills cannot be ticked. (NDS7, ND25)

Vocabulary and look
- SP-R16. Labels use "agent" for Claude Code, Codex and the like, and a skill that appears in no scanned log is "Never used". (ND16, ND35)
- SP-R17. Text is set in Inter; paths and code in the system monospace. Interface icons are Lucide; an agent is identified by its logo in its brand colour, with its name as text where there is room and as a title where there is not. (ND23, ND24, ND36, NDS11)
- SP-R18. Violet means "worth adding" only; green is for usage meters; amber marks something that needs attention; red is for failures. (NDS8)

Agents
- SP-R19. The page works with five pinned agents, in the first version Claude Code, Codex, OpenCode, Cursor CLI and Antigravity CLI. Numbers on the page count the pinned agents only. (ND20, ND21, ND22, ND28)

## Acceptance

| Check | Requirement |
| --- | --- |
| SP-A1. Side by side with the mock's `skills-c`, `skills-c-idle`, `skills-c-unused`, `skills-c-add` and `skills-c-select` at 1440x900, the built page has the same parts in the same places, and the owner approves it by eye. | SP-R1 to SP-R15, SP-R17, SP-R18 |
| SP-A2. With the synthetic fixture, every number on the page (tiles, pills, rows, panel figures) equals what the core reports; a skill whose usage is unknown shows a dash, never 0. | SP-R2, SP-R4, SP-R5, SP-R10 |
| SP-A3. For a skill whose folder is only in `~/.claude/skills`, the logos of Cursor CLI and OpenCode are lit, their rows say they read that folder, and neither offers "Add". | SP-R6, SP-R11 |
| SP-A4. After "Add" to an agent, that agent's own folder holds the copy, the action can be undone, and any agent that now reads two copies says so. | SP-R11, SP-R12 |
| SP-A5. Removing two ticked skills shows the folder count and the count of agents that read them before the removal, and one undo restores both. | SP-R15 |
| SP-A6. No label on the page says "CLI"; every text and background pair keeps 4.5:1; nothing clips at 1440x900 with the longest skill name in the fixture (56 characters). | SP-R4, SP-R16, SP-R17 |
| SP-A7. A plugin skill has no remove, no "Add" and no tick box. | SP-R8, SP-R11, SP-R15 |

## Traceability (W20)

| Decision, quoted | Requirement | Acceptance check |
| --- | --- | --- |
| ND1 "đầu tiên là xem đang có bao nhiêu skills, thứ 2 là đang có những skill gì, skill đó đang apply cho những agent nào rồi mới đến số lần sử dụng skill đó và các thông số khác" | SP-R2, SP-R4 | SP-A1, SP-A2 |
| ND2 "giữ" | SP-R1, SP-R2 | SP-A1 |
| ND3 "b" | SP-R9 | SP-A1 |
| ND4 "trong danh sách không cần hiển thị text quá nhiều, một vài con số quan trọng thôi" | SP-R4 | SP-A1 |
| ND5 "dùng nhiều nhất trước và top 1,2,3 có màu khác biệt trông như kiểu rank ấy" | SP-R4, SP-R5 | SP-A1 |
| ND7 "số phiên đã có rồi mà, nên giữ như hiện tại" | SP-R4 | SP-A1 |
| ND8 "A" | SP-R5 | SP-A1 |
| ND9 "ok bộ khung đã ổn hơn nhiều rồi" | SP-R1, SP-R9, SP-R10 | SP-A1 |
| ND10 "các button này không cần size to lớn quá, chỉ vừa size đủ dùng là đủ, và cụm button cho xuống dưới đáy của cột phải đó" | SP-R13 | SP-A1 |
| ND34 "tôi nghĩ chia 60/40 vẫn là đẹp hơn" (replaces ND11 "thu hẹp danh sách lại, cho cột phải rộng thêm") | SP-R3 | SP-A1 |
| ND12 "ok giao diện ổn rồi đó" | all | SP-A1 |
| ND13 "Áp dụng" | SP-R1, SP-R10 | SP-A1 |
| ND14 "nhận cả O1–O6 đi" | SP-R7, SP-R9, SP-R10, SP-R14 | SP-A1 |
| ND16 "theo đề xuất" | SP-R16 | SP-A6 |
| ND20 "nhận cả bốn luật theo đề xuất" | SP-R6, SP-R19 | SP-A2 |
| ND21 "5 agents", ND22 "giữ ba tên theo đề xuất", ND28 "Theo đề xuất gộp" | SP-R19 | SP-A1, SP-A3 |
| ND23 "Inter theo đề xuất", ND24 "chốt lucide" | SP-R17 | SP-A1, SP-A6 |
| ND25 "đọc được theo đề xuất" | SP-R6, SP-R10, SP-R11, SP-R15 | SP-A3, SP-A5 |
| ND26 "theo a" | SP-R11, SP-R12 | SP-A4 |
| ND35 "dùng Never used" | SP-R16 | SP-A1, SP-A6 |
| ND36 "dùng logo agent màu thương hiệu" | SP-R17 | SP-A1 |
| ND37 "5 agents" | SP-R19 | SP-A1, SP-A3 |
| ND38 "Không gợi ý xoá" | SP-R5, SP-R9 | SP-A2 |

## Inferred, not decided

- The threshold of 20 sessions for "worth adding" (NDS2). Source: the agent.
- What the tiles count exactly: "in use" counts skills with at least one session; "never used" includes a skill too new to judge and a plugin skill with zero sessions; a skill with unknown usage is in neither. Source: the mock.
- What "Keep" does: it stops the app suggesting the skill's removal. Source: the product facts given for the mock.
- The open state of `SKILL.md` in the panel is not drawn; the mock shows a collapsed row. Source: the mock (there was no room at 900px).
- The dialog that asks which pinned agent a sixth replaces, and the question asked before a pinned agent stops being tracked (ND20), are not drawn. They belong to the Agents screen.
- What the app says when a copy to Cursor CLI would be rejected because the front-matter `name` does not match the folder (NDF9).

## Out of scope

The light theme. The pages Subagents, Hooks and Rules and the Agents configuration screen (drawn in the same mock, not commented on by the owner). The pages Inbox, Clean, Limits and Activity. How the core learns three more agents and the found, tracked and pinned states (ND21, ND22, ND27): the [multi-CLI spec](2026-11-19-multi-cli.md) owns that and is updated, not replaced. Any SwiftUI code.

## Status

2026-11-28. Branch `redesign/reference-system-build` in the worktree `.claude/worktrees/simplify-5ff734`, HEAD `40781a6` or later, not pushed, no PR. The page is built in the redesign frame; since `main`'s cut-over RB-X1 (2026-11-30, merged into this branch on 2026-12-01) the frame is the only window, with no switch. This section replaces the handoff notes of the [build plan](../plans/2026-11-27-reference-system-redesign-build.md), which is a historical record.

- Done: SP-R1 to SP-R18 (frame, tiles, pills, ranked list, both panels, select and remove with one undo); the 60/40 split (ND34); the "Never used" label (ND35); logos in brand colour (ND36); "not known" instead of "Never used" where an uncounted agent reads the skill (ND38). The core reads, copies and removes skills for five agents (the [multi-CLI spec](2026-11-19-multi-cli.md) holds that work and its status), so the page shows five.
- Remaining, in the order to take them:
  1. The owner's eye on the built page with five agents (SP-A1); nobody has looked at the window since the core learned three more agents.
  2. Done in commit `83f073a` (2026-11-29), not pushed: found, tracked and pinned in the core and the Agents page (multi-CLI spec, MC-R18, MC-R4; its Status holds the checks). The page's strip and numbers now follow the pinned agents in their order, so an agent that is not found no longer shows dimmed on every row. The owner's eye on the Agents page joins item 1.
  3. Subagents, Hooks and Rules on the same parts, with "not supported yet" for the three skills-only agents (mock screens in `mocks/redesign-2026-11-27/`, not commented on by the owner).
  4. Lucide icons (ND24); the header's subtitle and the width of "Select" against the mock; the mock's logos are still drawn in one colour (ND36 says brand colour).
  5. The light theme (out of scope here).
- Checks run: `scripts/test.sh` ends with every Go package ok and 1257 Swift tests with the 3 known wire-decode issues only (`clean.scan` bytes in `CoreWireTests`, `CoreTypesTests`); headless shots at 1440 showed no clipped text with nothing selected and with a skill selected (taken with two agents, before the core change).
- To look at it: `scripts/build-app.sh`, then `scripts/dev-fixture.sh --prepare` and open `build/SpaceVibe.app` with the printed `HOME`, `CLAUDE_CONFIG_DIR`, `CODEX_HOME`, `SPACEVIBE_HOME`, `SPACEVIBE_TEST=1` and `SPACEVIBE_PROC_FIXTURE`. Headless shots: `SPACEVIBE_SHOT_SCREEN=skills scripts/dev-fixture.sh --shots <dir>`. Never `scripts/dev.sh`: it reads the real configuration.
- Blockers: none. Open questions for the owner are in the multi-CLI spec's "Inferred, not decided" (the refusal sentence for a copy to Cursor CLI; `~/.gemini/antigravity-cli/skills` as the copy target).
