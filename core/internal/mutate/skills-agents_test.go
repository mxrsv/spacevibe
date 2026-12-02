package mutate

import (
	"os"
	"slices"
	"strings"
	"testing"

	"spacevibe.dev/core/internal/coreerr"
)

// Pass one of docs/specs/2026-11-19-multi-cli.md (MC-R17, MC-R19): OpenCode, Cursor CLI and Antigravity CLI have skills
// folders SpaceVibe copies into and removes from. Every test writes under t.TempDir().

// fiveAgentHome has all five agents found. The skill foo is in Claude Code's folder only.
func fiveAgentHome(t *testing.T) tempHome {
	h := newHome(t)
	h.write(".claude/skills/foo/SKILL.md", skillMd("foo", "claude copy"))
	for _, dir := range []string{".codex", ".config/opencode", ".cursor", ".gemini/antigravity-cli"} {
		if err := os.MkdirAll(h.path(dir), 0o755); err != nil {
			t.Fatal(err)
		}
	}
	return h
}

// A copy goes into the target agent's own folder (ND26), and one Undo takes it away again.
func TestCopyToASkillsOnlyAgentThenUndo(t *testing.T) {
	h := fiveAgentHome(t)
	r := h.roots()
	before := tree(t, h.root)
	id := memberID(t, r, h.path(".claude/skills/foo"))

	res := must(CopyTo(r, id, []string{"antigravity"}))
	if res.Entry.Label != "Copied skill foo to Antigravity CLI" || res.Entry.Count != 1 {
		t.Fatalf("result %+v", res)
	}
	if h.read(".gemini/antigravity-cli/skills/foo/SKILL.md") != skillMd("foo", "claude copy") {
		t.Fatal("the copy is not in Antigravity CLI's own folder")
	}
	must(Undo(r, res.Entry.ID))
	after := tree(t, h.root)
	delete(after, ".gemini/antigravity-cli/skills")
	wantSameTree(t, before, after)
}

// OpenCode and Cursor CLI read ~/.claude/skills, so they already have foo: a copy is refused, nothing is written.
func TestCopyToAnAgentThatAlreadyReadsTheSkill(t *testing.T) {
	h := fiveAgentHome(t)
	r := h.roots()
	before := tree(t, h.root)
	id := memberID(t, r, h.path(".claude/skills/foo"))
	for cli, name := range map[string]string{"opencode": "OpenCode", "cursor": "Cursor CLI"} {
		_, err := CopyTo(r, id, []string{cli})
		if msg := wantErr(t, err, coreerr.StatusConflict); msg != name+" already has foo, so nothing was copied." {
			t.Fatal(msg)
		}
	}
	wantSameTree(t, before, tree(t, h.root))
}

// Cursor loads a skill only when its name is its folder's name: a copy it would not load is not made.
func TestCopyToCursorNeedsTheNameToMatchTheFolder(t *testing.T) {
	h := newHome(t)
	h.write(".config/opencode/skills/folder-name/SKILL.md", skillMd("other-name", "opencode only"))
	if err := os.MkdirAll(h.path(".cursor"), 0o755); err != nil {
		t.Fatal(err)
	}
	r := h.roots()
	before := tree(t, h.root)
	_, err := CopyTo(r, memberID(t, r, h.path(".config/opencode/skills/folder-name")), []string{"cursor"})
	want := "Cursor CLI only loads a skill whose name is its folder's name, and other-name is in the folder \"folder-name\", so nothing was copied. Rename one of them first."
	if msg := wantErr(t, err, coreerr.StatusConflict); msg != want {
		t.Fatal(msg)
	}
	wantSameTree(t, before, tree(t, h.root))
}

// A skills-only agent has no Subagents: a copy of one is refused before any path is built.
func TestCopyAnAgentToASkillsOnlyAgentIsRefused(t *testing.T) {
	h := fiveAgentHome(t)
	h.write(".claude/agents/rev.md", "---\nname: rev\ndescription: Reviews\n---\n\nReview the change.\n")
	r := h.roots()
	before := tree(t, h.root)
	_, err := CopyTo(r, memberID(t, r, h.path(".claude/agents/rev.md")), []string{"opencode"})
	if msg := wantErr(t, err, coreerr.StatusConflict); msg != "OpenCode has no agents, so nothing was copied." {
		t.Fatal(msg)
	}
	wantSameTree(t, before, tree(t, h.root))
}

// Claude Code's file is also what OpenCode and Cursor CLI read: it goes only when all three are named, and one Undo
// brings it back.
func TestRemoveFromAFolderOtherAgentsReadNeedsThemAll(t *testing.T) {
	h := fiveAgentHome(t)
	r := h.roots()
	before := tree(t, h.root)
	id := memberID(t, r, h.path(".claude/skills/foo"))

	_, err := RemoveFrom(r, id, []string{"claude"})
	want := "foo is one file that Claude Code and OpenCode and Cursor CLI read, so it can only be removed from all of them at once. Nothing was changed."
	if msg := wantErr(t, err, coreerr.StatusConflict); msg != want {
		t.Fatal(msg)
	}
	wantSameTree(t, before, tree(t, h.root))

	res := must(RemoveFrom(r, id, []string{"claude", "opencode", "cursor"}))
	if res.Entry.Count != 1 || !slices.Equal(res.Lost, []string{"claude", "opencode", "cursor"}) || len(res.StillHave) != 0 {
		t.Fatalf("result %+v", res)
	}
	if exists(h.path(".claude/skills/foo")) {
		t.Fatal("the file is still there")
	}
	must(Undo(r, res.Entry.ID))
	wantSameTree(t, before, tree(t, h.root))
}

// An agent the person stopped tracking is no reader (<data>/agents.json): a removal no longer has to name it, and naming
// it is refused because it does not have the skill. One that is tracked and not pinned still has to be named.
func TestRemoveFromLeavesOutAnUntrackedAgent(t *testing.T) {
	h := fiveAgentHome(t)
	h.write(".spacevibe/agents.json", `{"version":1,"pinned":["claude","codex"],"untracked":["cursor"]}`)
	r := h.roots()
	before := tree(t, h.root)
	id := memberID(t, r, h.path(".claude/skills/foo"))

	_, err := RemoveFrom(r, id, []string{"claude"})
	want := "foo is one file that Claude Code and OpenCode read, so it can only be removed from all of them at once. Nothing was changed."
	if msg := wantErr(t, err, coreerr.StatusConflict); msg != want {
		t.Fatal(msg)
	}
	_, err = RemoveFrom(r, id, []string{"claude", "opencode", "cursor"})
	if msg := wantErr(t, err, coreerr.StatusConflict); msg != "Cursor CLI does not have foo, so nothing was removed." {
		t.Fatal(msg)
	}
	wantSameTree(t, before, tree(t, h.root))

	h.write(".spacevibe/agents.json", `{"version":1,"pinned":["claude","codex"],"untracked":["cursor","opencode"]}`)
	before = tree(t, h.root)
	res := must(RemoveFrom(r, id, []string{"claude"}))
	if !slices.Equal(res.Lost, []string{"claude"}) || len(res.StillHave) != 0 {
		t.Fatalf("result %+v", res)
	}
	must(Undo(r, res.Entry.ID))
	wantSameTree(t, before, tree(t, h.root))
}

// A skill in a skills-only agent's own folder, and in Antigravity CLI's ~/.gemini/skills, is removed and restored.
func TestRemoveFromASkillsOnlyAgentsOwnFolders(t *testing.T) {
	h := fiveAgentHome(t)
	h.write(".config/opencode/skills/mine/SKILL.md", skillMd("mine", "opencode only"))
	h.write(".gemini/skills/old/SKILL.md", skillMd("old", "left from Gemini CLI"))
	r := h.roots()
	before := tree(t, h.root)

	own := must(RemoveFrom(r, memberID(t, r, h.path(".config/opencode/skills/mine")), []string{"opencode"}))
	if own.Entry.Label != "Removed skill mine from OpenCode" || exists(h.path(".config/opencode/skills/mine")) {
		t.Fatalf("result %+v", own)
	}
	extra := must(RemoveFrom(r, memberID(t, r, h.path(".gemini/skills/old")), []string{"antigravity"}))
	if extra.Entry.Label != "Removed skill old from Antigravity CLI" || exists(h.path(".gemini/skills/old")) {
		t.Fatalf("result %+v", extra)
	}
	must(Undo(r, extra.Entry.ID))
	must(Undo(r, own.Entry.ID))
	wantSameTree(t, before, tree(t, h.root))

	// Only the skills folders are managed, never the rest of an agent's configuration.
	guard := newContainment(r)
	if !guard.managedPath(h.path(".config/opencode/skills/mine")) || guard.managedPath(h.path(".config/opencode/opencode.json")) ||
		guard.managedPath(h.path(".cursor/cli-config.json")) || guard.managedPath(h.path(".gemini/settings.json")) {
		t.Fatal("containment of the skills-only agents is wrong")
	}
}

// ~/.gemini/config/skills is also read by the Antigravity app and IDE, which SpaceVibe does not know: one press on
// Antigravity CLI never takes a skill out of it, alone or together with the CLI's own copy.
func TestRemoveFromNeverTakesTheFolderTheAntigravityAppReads(t *testing.T) {
	h := fiveAgentHome(t)
	h.write(".gemini/config/skills/shared/SKILL.md", skillMd("shared", "app, IDE and CLI"))
	h.write(".gemini/antigravity-cli/skills/both/SKILL.md", skillMd("both", "the CLI's own copy"))
	h.write(".gemini/config/skills/both/SKILL.md", skillMd("both", "the shared copy"))
	r := h.roots()
	before := tree(t, h.root)
	for _, path := range []string{".gemini/config/skills/shared", ".gemini/antigravity-cli/skills/both"} {
		_, err := RemoveFrom(r, memberID(t, r, h.path(path)), []string{"antigravity"})
		msg := wantErr(t, err, coreerr.StatusConflict)
		if !strings.Contains(msg, h.path(".gemini/config/skills")+", which the Antigravity app and IDE read too, so it was not removed. Nothing was changed.") {
			t.Fatal(msg)
		}
	}
	wantSameTree(t, before, tree(t, h.root))
}

// loadout.removeMany takes a skill out of ~/.gemini/config/skills only when the call names the Antigravity app and IDE,
// which the shell does once it has shown them in the sheet or the review: unnamed, or with someone else named, it is
// refused and nothing changes; named, it is one journal entry whose result and label say they lost it, and one Undo
// puts every file back byte for byte.
func TestRemoveManyTakesTheFolderTheAntigravityAppReadsOnlyWhenNamed(t *testing.T) {
	const app = "the Antigravity app and IDE"
	h := fiveAgentHome(t)
	h.write(".gemini/config/skills/shared/SKILL.md", skillMd("shared", "app, IDE and CLI"))
	h.write(".gemini/config/skills/shared/notes/usage.md", "Read by the app, the IDE and the CLI.\n")
	r := h.roots()
	before := tree(t, h.root)
	id := memberID(t, r, h.path(".gemini/config/skills/shared"))

	for _, named := range [][]string{nil, {"the Antigravity app"}} {
		_, err := RemoveMany(r, []string{id}, named...)
		msg := wantErr(t, err, coreerr.StatusConflict)
		if msg != "shared is also in "+h.path(".gemini/config/skills")+", which "+app+" read too, so it was not removed. Nothing was changed." {
			t.Fatal(msg)
		}
	}
	wantSameTree(t, before, tree(t, h.root))

	res := must(RemoveMany(r, []string{id}, app))
	if !slices.Equal(res.Lost, []string{"antigravity"}) || !slices.Equal(res.AlsoLost, []string{app}) || res.Entry.Count != 1 ||
		res.Entry.Label != "Removed skill shared from Antigravity CLI and "+app {
		t.Fatalf("result %+v", res)
	}
	if exists(h.path(".gemini/config/skills/shared")) {
		t.Fatal("the skill is still in ~/.gemini/config/skills")
	}
	must(Undo(r, res.Entry.ID))
	wantSameTree(t, before, tree(t, h.root))

	// A removal that takes nothing from that folder names nobody else and needs no name.
	h.write(".gemini/skills/old/SKILL.md", skillMd("old", "left from Gemini CLI"))
	plain := must(RemoveMany(r, []string{memberID(t, r, h.path(".gemini/skills/old"))}))
	if plain.AlsoLost != nil || plain.Entry.Label != "Removed skill old from Antigravity CLI" {
		t.Fatalf("result %+v", plain)
	}
}

// Cursor does not load a skill whose name is not its folder's name, also from a folder it reads: Add says so instead of
// claiming Cursor already has it.
func TestCopyToCursorSaysTheNameRuleBeforeAlreadyHas(t *testing.T) {
	h := newHome(t)
	h.write(".claude/skills/folder-a/SKILL.md", skillMd("other-name", "claude"))
	if err := os.MkdirAll(h.path(".cursor"), 0o755); err != nil {
		t.Fatal(err)
	}
	r := h.roots()
	_, err := CopyTo(r, memberID(t, r, h.path(".claude/skills/folder-a")), []string{"cursor"})
	if msg := wantErr(t, err, coreerr.StatusConflict); !strings.HasPrefix(msg, "Cursor CLI only loads a skill whose name is its folder's name") {
		t.Fatal(msg)
	}
}

// An id the registry does not hold is still refused, for a copy and for a removal.
func TestSkillsOnlyAgentsDoNotOpenTheDoorToUnknownIDs(t *testing.T) {
	h := fiveAgentHome(t)
	r := h.roots()
	id := memberID(t, r, h.path(".claude/skills/foo"))
	if _, err := CopyTo(r, id, []string{"amp"}); wantErr(t, err, coreerr.StatusBadRequest) != msgNotAKnownCLI {
		t.Fatal("an unknown copy target was not refused")
	}
	if _, err := RemoveFrom(r, id, []string{"claude", "amp"}); wantErr(t, err, coreerr.StatusBadRequest) != msgNotAKnownCLI {
		t.Fatal("an unknown CLI in a removal was not refused")
	}
}
