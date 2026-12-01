package inventory

import (
	"encoding/json"
	"os"
	"slices"
	"strings"
	"testing"

	"spacevibe.dev/core/internal/roots"
	"spacevibe.dev/core/internal/usage"
)

// Pass one of docs/specs/2026-11-19-multi-cli.md (MC-R17, MC-R19): the skills of OpenCode, Cursor CLI and Antigravity
// CLI, and who can read each skill.

func mkdirs(t *testing.T, h tempHome, dirs ...string) {
	t.Helper()
	for _, dir := range dirs {
		if err := os.MkdirAll(h.path(dir), 0o755); err != nil {
			t.Fatal(err)
		}
	}
}

// readyRows is loadout.rows once a usage scan has finished.
func readyRows(t *testing.T, h tempHome) LoadoutRows {
	t.Helper()
	r := h.roots()
	return BuildLoadoutRows(Read(r), usage.Ready(scanOf(t, r)), mustTime(t, "2026-12-01T00:00:00Z"))
}

func memberAt(rows LoadoutRows, path string) *Item {
	for _, list := range [][]Item{rows.Items, rows.ExtraItems} {
		for i := range list {
			if list[i].Path == path {
				return &list[i]
			}
		}
	}
	return nil
}

func states(cells map[string]CLICell) map[string]string {
	out := map[string]string{}
	for id, cell := range cells {
		out[id] = cell.State
	}
	return out
}

// A skill only in ~/.claude/skills: OpenCode and Cursor CLI load that folder, so they have it (never counted: they
// keep no log SpaceVibe reads); Codex and Antigravity CLI do not.
func TestASkillInClaudesFolderIsReadByOpenCodeAndCursor(t *testing.T) {
	h := newTempHome(t)
	h.write(".claude/skills/foo/SKILL.md", skillFile("foo"))
	mkdirs(t, h, ".codex", ".config/opencode", ".cursor", ".gemini/antigravity-cli")
	rows := readyRows(t, h)

	folder := folderOf(rows, h.path(".claude/skills"))
	if folder == nil || !slices.Equal(folder.ReadBy, []string{"claude", "opencode", "cursor"}) || folder.OwnedBy != "claude" {
		t.Fatalf("~/.claude/skills: %+v", folder)
	}
	if codex := folderOf(rows, h.path(".codex/skills")); codex == nil || !slices.Equal(codex.ReadBy, []string{"codex", "cursor"}) {
		t.Fatalf("~/.codex/skills: %+v", codex)
	}
	foo := memberAt(rows, h.path(".claude/skills/foo"))
	if foo == nil {
		t.Fatal("no skill foo")
	}
	got := states(foo.CLICells)
	want := map[string]string{"claude": got["claude"], "codex": CLICellMissing, "opencode": CLICellUnmeasurable, "cursor": CLICellUnmeasurable, "antigravity": CLICellMissing}
	for id, state := range want {
		if got[id] != state {
			t.Errorf("%s cell = %s, want %s", id, got[id], state)
		}
	}
	if len(got) != 5 {
		t.Errorf("cells for %d agents, want 5", len(got))
	}
	if foo.CLICells["opencode"].Reason != NoCountableLog {
		t.Errorf("OpenCode's reason = %q", foo.CLICells["opencode"].Reason)
	}
	// The v5 fields carry nothing of the three new agents.
	if len(rows.Items) != 1 || len(rows.Roots) != 2 {
		t.Errorf("v5 fields changed: %d items, roots %v", len(rows.Items), rows.Roots)
	}
}

// Each new agent's own folder, and Antigravity CLI's two extra ones, are read as extra items of that agent, each
// folder a copy target only when it is the agent's own.
func TestSkillsOnlyAgentsOwnFolders(t *testing.T) {
	h := newTempHome(t)
	h.write(".config/opencode/skills/a/SKILL.md", skillFile("a"))
	h.write(".cursor/skills/b/SKILL.md", skillFile("b"))
	h.write(".gemini/antigravity-cli/skills/c/SKILL.md", skillFile("c"))
	h.write(".gemini/config/skills/c/SKILL.md", skillFile("c"))
	h.write(".gemini/skills/d/SKILL.md", skillFile("d"))
	rows := readyRows(t, h)

	if len(rows.Items) != 0 || len(rows.ExtraItems) != 5 {
		t.Fatalf("%d v5 items, %d extra items", len(rows.Items), len(rows.ExtraItems))
	}
	ids := map[string]string{
		h.path(".config/opencode/skills/a"):        "opencode:skill:local:a",
		h.path(".cursor/skills/b"):                 "cursor:skill:local:b",
		h.path(".gemini/antigravity-cli/skills/c"): "antigravity:skill:local:c",
		h.path(".gemini/config/skills/c"):          "antigravity:skill:config:c",
		h.path(".gemini/skills/d"):                 "antigravity:skill:gemini:d",
	}
	for path, id := range ids {
		if m := memberAt(rows, path); m == nil || m.ID != id || m.Removable {
			t.Errorf("%s: %+v, want id %s, not removable through v5", path, m, id)
		}
	}
	for path, target := range map[string]bool{
		h.path(".config/opencode/skills"): true, h.path(".cursor/skills"): true, h.path(".gemini/antigravity-cli/skills"): true,
		h.path(".gemini/config/skills"): false, h.path(".gemini/skills"): false,
	} {
		if f := folderOf(rows, path); f == nil || f.CopyTarget != target || len(f.ReadBy) != 1 {
			t.Errorf("%s: %+v, want copyTarget %v and one reader", path, f, target)
		}
	}
	// Only ~/.gemini/config/skills names a reader beyond the registry, on the wire and for the writes; every other folder
	// omits the key.
	for _, f := range rows.Folders {
		want := ""
		if f.Path == h.path(".gemini/config/skills") {
			want = "the Antigravity app and IDE"
		}
		data, err := json.Marshal(f)
		if err != nil {
			t.Fatal(err)
		}
		if f.AlsoReadBy != want || strings.Contains(string(data), "alsoReadBy") != (want != "") {
			t.Errorf("%s: alsoReadBy %q in %s, want %q", f.Path, f.AlsoReadBy, data, want)
		}
	}
	if got := ReadMembers(h.roots()).AlsoReadBy(h.path(".gemini/config/skills")); !slices.Equal(got, []string{"the Antigravity app and IDE"}) {
		t.Errorf("Members.AlsoReadBy %v", got)
	}
	if got := ReadMembers(h.roots()).AlsoReadBy(h.path(".gemini/skills")); len(got) != 0 {
		t.Errorf("Members.AlsoReadBy of ~/.gemini/skills %v", got)
	}
	a := memberAt(rows, h.path(".config/opencode/skills/a"))
	if got := states(a.CLICells); got["opencode"] != CLICellUnmeasurable || got["cursor"] != CLICellMissing || got["claude"] != CLICellMissing {
		t.Errorf("cells of a: %v", got)
	}
	// ReadMembers makes them removable for the per-CLI writes.
	for _, m := range ReadMembers(h.roots()).Items {
		if !m.Removable {
			t.Errorf("%s is not removable through ReadMembers", m.ID)
		}
	}
}

// ~/.agents/skills: with Codex its skills are Codex's and OpenCode and Cursor CLI join the readers; without Codex the
// first agent that reads it lists them.
func TestAgentsSkillsWithTheSkillsOnlyAgents(t *testing.T) {
	h := newTempHome(t)
	h.write(".agents/skills/s/SKILL.md", skillFile("s"))
	mkdirs(t, h, ".codex", ".config/opencode", ".cursor", ".gemini/antigravity-cli")
	rows := readyRows(t, h)
	shared := folderOf(rows, h.path(".agents/skills"))
	if shared == nil || !slices.Equal(shared.ReadBy, []string{"codex", "opencode", "cursor"}) || shared.OwnedBy != "codex" {
		t.Fatalf("with Codex: %+v", shared)
	}
	if m := memberAt(rows, h.path(".agents/skills/s")); m == nil || m.ID != "codex:skill:agents:s" {
		t.Fatalf("with Codex: %+v", m)
	}

	alone := newTempHome(t)
	alone.write(".agents/skills/s/SKILL.md", skillFile("s"))
	mkdirs(t, alone, ".cursor", ".config/opencode")
	rows = readyRows(t, alone)
	shared = folderOf(rows, alone.path(".agents/skills"))
	if shared == nil || !slices.Equal(shared.ReadBy, []string{"opencode", "cursor"}) || shared.OwnedBy != "opencode" {
		t.Fatalf("without Codex: %+v", shared)
	}
	m := memberAt(rows, alone.path(".agents/skills/s"))
	if m == nil || m.ID != "opencode:skill:agents:s" {
		t.Fatalf("without Codex: %+v", m)
	}
	if got := states(m.CLICells); got["opencode"] != CLICellUnmeasurable || got["cursor"] != CLICellUnmeasurable || got["codex"] != CLICellMissing {
		t.Errorf("cells without Codex: %v", got)
	}
}

// An agent that is not found reads nothing and joins no folder's readers.
func TestASkillsOnlyAgentThatIsNotFound(t *testing.T) {
	h := newTempHome(t)
	h.write(".claude/skills/foo/SKILL.md", skillFile("foo"))
	h.write(".gemini/skills/d/SKILL.md", skillFile("d"))
	rows := readyRows(t, h)
	if f := folderOf(rows, h.path(".claude/skills")); f == nil || !slices.Equal(f.ReadBy, []string{"claude"}) {
		t.Fatalf("~/.claude/skills: %+v", f)
	}
	if len(rows.ExtraItems) != 0 || folderOf(rows, h.path(".gemini/skills")) != nil {
		t.Fatalf("Antigravity CLI is not found, yet %d extra items", len(rows.ExtraItems))
	}
}

// Where the skills folder should be there is a file: the agent's skills are unknown, a problem line says so, and the
// path is no copy target.
func TestASkillsFolderThatIsAFile(t *testing.T) {
	h := newTempHome(t)
	h.write(".claude/skills/foo/SKILL.md", skillFile("foo"))
	h.write(".cursor/skills", "not a folder")
	rows := readyRows(t, h)
	f := folderOf(rows, h.path(".cursor/skills"))
	if f == nil || f.CopyTarget {
		t.Fatalf("~/.cursor/skills: %+v, want listed and no copy target", f)
	}
	if !slices.Contains(rows.ExtraProblems, h.path(".cursor/skills")+" is not a folder, so its skills cannot be shown.") || len(rows.Problems) != 0 {
		t.Fatalf("problems %v, extra %v", rows.Problems, rows.ExtraProblems)
	}
}

// rowsOn is readyRows over roots the test has adjusted (PATH folders).
func rowsOn(t *testing.T, r roots.Roots) LoadoutRows {
	t.Helper()
	return BuildLoadoutRows(Read(r), usage.Ready(scanOf(t, r)), mustTime(t, "2026-12-01T00:00:00Z"))
}

// An agent the person stopped tracking reads nothing, like one that is not found: it joins no folder's readers, its own
// folder is not read and its cell is missing. So a skill only Cursor CLI made "not known" counts again on what Claude
// Code's logs say (ND38 no longer applies to it). Tracked and not pinned is still a reader: pinning is what pages show.
func TestAnUntrackedAgentReadsNothing(t *testing.T) {
	h := newTempHome(t)
	h.write(".claude/skills/foo/SKILL.md", skillFile("foo"))
	h.write(".cursor/skills/mine/SKILL.md", skillFile("mine"))
	// One Claude Code session that used no skill: foo's Claude Code cell is a counted zero.
	h.write(".claude/projects/-p/s1.jsonl", `{"type":"user","timestamp":"2026-11-30T10:00:00.000Z","sessionId":"s1","message":{"role":"user","content":"hi"}}`+"\n")
	mkdirs(t, h, ".codex")

	// Tracked and not pinned: Cursor CLI still loads ~/.claude/skills.
	h.write(".spacevibe/agents.json", `{"version":1,"pinned":["claude","codex"],"untracked":[]}`)
	rows := readyRows(t, h)
	if f := folderOf(rows, h.path(".claude/skills")); f == nil || !slices.Equal(f.ReadBy, []string{"claude", "cursor"}) {
		t.Fatalf("tracked, not pinned: ~/.claude/skills %+v", f)
	}
	if foo := memberAt(rows, h.path(".claude/skills/foo")); foo == nil || foo.CLICells["cursor"].State != CLICellUnmeasurable {
		t.Fatalf("tracked, not pinned: foo %+v", foo)
	}

	h.write(".spacevibe/agents.json", `{"version":1,"pinned":["claude","codex"],"untracked":["cursor"]}`)
	rows = readyRows(t, h)
	if f := folderOf(rows, h.path(".claude/skills")); f == nil || !slices.Equal(f.ReadBy, []string{"claude"}) {
		t.Fatalf("untracked: ~/.claude/skills %+v", f)
	}
	if f := folderOf(rows, h.path(".codex/skills")); f == nil || !slices.Equal(f.ReadBy, []string{"codex"}) {
		t.Fatalf("untracked: ~/.codex/skills %+v", f)
	}
	if folderOf(rows, h.path(".cursor/skills")) != nil || memberAt(rows, h.path(".cursor/skills/mine")) != nil {
		t.Fatal("untracked: Cursor CLI's own folder was read")
	}
	foo := memberAt(rows, h.path(".claude/skills/foo"))
	if foo == nil {
		t.Fatal("no skill foo")
	}
	for id, cell := range foo.CLICells {
		if cell.State == CLICellUnmeasurable || cell.State == CLICellUnknown {
			t.Errorf("untracked: %s cell is %s, so the row could not read Never used", id, cell.State)
		}
	}
	if got := foo.CLICells["cursor"].State; got != CLICellMissing {
		t.Errorf("untracked: cursor cell = %s, want missing", got)
	}
	if c := foo.CLICells["claude"]; c.State != CLICellCounted || c.Sessions == nil || *c.Sessions != 0 {
		t.Errorf("untracked: claude cell = %+v, want counted 0", c)
	}

	// A file that is not the list leaves every found agent a reader: a removal still has to name it.
	h.write(".spacevibe/agents.json", "{")
	if f := folderOf(readyRows(t, h), h.path(".claude/skills")); f == nil || !slices.Equal(f.ReadBy, []string{"claude", "cursor"}) {
		t.Fatalf("unreadable list: ~/.claude/skills %+v", f)
	}
}

// An agent found by its command on PATH alone (MC8) has no folder of its own, but it loads the folders of others, so it
// is their reader as long as it is tracked; untracked, it is not.
func TestAnAgentFoundByItsCommandIsAReader(t *testing.T) {
	h := newTempHome(t)
	h.write(".claude/skills/foo/SKILL.md", skillFile("foo"))
	h.write(".agents/skills/s/SKILL.md", skillFile("s"))
	bin := h.write("bin/opencode", "#!/bin/sh\nexit 1\n")
	if err := os.Chmod(bin, 0o755); err != nil {
		t.Fatal(err)
	}
	r := h.roots()
	if len(r.Commands) != 0 {
		t.Fatalf("no PATH given, yet commands %v", r.Commands)
	}
	if f := folderOf(rowsOn(t, r), h.path(".claude/skills")); f == nil || !slices.Equal(f.ReadBy, []string{"claude"}) {
		t.Fatalf("command not on PATH: %+v", f)
	}
	r.Commands = []string{h.path("bin")}
	rows := rowsOn(t, r)
	if f := folderOf(rows, h.path(".claude/skills")); f == nil || !slices.Equal(f.ReadBy, []string{"claude", "opencode"}) {
		t.Fatalf("~/.claude/skills: %+v", f)
	}
	// No Codex: OpenCode is the first found agent that reads ~/.agents/skills, so it lists it.
	if f := folderOf(rows, h.path(".agents/skills")); f == nil || !slices.Equal(f.ReadBy, []string{"opencode"}) || f.OwnedBy != "opencode" {
		t.Fatalf("~/.agents/skills: %+v", f)
	}
	if folderOf(rows, h.path(".config/opencode/skills")) != nil {
		t.Fatal("a folder that does not exist was listed as OpenCode's own")
	}
	if foo := memberAt(rows, h.path(".claude/skills/foo")); foo == nil || foo.CLICells["opencode"].State != CLICellUnmeasurable {
		t.Fatalf("foo: %+v", foo)
	}
	h.write(".spacevibe/agents.json", `{"version":1,"pinned":["claude"],"untracked":["opencode"]}`)
	if f := folderOf(rowsOn(t, r), h.path(".claude/skills")); f == nil || !slices.Equal(f.ReadBy, []string{"claude"}) {
		t.Fatalf("untracked: %+v", f)
	}
}
