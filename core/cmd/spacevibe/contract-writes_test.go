package main

import (
	"bytes"
	"encoding/json"
	"os"
	"path/filepath"
	"strconv"
	"strings"
	"testing"

	"spacevibe.dev/core/internal/roots"
)

type invItem struct {
	ID        string `json:"id"`
	CLI       string `json:"cli"`
	Kind      string `json:"kind"`
	Name      string `json:"name"`
	Owner     string `json:"owner"`
	Path      string `json:"path"`
	Removable bool   `json:"removable"`
	Scope     string `json:"scope"`
}

// writeCases are the contract cases that change files or prove a write is refused.
func writeCases(t *testing.T) {
	t.Run("loadout_removeItem_then_undo", func(t *testing.T) {
		c := startOn(t, shippedBin, copiedHome(t))
		c.initialize()
		var snap struct{ Items []invItem }
		decodeInto(t, c.ok(c.call("1", "inventory.read", `{}`)), &snap)
		var victim, plugin *invItem
		for i := range snap.Items {
			it := &snap.Items[i]
			switch {
			case victim == nil && it.CLI == "claude" && it.Kind == "agent" && it.Owner == "user" && it.Removable && it.Scope == "global":
				victim = it
			case plugin == nil && !it.Removable:
				plugin = it
			}
		}
		if victim == nil || plugin == nil {
			t.Fatalf("the fixture lacks a removable agent or a locked item: %+v", snap.Items)
		}
		before, err := os.ReadFile(victim.Path)
		if err != nil {
			t.Fatal(err)
		}
		infoBefore, _ := os.Stat(victim.Path)

		// Refusals change nothing.
		if got := c.status(c.call("2", "loadout.removeItem", `{"id":"`+plugin.ID+`"}`)); got != 403 {
			t.Errorf("a plugin item: status %d", got)
		}
		if got := c.status(c.call("3", "loadout.removeItem", `{"id":"claude:agent:local:no-such.md"}`)); got != 404 {
			t.Errorf("an unknown id: status %d", got)
		}
		c.wantError(c.call("4", "loadout.removeItem", `{"id":"x","path":"/etc/passwd"}`), -32602)
		c.wantError(c.call("5", "loadout.removeItem", `{"id":7}`), -32602)
		var hist struct{ Entries []json.RawMessage }
		decodeInto(t, c.ok(c.call("6", "journal.history", `{}`)), &hist)
		if len(hist.Entries) != 0 {
			t.Fatalf("a refused write left %d journal entries", len(hist.Entries))
		}

		var removed struct {
			Entry struct {
				ID, Label string
				Undone    bool
				Count     int
			}
		}
		decodeInto(t, c.ok(c.call("7", "loadout.removeItem", `{"id":"`+victim.ID+`"}`)), &removed)
		c.norm.mask(removed.Entry.ID, "$ENTRY_ID")
		if !strings.HasPrefix(removed.Entry.Label, "Removed agent "+victim.Name) || removed.Entry.Undone || removed.Entry.Count == 0 {
			t.Fatalf("entry %+v", removed.Entry)
		}
		if _, err := os.Lstat(victim.Path); err == nil {
			t.Fatal("the agent file is still there")
		}
		decodeInto(t, c.ok(c.call("8", "journal.history", `{}`)), &hist)
		if len(hist.Entries) != 1 {
			t.Fatalf("history has %d entries", len(hist.Entries))
		}

		var undone struct{ Label string }
		decodeInto(t, c.ok(c.call("9", "journal.undo", `{"id":"`+removed.Entry.ID+`"}`)), &undone)
		if undone.Label != removed.Entry.Label {
			t.Fatalf("undo label %q", undone.Label)
		}
		after, err := os.ReadFile(victim.Path)
		if err != nil || !bytes.Equal(before, after) {
			t.Fatalf("the file is not back byte for byte (%v)", err)
		}
		if infoAfter, _ := os.Stat(victim.Path); infoAfter.Mode() != infoBefore.Mode() {
			t.Errorf("mode %v, was %v", infoAfter.Mode(), infoBefore.Mode())
		}
		if got := c.status(c.call("10", "journal.undo", `{"id":"`+removed.Entry.ID+`"}`)); got != 409 { // already undone
			t.Errorf("a second undo: status %d", got)
		}
		if got := c.status(c.call("11", "journal.undo", `{"id":"no-such-entry"}`)); got != 404 {
			t.Errorf("an unknown entry: status %d", got)
		}
		decodeInto(t, c.ok(c.call("12", "journal.history", `{}`)), &hist)
		var first struct{ Undone bool }
		decodeInto(t, hist.Entries[0], &first)
		if !first.Undone {
			t.Error("history does not show the entry as undone")
		}
		c.finish("loadout_removeItem_then_undo")
	})

	t.Run("rules_changeVerdicts_then_undo", func(t *testing.T) {
		home := copiedHome(t)
		c := startOn(t, shippedBin, home)
		c.initialize()
		file := filepath.Join(home, ".claude", "settings.json")
		global := `"scope":"global","dir":null`

		// Setup: two rules the call will move, and one that makes the stale case. The setup entries are undone last.
		for i, rule := range []string{"Bash(sv-one)", "Bash(sv-two)"} {
			var added struct{ Entry struct{ ID string } }
			decodeInto(t, c.ok(c.call(strconv.Itoa(1+i), "rules.add", `{`+global+`,"verdict":"allow","rule":"`+rule+`"}`)), &added)
			c.norm.mask(added.Entry.ID, "$SETUP_ID_"+strconv.Itoa(1+i))
		}
		afterSetup, err := os.ReadFile(file) // the file after the setup adds: the byte-exact Undo target
		if err != nil {
			t.Fatal(err)
		}

		// Refusals change nothing.
		for _, refusal := range []struct {
			id, params string
			status     int
		}{
			{"3", `{` + global + `,"to":"deny","rules":[]}`, 400},
			{"4", `{` + global + `,"to":"deny","rules":[{"rule":"Bash(sv-one)","from":"deny"}]}`, 400},
			{"5", `{` + global + `,"to":"maybe","rules":[{"rule":"Bash(sv-one)","from":"allow"}]}`, 400},
			{"6", `{` + global + `,"to":"deny","rules":[{"rule":"Bash(sv-one)","from":"allow"},{"rule":"Bash(sv-two)","from":"ask"}]}`, 409},
		} {
			if got := c.status(c.call(refusal.id, "rules.changeVerdicts", refusal.params)); got != refusal.status {
				t.Errorf("call %s: status %d, want %d", refusal.id, got, refusal.status)
			}
		}
		c.wantError(c.call("7", "rules.changeVerdicts", `{`+global+`,"to":"deny","rules":[{"rule":"Bash(sv-one)","from":"allow","extra":1}]}`), -32602)
		if now, _ := os.ReadFile(file); !bytes.Equal(now, afterSetup) {
			t.Fatal("a refused call changed the settings file")
		}

		var moved struct {
			Entry struct {
				ID, Label string
				Count     int
			}
		}
		decodeInto(t, c.ok(c.call("8", "rules.changeVerdicts", `{`+global+`,"to":"deny","rules":[{"rule":"Bash(sv-one)","from":"allow"},{"rule":"Bash(sv-two)","from":"allow"}]}`)), &moved)
		c.norm.mask(moved.Entry.ID, "$ENTRY_ID")
		if moved.Entry.Label != "Changed 2 rules to deny (global)" || moved.Entry.Count != 1 {
			t.Fatalf("entry %+v", moved.Entry)
		}
		var hist struct{ Entries []json.RawMessage }
		decodeInto(t, c.ok(c.call("9", "journal.history", `{}`)), &hist)
		if len(hist.Entries) != 3 { // two adds and one change
			t.Fatalf("history has %d entries, want 3", len(hist.Entries))
		}
		decodeInto(t, c.ok(c.call("10", "journal.undo", `{"id":"`+moved.Entry.ID+`"}`)), &struct{ Label string }{})
		if now, _ := os.ReadFile(file); !bytes.Equal(now, afterSetup) {
			t.Fatal("Undo did not put the settings file back byte for byte")
		}
		c.finish("rules_changeVerdicts_then_undo")
	})

	t.Run("findings_keep_then_undo", func(t *testing.T) {
		home := copiedHome(t)
		c := startOn(t, shippedBin, home)
		c.initialize()
		const id = "W:claude:five_hour:1794000000"
		var list struct{ Kept []string }
		decodeInto(t, c.ok(c.call("1", "findings.kept", `{}`)), &list)
		if list.Kept == nil || len(list.Kept) != 0 {
			t.Fatalf("no list yet: %#v", list.Kept)
		}

		// Refusals change nothing.
		if got := c.status(c.call("2", "findings.keep", `{"id":""}`)); got != 400 {
			t.Errorf("an empty id: status %d", got)
		}
		if got := c.status(c.call("3", "findings.unkeep", `{"id":"`+id+`"}`)); got != 409 {
			t.Errorf("unkeep of an id not kept: status %d", got)
		}
		c.wantError(c.call("4", "findings.keep", `{"id":"`+id+`","note":"x"}`), -32602)
		var hist struct{ Entries []json.RawMessage }
		decodeInto(t, c.ok(c.call("5", "journal.history", `{}`)), &hist)
		if len(hist.Entries) != 0 {
			t.Fatalf("a refused keep left %d journal entries", len(hist.Entries))
		}

		var keptEntry struct {
			Entry struct {
				ID, Label string
				Count     int
			}
		}
		decodeInto(t, c.ok(c.call("6", "findings.keep", `{"id":"`+id+`"}`)), &keptEntry)
		c.norm.mask(keptEntry.Entry.ID, "$ENTRY_ID")
		if keptEntry.Entry.Label != "Kept a finding" || keptEntry.Entry.Count != 1 {
			t.Fatalf("entry %+v", keptEntry.Entry)
		}
		decodeInto(t, c.ok(c.call("7", "findings.kept", `{}`)), &list)
		if len(list.Kept) != 1 || list.Kept[0] != id {
			t.Fatalf("kept = %q", list.Kept)
		}
		if got := c.status(c.call("8", "findings.keep", `{"id":"`+id+`"}`)); got != 409 {
			t.Errorf("a second keep: status %d", got)
		}
		decodeInto(t, c.ok(c.call("9", "journal.undo", `{"id":"`+keptEntry.Entry.ID+`"}`)), &struct{ Label string }{})
		decodeInto(t, c.ok(c.call("10", "findings.kept", `{}`)), &list)
		if len(list.Kept) != 0 {
			t.Fatalf("after Undo: kept = %q", list.Kept)
		}
		if _, err := os.Lstat(filepath.Join(home, ".spacevibe", "kept-findings.json")); err == nil {
			t.Error("Undo of the first keep left the list file")
		}
		c.finish("findings_keep_then_undo")
	})

	t.Run("clis_track_pin_then_undo", func(t *testing.T) {
		home := copiedHome(t)
		// opencode on a PATH folder inside HOME is found with no configuration folder; nothing is run (MC8).
		bin := filepath.Join(home, "bin")
		if err := os.MkdirAll(bin, 0o755); err != nil {
			t.Fatal(err)
		}
		if err := os.WriteFile(filepath.Join(bin, "opencode"), []byte("#!/bin/sh\nexit 1\n"), 0o755); err != nil {
			t.Fatal(err)
		}
		c := startOn(t, shippedBin, home, "PATH="+bin+string(os.PathListSeparator)+os.Getenv("PATH"))
		c.norm.mask(bin, "$HOME/bin")
		c.initialize()
		type agent struct {
			ID                     string
			Found, Tracked, Pinned bool
		}
		var st struct {
			Agents    []agent
			Pinned    []string
			MaxPinned int
		}
		decodeInto(t, c.ok(c.call("1", "clis.state", `{}`)), &st)
		// The first launch pins the agents with session logs only (ND39): OpenCode is found and tracked, not pinned.
		if strings.Join(st.Pinned, ",") != "claude,codex" || st.MaxPinned != 5 || len(st.Agents) != 5 {
			t.Fatalf("first state: %+v", st)
		}
		if a := st.Agents[2]; a.ID != "opencode" || !a.Found || !a.Tracked || a.Pinned {
			t.Fatalf("opencode: %+v", a)
		}
		if a := st.Agents[3]; a.ID != "cursor" || a.Found || a.Tracked || a.Pinned {
			t.Fatalf("cursor: %+v", a)
		}

		// Refusals change nothing.
		if got := c.status(c.call("2", "clis.track", `{"cli":"cursor","tracked":true}`)); got != 409 {
			t.Errorf("track an agent not found: status %d", got)
		}
		if got := c.status(c.call("3", "clis.pin", `{"cli":"antigravity","pinned":true}`)); got != 409 {
			t.Errorf("pin an agent not tracked: status %d", got)
		}
		if got := c.status(c.call("4", "clis.track", `{"cli":"gemini","tracked":false}`)); got != 400 {
			t.Errorf("an unknown agent: status %d", got)
		}
		if got := c.status(c.call("5", "clis.reorder", `{"pinned":["claude"]}`)); got != 409 {
			t.Errorf("a reorder that leaves one out: status %d", got)
		}
		c.wantError(c.call("6", "clis.pin", `{"cli":"codex","pinned":false,"at":1}`), -32602)
		var hist struct{ Entries []json.RawMessage }
		decodeInto(t, c.ok(c.call("7", "journal.history", `{}`)), &hist)
		if len(hist.Entries) != 0 {
			t.Fatalf("a refused write left %d journal entries", len(hist.Entries))
		}

		var reordered, untracked struct {
			Entry struct {
				ID, Label string
				Count     int
			}
		}
		decodeInto(t, c.ok(c.call("8", "clis.reorder", `{"pinned":["codex","claude"]}`)), &reordered)
		c.norm.mask(reordered.Entry.ID, "$ENTRY_ID")
		if reordered.Entry.Label != "Reordered the pinned agents" || reordered.Entry.Count != 1 {
			t.Fatalf("entry %+v", reordered.Entry)
		}
		decodeInto(t, c.ok(c.call("9", "clis.track", `{"cli":"claude","tracked":false}`)), &untracked)
		c.norm.mask(untracked.Entry.ID, "$ENTRY_ID_2")
		if untracked.Entry.Label != "Stopped tracking Claude Code" {
			t.Fatalf("entry %+v", untracked.Entry)
		}
		decodeInto(t, c.ok(c.call("10", "clis.state", `{}`)), &st)
		if strings.Join(st.Pinned, ",") != "codex" || st.Agents[0].Tracked {
			t.Fatalf("after untracking a pinned agent: %+v", st)
		}
		decodeInto(t, c.ok(c.call("11", "journal.undo", `{"id":"`+untracked.Entry.ID+`"}`)), &struct{ Label string }{})
		decodeInto(t, c.ok(c.call("12", "clis.state", `{}`)), &st)
		if strings.Join(st.Pinned, ",") != "codex,claude" {
			t.Fatalf("after Undo: pinned %v", st.Pinned)
		}
		decodeInto(t, c.ok(c.call("13", "journal.undo", `{"id":"`+reordered.Entry.ID+`"}`)), &struct{ Label string }{})
		// The first clis.state stored the first-launch order outside the journal: Undo of the first write goes back to it.
		data, err := os.ReadFile(filepath.Join(home, ".spacevibe", "agents.json"))
		if err != nil || string(data) != `{"version":1,"pinned":["claude","codex"],"untracked":[]}`+"\n" {
			t.Errorf("after Undo of the first write: %q, %v", data, err)
		}
		c.finish("clis_track_pin_then_undo")
	})

	t.Run("write_guard_installed", func(t *testing.T) {
		real, err := roots.RealHome()
		if err != nil {
			t.Skip(err)
		}
		// The probe sits in a folder that does not exist: with the guard missing the write fails for a different
		// reason and nothing is created, so a broken guard shows up as a wrong message, never as a stray file.
		probe := filepath.Join(real, ".spacevibe-never-written", "probe")
		c := startCore(t, debugBin)
		c.norm = newNormalizer(c.home)
		c.norm.mask(real, "$REAL_HOME") // a transcript never names the real home (S-R2)
		c.initialize()
		r := c.call("1", "debug.write", `{"path":`+quote(probe)+`}`)
		if got := c.status(r); got != 500 || !strings.Contains(r.Error.Message, "real home") {
			t.Fatalf("a write aimed at the real home got %d %q, want the guard's refusal", got, r.Error.Message)
		}
		if _, err := os.Lstat(filepath.Dir(probe)); err == nil {
			t.Fatal("the probe folder exists under the real home")
		}
		// A write inside the synthetic home is not refused.
		own := filepath.Join(c.home, "own-file")
		if r := c.call("2", "debug.write", `{"path":`+quote(own)+`}`); r.Error != nil {
			t.Fatalf("a write in the synthetic home was refused: %+v", r.Error)
		}
		c.finish("write_guard_installed")
	})
}

func quote(s string) string { b, _ := json.Marshal(s); return string(b) }
