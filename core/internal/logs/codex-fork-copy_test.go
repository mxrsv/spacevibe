package logs

import (
	"fmt"
	"strings"
	"testing"
)

// forkLine is a rollout line at ms after a fixed instant; kind "" gives a line without a timestamp.
func forkLine(ms int, kind, extra string) string {
	if kind == "" {
		return `{"type":"event_msg","payload":{"type":"x"}}`
	}
	return fmt.Sprintf(`{"timestamp":"2026-10-01T10:00:%02d.%03dZ","type":%q,"payload":{%s}}`, ms/1000, ms%1000, kind, extra)
}

const (
	childMeta  = `"id":"child","forked_from_id":"parent"`
	parentMeta = `"id":"parent"`
	settingsP  = `"type":"thread_settings_applied"`
)

// sortFork feeds lines (each tagged with a name in "name|line") and returns the names in emit order, copied ones
// prefixed with "c:". flush adds Flush at the end.
func sortFork(lines []string, flush bool) string {
	var c CodexForkCopy
	var got []string
	names := map[string]string{}
	emit := func(line []byte, copied bool) {
		name := names[string(line)]
		if copied {
			name = "c:" + name
		}
		got = append(got, name)
	}
	for _, tagged := range lines {
		name, line, _ := strings.Cut(tagged, "|")
		names[line] = name
		c.Feed([]byte(line), emit)
	}
	if flush {
		c.Flush(emit)
	}
	return strings.Join(got, " ")
}

func TestCodexForkCopy(t *testing.T) {
	meta := "meta|" + forkLine(0, "session_meta", childMeta)
	pmeta := "pmeta|" + forkLine(2, "session_meta", parentMeta)
	cases := []struct {
		name  string
		lines []string
		flush bool
		want  string
	}{
		{"not a fork", []string{"meta|" + forkLine(0, "session_meta", parentMeta), "a|" + forkLine(1, "event_msg", "")}, false, "meta a"},
		{"empty forked_from_id", []string{"meta|" + forkLine(0, "session_meta", `"forked_from_id":""`), "pmeta|" + forkLine(1, "session_meta", parentMeta)}, false, "meta pmeta"},
		{"no parent session_meta after the fork's own", []string{meta, "a|" + forkLine(1, "event_msg", ""), "b|" + forkLine(2, "event_msg", "")}, false, "meta a b"},
		{"first line read is not a session_meta", []string{"a|" + forkLine(0, "event_msg", ""), "pmeta|" + forkLine(1, "session_meta", childMeta), "b|" + forkLine(2, "session_meta", parentMeta)}, false, "a pmeta b"},
		{"copy ends at a gap", []string{meta, pmeta, "a|" + forkLine(3, "event_msg", ""), "b|" + forkLine(103, "event_msg", "")}, false, "meta c:pmeta c:a b"},
		{"copy ends at a line without a time", []string{meta, pmeta, "a|" + forkLine(0, "", "")}, false, "meta c:pmeta a"},
		{"copy ends when the time steps back", []string{meta, pmeta, "a|" + forkLine(1, "event_msg", "")}, false, "meta c:pmeta a"},
		{"blank and non-object lines pass through", []string{meta, pmeta, "blank|", "junk|not json", "a|" + forkLine(3, "event_msg", "")}, false, "meta c:pmeta blank junk c:a"},
		{"lines after the last settings are the child's at the gap", []string{meta, pmeta, "s|" + forkLine(3, "event_msg", settingsP), "p|" + forkLine(4, "event_msg", ""), "r|" + forkLine(300, "response_item", "")}, false, "meta c:pmeta c:s p r"},
		{"lines between two settings are the parent's", []string{meta, pmeta, "s1|" + forkLine(3, "event_msg", settingsP), "p|" + forkLine(4, "event_msg", ""), "s2|" + forkLine(5, "event_msg", settingsP)}, false, "meta c:pmeta c:s1 c:p c:s2"},
		{"held lines wait without Flush", []string{meta, pmeta, "s|" + forkLine(3, "event_msg", settingsP), "p|" + forkLine(4, "event_msg", "")}, false, "meta c:pmeta c:s"},
		{"Flush lets held lines go as the child's", []string{meta, pmeta, "s|" + forkLine(3, "event_msg", settingsP), "p|" + forkLine(4, "event_msg", "")}, true, "meta c:pmeta c:s p"},
		{"fork of a fork: the copied parent session_meta names its own parent", []string{meta, "pmeta|" + forkLine(2, "session_meta", `"id":"parent","forked_from_id":"grand"`), "g|" + forkLine(3, "session_meta", `"id":"grand"`)}, false, "meta c:pmeta c:g"},
	}
	for _, tc := range cases {
		if got := sortFork(tc.lines, tc.flush); got != tc.want {
			t.Errorf("%s: got %q, want %q", tc.name, got, tc.want)
		}
	}
}

// More held than codexForkHeldMax is not the opening of one turn: the held lines go as copied, and so does the rest of
// the burst until the next settings line.
func TestCodexForkCopyHeldCap(t *testing.T) {
	big := strings.Repeat("x", codexForkHeldMax/2)
	lines := []string{"meta|" + forkLine(0, "session_meta", childMeta), "pmeta|" + forkLine(2, "session_meta", parentMeta),
		"s|" + forkLine(3, "event_msg", settingsP),
		"h1|" + forkLine(4, "event_msg", `"x":"`+big+`1"`), "h2|" + forkLine(5, "event_msg", `"x":"`+big+`2"`),
		"h3|" + forkLine(6, "event_msg", `"x":"3"`)}
	if got, want := sortFork(lines, true), "meta c:pmeta c:s c:h1 c:h2 c:h3"; got != want {
		t.Errorf("got %q, want %q", got, want)
	}
}
