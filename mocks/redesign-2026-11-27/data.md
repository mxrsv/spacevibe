# SpaceVibe: product facts for the Skills page

> The brief the mock was drawn from, kept as written. Later reading of the core corrected parts of it; the [ledger](../../docs/specs/2026-11-27-reference-system-redesign-decisions.md) wins: the word is "agent", not "CLI" (ND16); rules in project files are writable (NDF3); hook runs and errors are totals over all logs (NDF5); an agent has a skill when it can read it, so the per-agent table below lists folders, not reach (ND25, NDF8).

SpaceVibe is a macOS app that shows and edits what two coding CLIs, Claude Code and Codex, are equipped with. A skill is a folder holding a `SKILL.md` file; a CLI has the skill when the folder is in that CLI's skills directory. All data below is synthetic. Usage is counted in sessions over the last 24 days of logs. Nothing here says how the page should be organised, grouped, labelled or drawn.

## Pages of the app (names are fixed product terms)

| Page | Fact shown beside it |
| --- | --- |
| Inbox | 12 items |
| Skills | 14 |
| Subagents | 6 |
| Hooks | 9 |
| Rules | 14 |
| Clean | 780 MB |
| Limits | 77% left |
| Activity | 1 running |

## Skills (14)

| Name | Sessions, last 24 days | Added | In Claude Code | In Codex | Editable |
| --- | --- | --- | --- | --- | --- |
| pdf-extract | 0 | 41 days ago | yes | yes | yes |
| changelog-writer-for-monorepos-with-conventional-commits | 0 | 63 days ago | yes | no | yes |
| release-notes | 0 | 2 hours ago | yes | yes | yes |
| test-scaffold | 36 | not known | yes | no | yes |
| review-pr | 24 | not known | yes | no | yes |
| screenshot-diff | 11 | not known | no | yes | yes |
| lint-fixer | 67 (Claude Code 40, Codex 27) | not known | yes | yes | yes |
| commit-helper | 43 | not known | yes | yes | yes |
| tidy-imports | 27 | not known | yes | yes | yes |
| db-seed | 8 | not known | yes | yes | yes |
| api-docs | 6 | not known | yes | yes | yes |
| sql-explain | 4 | not known | yes | yes | yes |
| brand-voice | 0 | not known | yes | yes | no (comes from a plugin) |
| checkout-flows | not known | not known | yes | yes | no (comes from a plugin) |

Folder paths follow `~/.claude/skills/<name>` and `~/.codex/skills/<name>`.

Descriptions that exist:
- pdf-extract: "Pulls text, tables and form fields out of PDF files and hands them to the agent as clean Markdown. Triggers when a prompt names a PDF, a scanned form or a table to extract, and writes the result next to the source file."
- test-scaffold: "Generate a test file next to the module."

File content that exists for pdf-extract (`SKILL.md`):

```
---
name: pdf-extract
description: Extracts text and tables from PDF files as Markdown.
allowed-tools: Read, Write, Bash(pdftotext:*)
---
# pdf-extract
Use when a prompt names a PDF, a scanned form or a table.
Write the result next to the source file.
```

## What a person comes here to do, most important first

1. Find skills that are installed but never used, and decide for each: remove it or keep it.
2. See which skills only one of the two CLIs has, and add them to the other.
3. See which skills are used most.
4. Look at one skill: how much it is used, where it is installed, what its file says.

## What the app can do

- Remove a skill: its folder(s) move to the Trash; undo with ⌘Z. Can be done for one CLI or both.
- Keep a skill: the app stops suggesting its removal.
- Add a skill to the other CLI: copies the folder there.
- Select several skills and review the removal before it happens.
- Reveal a skill's folder in Finder; open its `SKILL.md`.
- Search skills.
- A skill that is not editable can be opened, not changed or removed.
- A skill added very recently has too little history to judge.

## Not available (do not show or invent)

Per-day session counts, file sizes, trends against a previous period, authors, ratings, costs.

## Update 2026-11-27: more than two agents

Owner decision: the app will later support many agents (CLIs), up to 10-20. Main screens are designed for about 5 agents shown at once; a separate configuration screen must work with 10-20. Agent names below other than Claude Code and Codex are placeholders for the mock only, not a product commitment, and all install data for them is synthetic.

### The 5 pinned agents (shown on main screens, in this order)

Claude Code, Codex, Gemini CLI, Cursor, OpenCode.

### Which pinned agent has which skill

| Skill | Claude Code | Codex | Gemini CLI | Cursor | OpenCode |
| --- | --- | --- | --- | --- | --- |
| pdf-extract | yes | yes | no | no | no |
| changelog-writer-for-monorepos-with-conventional-commits | yes | no | no | no | no |
| release-notes | yes | yes | yes | yes | yes |
| test-scaffold | yes | no | no | yes | no |
| review-pr | yes | no | yes | no | no |
| screenshot-diff | no | yes | no | no | no |
| lint-fixer | yes | yes | yes | yes | yes |
| commit-helper | yes | yes | yes | yes | no |
| tidy-imports | yes | yes | no | yes | no |
| db-seed | yes | yes | yes | yes | yes |
| api-docs | yes | yes | no | no | yes |
| sql-explain | yes | yes | yes | no | no |
| brand-voice | yes | yes | no | no | no |
| checkout-flows | yes | yes | no | no | no |

Session counts stay per skill as in the table above. A per-agent split of sessions exists only for lint-fixer (Claude Code 40, Codex 27); for every other skill and for the three new agents it is not available.

### All agents the configuration screen lists (20)

Each has: name, whether it was found on this Mac, its skills folder, whether the app tracks it, whether it is pinned (at most 5 pinned, ordered).

| Agent | Found on this Mac | Skills folder | Tracked | Pinned |
| --- | --- | --- | --- | --- |
| Claude Code | yes | ~/.claude/skills | yes | 1 |
| Codex | yes | ~/.codex/skills | yes | 2 |
| Gemini CLI | yes | ~/.gemini/skills | yes | 3 |
| Cursor | yes | ~/.cursor/skills | yes | 4 |
| OpenCode | yes | ~/.config/opencode/skills | yes | 5 |
| Copilot CLI | yes | ~/.copilot/skills | yes | no |
| Aider | yes | ~/.aider/skills | no | no |
| Goose | yes | ~/.config/goose/skills | no | no |
| Amp, Cline, Continue, Windsurf, Zed, Kiro, Qwen Code, Crush, Droid, Roo Code, Kilo Code, Warp | no | none | no | no |

What a person does on the configuration screen: see which agents the app found, turn tracking on or off for each, choose and order the (up to 5) pinned agents, search the list.

## Update 2026-11-27 (2): facts for Subagents, Hooks, Rules

Read from the engine and the synthetic fixture, not from any interface. Same rules as for Skills: this says what exists and what the app can do, nothing about how to organise or label a page.

True for all three pages:
- Today the engine knows these three kinds of item only for Claude Code and Codex. For Gemini CLI, Cursor and OpenCode nothing is known: treat them as "not supported yet", never as "missing" and never with numbers.
- The app never runs anything. Usage numbers come only from local session logs.
- Every change can be undone (newest first). A removed file goes to the Trash.
- An item that comes from a plugin, or that lives in a project folder, is read-only: it can be looked at and copied, not changed or removed.
- A value the app cannot know is "unknown" or "unmeasurable" and is never shown as 0.
- Correction to the page list at the top: the real totals are Subagents 6, Hooks 9, Rules 21 (not 14).

### Subagents (6)

A subagent is a delegated worker defined by one file: `agents/<name>.md` for Claude Code, `agents/<name>.toml` for Codex. Global ones live under `~/.claude/agents` and `~/.codex/agents`; Claude Code can also have project ones in `<project>/.claude/agents`. The same subagent can exist in both CLIs.

Fields: name; one-line description; which CLI has it; scope (global, or a project with its path); owner (user, or a plugin); editable or read-only; sessions per CLI from logs (one session counts once); last used (a day); first seen by the app (a day, not an install date). Not available: model, tools, the file body, per-day session counts, how a run went.

| Name | Description | Claude Code | Codex | Scope | Sessions | Editable |
| --- | --- | --- | --- | --- | --- | --- |
| typescript-reviewer | Type safety and async correctness review | yes | no | global | 34 | yes |
| react-reviewer | Hooks, render performance, a11y | yes | no | global | 19 | yes |
| database-reviewer | PostgreSQL schema and query review | yes | no | global | 6 | yes |
| security-reviewer | OWASP-style vulnerability review | yes | yes | global | Claude Code 3, Codex 1 | yes |
| architect | System design and trade-offs | yes | no | global | 0, never ran; file is 60 days old | yes |
| migration-reviewer | Reviews database migrations | yes | no | project `spacevibe-bench` | 0 | no (project item) |

What a person comes to do, most important first:
1. Find subagents that never ran and remove them. Read-only ones are never suggested for removal.
2. See a subagent one CLI has and the other lacks, and copy it across.
3. See how often each one ran.

The app can: remove a global user subagent, from one CLI or both; remove several at once with one undo; copy a subagent to the other CLI (the file is converted to that CLI's format; refused when the name already exists there). Read-only items can be copied.
The app cannot: create a subagent from nothing, edit its name, description or content, switch one off without removing it, or move it between global and project.

### Hooks (9)

A hook is one command a CLI runs by itself on one lifecycle event (for example before a tool call, after a tool call, when a session starts, when it stops). It is an entry in a settings file: Claude Code's `~/.claude/settings.json` (global), `<project>/.claude/settings.json` or `<project>/.claude/settings.local.json`; Codex's `~/.codex/hooks.json` (global only).

Fields: CLI; event; matcher (optional, which tools it applies to, for example `Bash` or `Edit|Write`); the command text; scope and the file it lives in; owner (user or plugin); dead (the command points at a script file that no longer exists); and from logs: runs, errors, runs and errors per day for the last 7 days, average duration, last run day. For Codex every log figure is unmeasurable, because Codex does not log hook runs. Not available: error text, hook output, history beyond 7 days.

| # | CLI | Event | Matcher | Command | Scope | Runs | Errors | State |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | Claude Code | PreToolUse | `Bash` | `guard-destructive.sh` | global | 412 | 0 | fine |
| 2 | Claude Code | PreToolUse | `Edit\|Write` | `block-env-edit.sh` | global | 96 | 3 | has errors |
| 3 | Claude Code | PostToolUse | `Edit\|Write` | `prettier --write "$FILE"` | global | 1204 | 17 | has errors |
| 4 | Claude Code | SessionStart | none | `load-context.sh` | global | 58 | 0 | fine |
| 5 | Claude Code | Stop | none | `notify-done.sh` | global | 203 | 0 | fine |
| 6 | Codex | Stop | none | `notify-done.sh` | global | unmeasurable | unmeasurable | fine |
| 7 | Claude Code | Stop | none | `old-dotfiles/notify.sh` | global | 0 | 0 | dead: script missing |
| 8 | Claude Code | PostToolUse | `Edit` | `tools/tsc-watch.sh` | global | 0 | 0 | dead: script missing |
| 9 | Claude Code | PostToolUse | `Edit` | `echo checked` | project `spacevibe-bench` (local file) | 0 | 0 | never ran; read-only |

The split of runs per day over the last 7 days is not given here; do not invent one.

What a person comes to do, most important first:
1. Clean up: dead hooks, and hooks that never ran.
2. Control: see which command fires on which event, and exactly what it runs.
3. Spot failing hooks: errors in the last 7 days.
4. Copy a hook to the other CLI, within the limit below.

The app can: remove one global hook; remove all dead hooks in one step; remove several at once with one undo; copy a hook from Codex to Claude Code.
The app cannot: add a new hook, edit a hook's event, matcher or command, switch one off without removing it, copy a hook from Claude Code into Codex, or change project and plugin hooks. It never runs a hook.

### Rules (21 in Claude Code; Codex is a summary)

A rule is one permission entry for Claude Code: a verdict (allow, ask or deny) and a pattern naming a tool, optionally narrowed, for example `Bash(git status:*)`. Rules live in three kinds of file: global `~/.claude/settings.json`, a project's shared `settings.json`, and a project's local `settings.local.json`. Each file is its own list; the app never merges them.

A rule is "wide" when it opens a whole tool (a bare tool name or a `*` pattern), for example `Read(*)` or `Edit`. A wide allow is the main thing worth a person's attention.

Each file can also be summarised as six capabilities: Read, Edit, Run, Network, Push and deploy, Secrets, each being allow, ask, deny, mixed or none.

Rules have no usage: no runs, no sessions, no last used. So nothing here is "unused".

| File | Verdict | Rule | Wide |
| --- | --- | --- | --- |
| global | allow | `Read(*)` | yes |
| global | allow | `Bash(git status:*)` | no |
| global | allow | `Bash(git diff:*)` | no |
| global | allow | `Bash(pnpm run:*)` | no |
| global | allow | `Bash(node:*)` | no |
| global | allow | `WebFetch(domain:github.com)` | no |
| global | ask | `Bash(git push:*)` | no |
| global | ask | `Bash(vercel:*)` | no |
| global | deny | `Bash(rm -rf:*)` | no |
| global | deny | `Read(.env*)` | no |
| global | deny | `Edit(~/.ssh/**)` | no |
| project `spacevibe-bench`, shared | allow | `Bash(pnpm tsc:*)` | no |
| project `spacevibe-bench`, shared | allow | `Bash(pnpm test:*)` | no |
| project `spacevibe-api`, shared | deny | `Bash(prisma migrate reset:*)` | no |
| project `spacevibe-academy`, shared | allow | `Read` | yes |
| project `spacevibe-academy`, shared | allow | `Edit` | yes |
| project `spacevibe-academy`, shared | ask | `Bash` | no (only an allow counts as an opening) |
| project `spacevibe-academy`, shared | ask | `WebFetch` | no |
| project `spacevibe-academy`, shared | ask | `WebSearch` | no |
| project `spacevibe-academy`, shared | deny | `Bash(git push *)` | no |
| project `spacevibe-academy`, local | allow | `Bash(pnpm dev)` | no |

Codex has no rule entries the app can list. It shows a read-only summary: approval policy `on-request`, sandbox `workspace-write`, network off, 3 trusted projects, 1 command rule whose decision is "prompt" (its pattern is not shown).

What a person comes to do, most important first:
1. See which permissions are wide open (a whole-tool allow) and tighten them, typically from allow to ask.
2. Review what one file permits, capability by capability.
3. Add, change or remove a permission in Claude Code.

The app can (Claude Code only): add a rule, written as `Tool` or `Tool(pattern)`; change a rule's verdict; remove one rule or several; set a whole capability to allow, ask or deny for one file; do all of this in the global, shared or local file; undo.
The app cannot: edit a rule's text in place, reorder rules, switch a rule off without removing it, change anything in Codex, or show the effective permission across files.
