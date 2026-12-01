// Package roots finds the folders of the CLIs SpaceVibe reads and SpaceVibe's own data folder, and refuses
// any of them under the real home when SPACEVIBE_TEST=1 (AC3).
// Ported from the retired Swift core's Roots.swift and FileEdit.refuseRealHomeUnderTest
// (Node inventory roots(), git b58269d).
package roots

import (
	"fmt"
	"path/filepath"

	"spacevibe.dev/core/internal/cliregistry"
	"spacevibe.dev/core/internal/config"
	"spacevibe.dev/core/internal/identity"
)

// CLIRoots are the folders of one CLI that SpaceVibe reads.
type CLIRoots struct {
	Root   string
	Skills string
	Agents string
	// HookFile is Claude Code's settings.json, Codex's hooks.json.
	HookFile string
	// Logs holds the session logs: Claude projects/, Codex sessions/.
	Logs string
}

// SkillsAgent is the folders of an agent SpaceVibe reads skills for and nothing else (pass one of
// docs/specs/2026-11-19-multi-cli.md, MC-R17). It is one row of facts: no code branches on the id (ND27). The
// folders come from each vendor's documentation as read on 2026-11-28 (that spec, "Pass one: the three new agents'
// skills"); none was checked on a real install.
type SkillsAgent struct {
	ID cliregistry.ID
	// Root is the agent's own configuration folder. The agent counts as found when it exists.
	Root string
	// Skills is the agent's own global skills folder: where a copy for this agent goes.
	Skills string
	// Extra are other global skills folders only this agent's vendor reads (Antigravity CLI: the folder it shares
	// with the Antigravity app and IDE, and ~/.gemini/skills). Each has a Tag that keeps its skills' ids apart.
	Extra []ExtraSkills
	// ReadsSkillsOf are the registry CLIs whose own global skills folder this agent also loads.
	ReadsSkillsOf []cliregistry.ID
	// ReadsAgentsSkills: the agent also loads the shared $HOME/.agents/skills.
	ReadsAgentsSkills bool
	// NameMustMatchFolder: the agent loads a skill only when the name in its SKILL.md is the folder's name (Cursor).
	NameMustMatchFolder bool
}

// ExtraSkills is one more skills folder of a SkillsAgent. Tag takes the place of "local" in the ids of its skills.
type ExtraSkills struct {
	Tag  string
	Path string
	// AlsoReadBy names who else reads the folder and is not an agent SpaceVibe knows ("the Antigravity app and IDE").
	// Empty when only the agent reads it. A per-agent removal never takes a skill out of such a folder.
	AlsoReadBy string
}

// Roots is where the config, the logs and SpaceVibe's own data live.
type Roots struct {
	Claude CLIRoots
	Codex  CLIRoots
	// Data is SpaceVibe's own data: journal, trash, caches.
	Data string
	// ClaudeState is Claude Code's global state file: .claude.json in CLAUDE_CONFIG_DIR when that is
	// set, otherwise in HOME beside .claude. Limits reads its usage cache and nothing else from it.
	ClaudeState string
	// Gemini is Gemini CLI's folder. Only whether it exists is checked.
	Gemini string
	// AgentsSkills is $HOME/.agents/skills, the skills folder several CLIs share. Codex reads it beside
	// $CODEX_HOME/skills (codex-cli 0.170.0, plan RB-T0a); Claude Code does not. Inventory reads it as a second
	// Codex skills folder. The per-CLI and batch removals (loadout.removeFrom, loadout.removeMany) remove from it; no
	// copy ever goes into it (docs/internals/inventory.md#readers-map).
	AgentsSkills string
	// Trash is where Clean moves logs and caches (clean.move, CL-R5): $HOME/.Trash, the macOS Trash of the home
	// volume. Under SPACEVIBE_TEST=1 it is <data>/test-trash instead, never a folder derived from HOME, so no test can
	// reach the real Trash even when HOME is left unset (docs/internals/clean.md, "Rules that are easy to get wrong").
	Trash string
	// SkillsAgents are the agents read for skills only, in registry order (OpenCode, Cursor CLI, Antigravity CLI).
	SkillsAgents []SkillsAgent
	// Commands are the PATH folders an agent's command is looked for in (SearchPath): an agent is found by its folder
	// or by its command there (MC8). Nothing is run from them.
	Commands []string
}

// TestTrashName is the folder inside the data folder that stands in for the macOS Trash under SPACEVIBE_TEST=1.
const TestTrashName = "test-trash"

// UnderRealHomeError means SPACEVIBE_TEST=1 and a root sits under the real home.
type UnderRealHomeError struct {
	// Label is claude, codex, spacevibe, "claude state", gemini, "agents skills" or trash.
	Label string
	// Path is the offending root, as configured.
	Path string
}

func (e *UnderRealHomeError) Error() string {
	return fmt.Sprintf("%s=1: the %s root %s is under the real home. Point HOME, CLAUDE_CONFIG_DIR, CODEX_HOME and %s at a temporary folder.",
		envTest, e.Label, e.Path, envHome)
}

const (
	envTest = identity.EnvPrefix + "TEST"
	envHome = identity.EnvPrefix + "HOME"
)

// Resolve derives every root from cfg. An empty value counts as unset; HOME falls back to realHome.
// realHome is the account's real home folder from RealHome; tests pass a stand-in.
// With cfg.Test set it returns *UnderRealHomeError when a root, or the real path behind it, is
// under realHome.
func Resolve(cfg config.Config, realHome string) (Roots, error) {
	home := orDefault(cfg.UserHome, realHome)
	claudeRoot := orDefault(cfg.ClaudeConfigDir, filepath.Join(home, ".claude"))
	codexRoot := orDefault(cfg.CodexHome, filepath.Join(home, ".codex"))
	dataRoot := orDefault(cfg.Home, filepath.Join(home, identity.DataDir))
	claudeState := filepath.Join(orDefault(cfg.ClaudeConfigDir, home), ".claude.json")
	geminiRoot := filepath.Join(home, ".gemini")
	agentsSkills := filepath.Join(home, ".agents", "skills")
	trash := filepath.Join(home, ".Trash")
	skillsAgents := skillsAgentsUnder(home, geminiRoot)
	if cfg.Test {
		trash = filepath.Join(dataRoot, TestTrashName)
		guarded := []labelled{
			{"claude", claudeRoot}, {"codex", codexRoot}, {"spacevibe", dataRoot},
			{"claude state", claudeState}, {"gemini", geminiRoot}, {"agents skills", agentsSkills}, {"trash", trash},
		}
		for _, agent := range skillsAgents {
			guarded = append(guarded, labelled{string(agent.ID), agent.Root}, labelled{string(agent.ID) + " skills", agent.Skills})
			for _, extra := range agent.Extra {
				guarded = append(guarded, labelled{string(agent.ID) + " skills", extra.Path})
			}
		}
		err := assertNotUnderRealHome(realHome, guarded)
		if err != nil {
			return Roots{}, err
		}
	}
	cli := func(root, hookFile, logs string) CLIRoots {
		return CLIRoots{
			Root:     root,
			Skills:   filepath.Join(root, "skills"),
			Agents:   filepath.Join(root, "agents"),
			HookFile: filepath.Join(root, hookFile),
			Logs:     filepath.Join(root, logs),
		}
	}
	return Roots{
		Claude:       cli(claudeRoot, "settings.json", "projects"),
		Codex:        cli(codexRoot, "hooks.json", "sessions"),
		Data:         dataRoot,
		ClaudeState:  claudeState,
		Gemini:       geminiRoot,
		AgentsSkills: agentsSkills,
		Trash:        trash,
		SkillsAgents: skillsAgents,
		Commands:     SearchPath(cfg),
	}, nil
}

// skillsAgentsUnder are the skills-only agents of a home folder, in registry order. None has an environment override
// here: OpenCode and Antigravity CLI document none for these folders, and Cursor's CURSOR_CONFIG_DIR moves its CLI
// configuration file, which nothing here reads.
func skillsAgentsUnder(home, geminiRoot string) []SkillsAgent {
	openCode := filepath.Join(home, ".config", "opencode")
	cursor := filepath.Join(home, ".cursor")
	antigravity := filepath.Join(geminiRoot, "antigravity-cli")
	return []SkillsAgent{
		{ID: cliregistry.OpenCode, Root: openCode, Skills: filepath.Join(openCode, "skills"),
			ReadsSkillsOf: []cliregistry.ID{cliregistry.Claude}, ReadsAgentsSkills: true},
		{ID: cliregistry.Cursor, Root: cursor, Skills: filepath.Join(cursor, "skills"),
			ReadsSkillsOf: []cliregistry.ID{cliregistry.Claude, cliregistry.Codex}, ReadsAgentsSkills: true, NameMustMatchFolder: true},
		{ID: cliregistry.Antigravity, Root: antigravity, Skills: filepath.Join(antigravity, "skills"),
			Extra: []ExtraSkills{
				{Tag: "config", Path: filepath.Join(geminiRoot, "config", "skills"), AlsoReadBy: "the Antigravity app and IDE"},
				{Tag: "gemini", Path: filepath.Join(geminiRoot, "skills")},
			}},
	}
}

// SkillsAgent is the skills-only agent with the id; false for Claude Code, Codex and an id the registry does not hold.
func (r Roots) SkillsAgent(id cliregistry.ID) (SkillsAgent, bool) {
	for _, agent := range r.SkillsAgents {
		if agent.ID == id {
			return agent, true
		}
	}
	return SkillsAgent{}, false
}

func orDefault(value, fallback string) string {
	if value == "" {
		return fallback
	}
	return value
}
