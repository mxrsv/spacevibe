package logs

import (
	"bytes"
	"errors"
	"io"

	"winch.spacevibe.dev/core/internal/textjs"
)

// The probe of a read that starts inside a Codex rollout reads little: the first two lines, then a timestamp prefix at a
// few offsets. These caps bound it; a probe that runs past one is a doubt, and a doubt is no copy.
const (
	probeChunkBytes  = 4 * 1024
	probeHeadBytes   = 1 << 20
	probeMaxSteps    = 4096
	probeBudgetBytes = 64 << 20
)

// StartInside tells c that the first line it is given is not the rollout's first line but the first line of a read
// that starts at a later offset. insideCopy is what CodexForkCopyCovers found for that offset. Without a copy no line is
// taken as copied, not even a session_meta that looks like a fork's head. Inside a copy the run is on and the lines are
// held as if a thread_settings_applied came just before: the next one makes them copied, and so do more than the held
// cap; the end of the burst makes them the rollout's own, as for the opening the fork sent with its own settings line.
// Call it before the first Feed.
func (c *CodexForkCopy) StartInside(insideCopy bool) {
	*c = CodexForkCopy{started: true, active: insideCopy, holding: insideCopy}
}

// CodexForkCopyCovers tells whether the first line a read from start on passes (the first line that begins after
// start, as TailReader drops the partial one) lies inside the parent's copy at the head of a forked Codex rollout. It
// reads the rollout's first two lines, which must be a session_meta with a non-empty forked_from_id and the parent's
// session_meta; then it bisects the bytes from that second line to the first line read, by the timestamp at the start
// of a line: a stretch whose ends are under CodexForkCopyGapMs apart, in order, holds no end of the burst, and a longer
// one is split until it is (no end there) or two lines are next to each other (the burst ends there). The cost follows
// how long the copy took to write, not how large it is.
//
// The bisection takes the writer's clock as never stepping back inside a stretch it does not open, and every line it
// skips as an object with a time, which is what one Codex write of a copy produces. Anything else it sees (a line
// without a readable time, a head that is not a fork's, a probe past its caps, a read error) is a doubt and answers
// false, so the lines are the rollout's own.
func CodexForkCopyCovers(r io.ReaderAt, size, start int64) bool {
	p := &copyProbe{r: r, size: size}
	first, ok := p.line(0, probeHeadBytes)
	if !ok || !bytes.Contains(first, sessionMetaType) {
		return false
	}
	parent, ok := stringAfter(first, forkedFromKey)
	if !ok || textjs.Trim(parent) == "" {
		return false
	}
	a, ok := p.next(0)
	if !ok {
		return false
	}
	second, ok := p.line(a, probeHeadBytes)
	if !ok || !bytes.Contains(second, sessionMetaType) {
		return false
	}
	if id, _ := stringAfter(second, idKey); id != parent {
		return false
	}
	ta, ok := lineTimestamp(second)
	if !ok {
		return false
	}
	b, ok := p.next(start)
	if !ok || b < a {
		return false
	}
	tb, ok := p.timeAt(b)
	if !ok {
		return false
	}
	return !p.burstEnds(a, ta, b, tb)
}

type copyProbe struct {
	r     io.ReaderAt
	size  int64
	steps int
	read  int64
}

// burstEnds tells whether the burst may end between the line starting at a and the one starting at b (a <= b), or
// whether the probe is in doubt.
func (p *copyProbe) burstEnds(a int64, ta float64, b int64, tb float64) bool {
	if tb >= ta && tb-ta < CodexForkCopyGapMs {
		return false
	}
	if p.steps++; p.steps > probeMaxSteps {
		return true
	}
	m, ok := p.next(a + (b-a)/2)
	if ok && m >= b {
		// The middle falls in the line that ends at b: split at that line's start instead.
		m, ok = p.prev(b)
	}
	if !ok {
		return true
	}
	if m <= a {
		return true // two lines next to each other, too far apart or out of order: the burst ends here
	}
	tm, ok := p.timeAt(m)
	if !ok {
		return true
	}
	return p.burstEnds(a, ta, m, tm) || p.burstEnds(m, tm, b, tb)
}

// readAt reads n bytes at off, or fewer at the end of the file, within the probe's byte budget.
func (p *copyProbe) readAt(off int64, n int) ([]byte, bool) {
	if off >= p.size {
		return nil, false
	}
	n = int(min(int64(n), p.size-off))
	if p.read += int64(n); p.read > probeBudgetBytes {
		return nil, false
	}
	buf := make([]byte, n)
	got, err := p.r.ReadAt(buf, off)
	if err != nil && !(errors.Is(err, io.EOF) && got == n) {
		return nil, false
	}
	return buf, true
}

// next is the start of the first line that begins after off; false at the end of the file or in doubt.
func (p *copyProbe) next(off int64) (int64, bool) {
	for pos := off; pos < p.size; pos += probeChunkBytes {
		chunk, ok := p.readAt(pos, probeChunkBytes)
		if !ok {
			return 0, false
		}
		if i := bytes.IndexByte(chunk, '\n'); i >= 0 {
			if start := pos + int64(i) + 1; start < p.size {
				return start, true
			}
			return 0, false
		}
	}
	return 0, false
}

// prev is the start of the line that ends just before the line starting at b.
func (p *copyProbe) prev(b int64) (int64, bool) {
	end := b - 1 // the newline that ends that line
	for end > 0 {
		from := max(0, end-probeChunkBytes)
		chunk, ok := p.readAt(from, int(end-from))
		if !ok {
			return 0, false
		}
		if i := bytes.LastIndexByte(chunk, '\n'); i >= 0 {
			return from + int64(i) + 1, true
		}
		end = from
	}
	return 0, true
}

// line is the line starting at off, without its newline, when it is at most limit bytes long.
func (p *copyProbe) line(off int64, limit int) ([]byte, bool) {
	var out []byte
	for pos := off; pos < p.size && len(out) <= limit; pos += probeChunkBytes {
		chunk, ok := p.readAt(pos, probeChunkBytes)
		if !ok {
			return nil, false
		}
		if i := bytes.IndexByte(chunk, '\n'); i >= 0 {
			return append(out, chunk[:i]...), true
		}
		out = append(out, chunk...)
	}
	return nil, false
}

// timeAt reads the time of the line starting at off from its first bytes, where a Codex rollout line keeps it.
func (p *copyProbe) timeAt(off int64) (float64, bool) {
	head, ok := p.readAt(off, probeChunkBytes)
	if !ok {
		return 0, false
	}
	if i := bytes.IndexByte(head, '\n'); i >= 0 {
		head = head[:i]
	}
	trimmed := bytes.TrimLeft(head, " \t\r")
	if len(trimmed) == 0 || trimmed[0] != '{' {
		return 0, false
	}
	return lineTimestamp(head)
}
