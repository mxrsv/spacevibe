package logs

import (
	"bytes"
	"fmt"
	"strings"
	"testing"
	"time"
)

// probeRollout builds a rollout from (ms, kind, payload) rows and returns it with the offset each line starts at.
type probeRow struct {
	ms      int
	kind    string
	payload string
}

func probeRollout(rows []probeRow) (data []byte, starts []int64) {
	base := time.Date(2026, 10, 1, 10, 0, 0, 0, time.UTC)
	var buf bytes.Buffer
	for _, r := range rows {
		starts = append(starts, int64(buf.Len()))
		if r.kind == "" {
			buf.WriteString(`{"type":"event_msg","payload":{"type":"x"}}` + "\n")
			continue
		}
		at := base.Add(time.Duration(r.ms) * time.Millisecond).Format("2006-01-02T15:04:05.000Z")
		fmt.Fprintf(&buf, `{"timestamp":%q,"type":%q,"payload":{%s}}`+"\n", at, r.kind, r.payload)
	}
	return buf.Bytes(), starts
}

// forkRows is a fork that copied n parent lines, written perStep ms apart from ms 1, then its own settings line, then
// its own turn a second later. A filler payload makes each copied line about 300 bytes.
func forkRows(n int, perStep float64) []probeRow {
	fill := `"type":"x","text":"` + strings.Repeat("p", 240) + `"`
	rows := []probeRow{{0, "session_meta", childMeta}, {1, "session_meta", parentMeta}}
	for i := 0; i < n; i++ {
		rows = append(rows, probeRow{1 + int(float64(i+1)*perStep), "event_msg", fill})
	}
	end := 1 + int(float64(n+1)*perStep)
	rows = append(rows, probeRow{end, "event_msg", settingsP})
	rows = append(rows, probeRow{end + 1000, "event_msg", `"type":"task_started"`}, probeRow{end + 1001, "event_msg", fill})
	return rows
}

func TestCodexForkCopyCovers(t *testing.T) {
	// A copy of 20 000 lines written over 4 s (0.2 ms a line): far more than one window and far longer than the gap.
	rows := forkRows(20_000, 0.2)
	data, starts := probeRollout(rows)
	r := bytes.NewReader(data)
	size := int64(len(data))
	settingsLine := len(rows) - 3
	covers := func(start int64) bool { return CodexForkCopyCovers(r, size, start) }
	for _, line := range []int{2, 500, 10_000, settingsLine - 1} {
		// A read that starts in the middle of the line before passes this line first.
		if !covers(starts[line] - 5) {
			t.Errorf("a read whose first line is copied line %d: want inside the copy", line)
		}
	}
	if !covers(starts[settingsLine] - 5) {
		t.Error("a read whose first line is the fork's own settings line, last of the burst: want inside the copy")
	}
	if covers(starts[settingsLine+1] - 5) {
		t.Error("a read whose first line comes after the burst: want no copy")
	}
	if covers(starts[settingsLine+1]) {
		t.Error("a read that starts on the fork's last line: want no copy")
	}

	// The cost follows how long the copy took to write, not its size.
	p := &copyProbe{r: r, size: size}
	a := starts[1]
	b := starts[10_000]
	ta, _ := p.timeAt(a)
	tb, _ := p.timeAt(b)
	if p.burstEnds(a, ta, b, tb) || p.steps > 400 || p.read > 2<<20 {
		t.Errorf("probe of a 2 s copy: want no end in under 400 steps and 2 MiB, got %d steps and %d bytes", p.steps, p.read)
	}

	doubts := map[string][]probeRow{
		"not a fork":            append([]probeRow{{0, "session_meta", parentMeta}}, rows[1:]...),
		"copied nothing":        append([]probeRow{rows[0]}, rows[2:]...),
		"another parent":        append([]probeRow{rows[0], {1, "session_meta", `"id":"other"`}}, rows[2:]...),
		"a stall inside a copy": append(append(append([]probeRow{}, rows[:300]...), probeRow{300, "event_msg", settingsP}), shift(rows[300:], 300)...),
	}
	for name, rows := range doubts {
		data, starts := probeRollout(rows)
		if CodexForkCopyCovers(bytes.NewReader(data), int64(len(data)), starts[10_000]-5) {
			t.Errorf("%s: want no copy", name)
		}
	}
	// The known limit: a line the bisection skips is not read, so a line without a time or a clock stepping back
	// between two close samples does not end the copy as it does for a read from the head. One Codex write of a copy
	// has neither.
	limits := map[string][]probeRow{
		"a line without a time": append(append(append([]probeRow{}, rows[:300]...), probeRow{}), rows[300:]...),
		"a clock stepping back": append(append(append([]probeRow{}, rows[:300]...), probeRow{-5_000, "event_msg", settingsP}), rows[300:]...),
	}
	for name, rows := range limits {
		data, starts := probeRollout(rows)
		if !CodexForkCopyCovers(bytes.NewReader(data), int64(len(data)), starts[10_000]-5) {
			t.Errorf("%s between samples: the probe now sees it; update the limit in usage.md and this test", name)
		}
	}
}

func shift(rows []probeRow, ms int) []probeRow {
	out := make([]probeRow, len(rows))
	for i, r := range rows {
		r.ms += ms
		out[i] = r
	}
	return out
}

// A read started inside the copy sorts like one from the head: copied lines until the burst ends, then the fork's own,
// with the opening it sent behind its settings line held and released as its own.
func TestCodexForkCopyStartInside(t *testing.T) {
	lines := []string{
		"p1|" + forkLine(10, "event_msg", `"type":"user_message"`),
		"p2|" + forkLine(11, "event_msg", settingsP),
		"p3|" + forkLine(12, "event_msg", `"type":"x"`),
		"own|" + forkLine(13, "event_msg", settingsP),
		"open|" + forkLine(13, "event_msg", `"type":"task_started"`),
		"later|" + forkLine(900, "event_msg", `"type":"x"`),
	}
	feed := func(inside bool) string {
		var c CodexForkCopy
		c.StartInside(inside)
		var got []string
		names := map[string]string{}
		for _, tagged := range lines {
			name, line, _ := strings.Cut(tagged, "|")
			names[line] = name
			c.Feed([]byte(line), func(l []byte, copied bool) {
				n := names[string(l)]
				if copied {
					n = "c:" + n
				}
				got = append(got, n)
			})
		}
		return strings.Join(got, " ")
	}
	if got, want := feed(true), "c:p1 c:p2 c:p3 c:own open later"; got != want {
		t.Errorf("inside the copy: got %q, want %q", got, want)
	}
	if got, want := feed(false), "p1 p2 p3 own open later"; got != want {
		t.Errorf("outside the copy: got %q, want %q", got, want)
	}
	// Outside a copy, a first line that looks like a fork's head is not one.
	var c CodexForkCopy
	c.StartInside(false)
	var copied int
	for _, l := range []string{forkLine(0, "session_meta", childMeta), forkLine(1, "session_meta", parentMeta), forkLine(2, "event_msg", settingsP)} {
		c.Feed([]byte(l), func(_ []byte, cp bool) {
			if cp {
				copied++
			}
		})
	}
	if copied != 0 {
		t.Errorf("a read started at a copied fork head: want no copy, got %d copied lines", copied)
	}
}
