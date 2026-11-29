// Package cliregistry is the one list of CLIs SpaceVibe knows: each CLI's string id, its display name, its
// place in the fixed order every page uses, and which concepts it has (the `supports` map). It is the result
// of the `clis.registry` method and the set of keys of every `cliCells` map in `loadout.rows`
// (docs/internals/core-protocol.md).
//
// The engine reads Claude Code and Codex at full depth, and OpenCode, Cursor CLI and Antigravity CLI for skills only
// (docs/specs/2026-11-19-multi-cli.md, MC-R17: pass one). Another CLI joins by adding an entry here together with
// its folders (roots.SkillsAgent) and its readers (inventory/readers-map.go); the shape of the wire allows any
// number of entries and any string id. The package has no imports, so every
// other package can use it.
package cliregistry

// ID is a CLI's registry id: lowercase, stable, the same string the rest of the protocol uses for that CLI
// (`Cli` in core-protocol.md, usage.CLI, the keys of `roots` and `events`).
type ID string

// The ids of the CLIs the engine reads.
const (
	Claude ID = "claude"
	Codex  ID = "codex"
	// The three below are read for skills only (pass one). Their sessions are not counted: Logs is false, so an
	// installed skill reads Unmeasurable, never 0.
	OpenCode    ID = "opencode"
	Cursor      ID = "cursor"
	Antigravity ID = "antigravity"
)

// Supports says which concepts a CLI has. False means "Not supported": the CLI has no such concept, which is
// not the same as Missing (the concept exists, the item is not installed) or Unmeasurable (installed, but
// nothing SpaceVibe can count). Skill, Agent and Hook are named after the wire `kind` values, so a caller
// can look up an item's kind directly.
type Supports struct {
	// Skill: the CLI loads skills (a folder with SKILL.md).
	Skill bool `json:"skill"`
	// Agent: the CLI loads subagents.
	Agent bool `json:"agent"`
	// Hook: the CLI runs hook commands on its events.
	Hook bool `json:"hook"`
	// Rule: the CLI has permission settings SpaceVibe can read (rules.snapshot; only Claude Code's are written).
	Rule bool `json:"rule"`
	// Logs: the CLI keeps session logs SpaceVibe can count usage from. Without them every installed item of
	// the CLI is Unmeasurable, never 0.
	Logs bool `json:"logs"`
	// Limits: the CLI leaves usage-limit records on this Mac (limits.read).
	Limits bool `json:"limits"`
}

// CLI is one registry entry.
type CLI struct {
	ID       ID       `json:"id"`
	Name     string   `json:"name"`
	Supports Supports `json:"supports"`
	// Binary is the name of the agent's command. The agent counts as found when its configuration folder exists or a
	// file of this name is on PATH (MC8, internal/tracking). It is never run (S-R4, D-4), and it is not on the wire.
	Binary string `json:"-"`
}

// Result is the `clis.registry` result: every CLI, in the fixed order.
type Result struct {
	CLIs []CLI `json:"clis"`
}

// all is the registry in the fixed order. Never handed out: All returns a copy.
// The binaries were read from each vendor's install page on 2026-11-28: Cursor's current page names the command `agent`,
// too common a name to say Cursor CLI is here, so only its older name `cursor-agent` counts; Antigravity CLI installs `agy`.
var all = [...]CLI{
	{ID: Claude, Name: "Claude Code", Binary: "claude", Supports: Supports{Skill: true, Agent: true, Hook: true, Rule: true, Logs: true, Limits: true}},
	{ID: Codex, Name: "Codex", Binary: "codex", Supports: Supports{Skill: true, Agent: true, Hook: true, Rule: true, Logs: true, Limits: true}},
	{ID: OpenCode, Name: "OpenCode", Binary: "opencode", Supports: Supports{Skill: true}},
	{ID: Cursor, Name: "Cursor CLI", Binary: "cursor-agent", Supports: Supports{Skill: true}},
	{ID: Antigravity, Name: "Antigravity CLI", Binary: "agy", Supports: Supports{Skill: true}},
}

// All is every CLI in the fixed order, as a new slice the caller may change.
func All() []CLI {
	out := make([]CLI, len(all))
	copy(out, all[:])
	return out
}

// Read is the `clis.registry` result. It reads nothing: the registry is part of the binary.
func Read() Result { return Result{CLIs: All()} }

// Lookup is the entry of one id; false for an id the registry does not hold.
func Lookup(id ID) (CLI, bool) {
	for _, c := range all {
		if c.ID == id {
			return c, true
		}
	}
	return CLI{}, false
}
