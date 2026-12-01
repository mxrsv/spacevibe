# SpaceVibe

SpaceVibe is a local macOS app that shows what Claude Code and Codex are equipped with, what they are allowed to do, and what they did. Terms below follow the [identity decisions](docs/specs/2026-11-06-spacevibe-linear-identity-decisions.md) as changed on 2026-11-27 by ND16 to ND20, ND25 and ND26 of the [redesign decisions](docs/specs/2026-11-27-reference-system-redesign-decisions.md). The shipped interface and documents written before that date still say "CLI" where this page says "agent"; they are corrected as each page is rebuilt.

## Language

### Parts of the app

**Core**:
The Go engine in `core/` (binary `spacevibe`). Reads the agents' files, counts usage, watches sessions and makes every write. Names the engine only, never the whole app.
_Avoid_: backend, helper, daemon; engine in UI labels (docs may call the core "the engine")

**Shell**:
The SwiftUI app in `Sources/SpaceVibe`. Draws what the core reports and asks it for changes; holds no engine logic.
_Avoid_: frontend, client (the shell's `CoreClient` is one class inside it)

### Tools and pages

**Agent**:
A coding tool SpaceVibe watches: Claude Code, Codex, OpenCode, Cursor CLI, Antigravity CLI and the rest of the supported ten (ND28). The word replaced "CLI" on 2026-11-27 (ND16, confirmed against the multi-CLI spec by ND29).
_Avoid_: CLI (as the general word; it stays in product names such as Cursor CLI and in the core's identifiers), tool, provider; "agent" alone for a subagent

**Agents**:
The configuration screen that lists every agent, turns tracking on or off for each and orders the pinned ones. Skills, Subagents, Hooks and Rules are pages of their own.
_Avoid_: Loadout (old page name; it survives only in the core's wire methods `loadout.*`)

**Found**:
SpaceVibe detected this agent on this Mac.

**Tracked**:
SpaceVibe reads this agent's folders. Only a found agent can be tracked; one that is not tracked counts as not there, so it has no skill and a removal never asks for it. Claude Code and Codex are still read when not tracked, and only hidden from the pages.

**Pinned**:
One of at most five tracked agents, in an order the person sets, that the main pages show and count. A tracked agent that is not pinned appears only in the "All agents" menu and on the Agents screen (ND20).

### Items

**Skill**:
A reusable instruction bundle an agent can invoke.
_Avoid_: item, plugin

**Subagent**:
A delegated worker an agent can spawn, defined by its own file.
_Avoid_: agent (alone)

**Hook**:
A command an agent runs on a lifecycle event. SpaceVibe shows and writes hooks, never runs them.
_Avoid_: trigger, script

**Rule**:
One permission entry (allow, ask or deny) in an agent's settings.
_Avoid_: policy, permission (for the entry itself)

**Wide allow**:
An `allow` rule that opens a whole tool with no narrowing, such as `Read`, `Edit` or `Read(*)`. A wide `ask` or `deny` is not a wide allow and is not flagged (ND18).
_Avoid_: wide open, whole-tool allow

**Capability**:
One of six groups of things a rule file permits: Read files, Edit files, Run commands, Network, Push and deploy, Secrets (.env). Each is allow, ask, deny, mixed or none for that file (ND19).
_Avoid_: capability grid, cell (the core's words)

**Instructions**:
`CLAUDE.md` and `AGENTS.md` files.
_Avoid_: rules, prompt

**Scope**:
Whether an item is global (user-wide) or belongs to one project. A Rule has a third scope, local: the project's `.claude/settings.local.json`.
_Avoid_: level, location

### Usage

**Ran**:
An item that appears in the scanned local logs at least once, with its count.

**Never ran**:
An item that appears in no scanned log. A state to act on. A newly added item carries a quiet note ("added recently") so a fresh install is not removed by mistake. D63 decided that this note replaces the separate `pending` state; the shell already shows it that way, while the core still reports such an item with the wire state `pending` and a reason ([inventory.md](docs/internals/inventory.md#usage-cell-states)).
On the redesigned Skills page the label is "Never used" (ND35); the term and every other page keep "Never ran". A Skill or Subagent that a CLI with no countable log also reads is not Never ran: its use there is not known (ND38).
_Avoid_: unused, dead, pending, not counted yet (in labels)

**Dead**:
A hook whose command points at a script file that no longer exists. Counted as dead, not also as Never ran (ND17).
_Avoid_: dead for an item that simply has not run

**Unmeasurable**:
SpaceVibe cannot know it from what the agent or model provides: Codex hooks, a session whose state is unreadable, a model with no price. Never shown as 0 or guessed.

**Missing**:
That agent cannot read the item: it is in none of the folders the agent loads. An agent has a skill when it can read it, from its own folder or from another agent's folder it also loads (ND25). About installation, not usage.
_Avoid_: absent, not found

**Copy**:
One folder holding a skill. Adding a skill to an agent puts a copy in that agent's own folder (ND26). An agent that loads the same skill from several folders reads several copies; SpaceVibe shows that and does not keep copies in sync.

**Runs**:
How many times a hook fired. Used for hooks only.
_Avoid_: uses, executions

**Sessions**:
How many agent sessions used a skill or subagent. One session counts once however often it was used.
_Avoid_: runs (for skills and subagents)

**Estimated cost**:
Tokens priced at API-equivalent rates, not what a subscription charges. Always labelled as an estimate; a model with no price is unmeasurable.
_Avoid_: spend, bill

**Window**:
One usage-limit period of a subscription (for example 5-hour or weekly), shown as percentage left.
_Avoid_: quota, session (a session is an agent's run)

### Activity

**Session**:
One run of an agent, from start to end. Activity lists the running ones; `Sessions` counts the ones that used an item.
_Avoid_: conversation, process (a process is what Stop signals)

**Session state**:
Running, waiting (for approval), idle, ended or unmeasurable. Waiting and a long tool run can look the same in an agent's log, which is why a state can be unmeasurable.
_Avoid_: status

**Stop**:
Ends a running session by signalling its process after the pid is re-checked. The one write with no Undo; it names the pid and the consequence first.
_Avoid_: kill, terminate (in labels)

### Changes

**Journal**:
SpaceVibe's record of every write to an agent's configuration, holding the old bytes as a restorable copy so the write can be undone. An entry and its copy are kept for 200 changes or 30 days, whichever ends first.
_Avoid_: history, log (a log is what an agent writes)

**Undo**:
Restores what one Journal entry replaced. Offered from the toast after a write, and for the rest of the session from the `Z` key, the palette ("Undo: <what was done>") and the `Z undo` hint in the status bar: each runs the newest write not yet undone, up to 20. It never reaches a write from an earlier session. One Undo runs at a time; a key press while one runs does nothing. Dismissing a failed command in Activity is not a write: its Undo stays on its own toast.
_Avoid_: rollback, revert
