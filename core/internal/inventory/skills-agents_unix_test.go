//go:build unix

package inventory

import (
	"slices"
	"testing"
)

// OpenCode's root sits under a folder that denies the lookup, so nobody knows whether OpenCode is there. It still counts
// as a reader of ~/.claude/skills: a removal from that folder has to name it, never take its file unseen.
func TestAnAgentWhoseRootCannotBeReadStillCountsAsAReader(t *testing.T) {
	requireNotRoot(t)
	h := newTempHome(t)
	h.write(".claude/skills/foo/SKILL.md", skillFile("foo"))
	h.write(".config/opencode/skills/mine/SKILL.md", skillFile("mine"))
	denyFolder(t, h.path(".config"))
	rows := readyRows(t, h)

	f := folderOf(rows, h.path(".claude/skills"))
	if f == nil || !slices.Equal(f.ReadBy, []string{"claude", "opencode"}) {
		t.Fatalf("~/.claude/skills: %+v, want OpenCode among the readers", f)
	}
	if !slices.Contains(rows.ExtraProblems, h.path(".config/opencode")+" cannot be read, so its skills cannot be shown.") {
		t.Fatalf("extra problems %v", rows.ExtraProblems)
	}
	// A skill OpenCode would read from ~/.claude/skills is present for it; one it could only have in its own folder is unknown.
	if len(rows.ExtraItems) != 0 {
		t.Fatalf("%d extra items from a folder that cannot be read", len(rows.ExtraItems))
	}
}

// An agent whose root cannot be read joins the readers of ~/.agents/skills even when another agent, later in the
// registry, is the one that lists that folder (no Codex here).
func TestAnUnreadableAgentJoinsAFolderListedAfterIt(t *testing.T) {
	requireNotRoot(t)
	h := newTempHome(t)
	h.write(".agents/skills/s/SKILL.md", skillFile("s"))
	mkdirs(t, h, ".cursor")
	h.write(".config/opencode/skills/mine/SKILL.md", skillFile("mine"))
	denyFolder(t, h.path(".config"))
	rows := readyRows(t, h)
	f := folderOf(rows, h.path(".agents/skills"))
	if f == nil || !slices.Equal(f.ReadBy, []string{"opencode", "cursor"}) || f.OwnedBy != "cursor" {
		t.Fatalf("~/.agents/skills: %+v, want OpenCode among the readers and Cursor CLI the owner", f)
	}
}
