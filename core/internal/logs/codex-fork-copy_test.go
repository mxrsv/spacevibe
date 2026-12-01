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
		{"second session_meta is not the parent's", []string{meta, "other|" + forkLine(1, "session_meta", `"id":"other"`), "a|" + forkLine(2, "event_msg", "")}, false, "meta other a"},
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

// More held lines than codexForkHeldLines are not the opening of one turn: they go as copied, and so does the rest of
// the burst until the next settings line. A few large lines are still a turn's opening.
func TestCodexForkCopyHeldCap(t *testing.T) {
	head := []string{"meta|" + forkLine(0, "session_meta", childMeta), "pmeta|" + forkLine(2, "session_meta", parentMeta),
		"s|" + forkLine(3, "event_msg", settingsP)}
	big := strings.Repeat("x", 3<<20)
	opening := append(append([]string{}, head...), "img|"+forkLine(4, "event_msg", `"x":"`+big+`"`), "img2|"+forkLine(5, "event_msg", `"x":"`+big+`2"`))
	if got, want := sortFork(opening, true), "meta c:pmeta c:s img img2"; got != want {
		t.Errorf("large opening: got %q, want %q", got, want)
	}
	many := append([]string{}, head...)
	var want []string
	for i := 0; i <= codexForkHeldLines+1; i++ {
		name := fmt.Sprintf("h%d", i)
		many = append(many, name+"|"+forkLine(4, "event_msg", fmt.Sprintf(`"n":%d`, i)))
		want = append(want, "c:"+name)
	}
	if got := sortFork(many, true); got != "meta c:pmeta c:s "+strings.Join(want, " ") {
		t.Errorf("many held lines: got %q", got)
	}
}

// FlushIfQuiet ends the burst by the clock: held lines go as the rollout's own once the last line is old enough.
func TestCodexForkCopyFlushIfQuiet(t *testing.T) {
	var c CodexForkCopy
	var got []string
	emit := func(line []byte, copied bool) { got = append(got, fmt.Sprint(copied)) }
	for _, l := range []string{forkLine(0, "session_meta", childMeta), forkLine(2, "session_meta", parentMeta),
		forkLine(3, "event_msg", settingsP), forkLine(4, "event_msg", `"type":"task_started"`)} {
		c.Feed([]byte(l), emit)
	}
	at := func(ms int) float64 { v, _ := lineTimestamp([]byte(forkLine(ms, "event_msg", ""))); return v }
	c.FlushIfQuiet(at(50), emit)
	if strings.Join(got, " ") != "false true true" {
		t.Fatalf("still inside the burst, nothing released: %v", got)
	}
	c.FlushIfQuiet(at(104), emit)
	if strings.Join(got, " ") != "false true true false" {
		t.Fatalf("burst over: want the held task_started as own, got %v", got)
	}
	c.Feed([]byte(forkLine(105, "event_msg", "")), emit)
	if got[len(got)-1] != "false" {
		t.Error("a line after the quiet flush was taken as copied")
	}
}
