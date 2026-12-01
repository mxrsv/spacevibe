package logs

import (
	"bytes"

	"spacevibe.dev/core/internal/textjs"
)

// CodexForkCopyGapMs ends the copied run of a forked Codex rollout. A fork copies the parent's whole rollout into the
// child's file in one append, token_count rows included (openai/codex, ForkPersistence::Copied in
// core/src/session/mod.rs), and the writer stamps each line as it writes it, so the copy is a burst of lines a few ms
// apart. The child's own first turn waits at least one model round trip before its answer and token_count are written,
// which takes longer than this.
const CodexForkCopyGapMs = 100

var (
	sessionMetaType = []byte(`"type":"session_meta"`)
	forkedFromKey   = []byte(`"forked_from_id":"`)
	timestampKey    = []byte(`"timestamp":"`)
)

// CodexForkCopy tells, line by line from the first line of a Codex rollout, which lines a fork copied from its parent.
// The zero value is ready. Only the first line it is given can open a copy, and only when that line is a session_meta
// with a non-empty forked_from_id: a read that starts inside the file (a tail window) never sees the child's own
// session_meta first, so it treats nothing as copied, as before forks were recognised.
//
// The copied run starts at the line after the child's session_meta, whose gap is not measured because the copy may be
// written a while after the session_meta. It ends at the first line written CodexForkCopyGapMs or more after the line
// before it, at a line whose time is earlier than the one before, and at a line without a readable time. The run is
// only ever cut short, so a doubt counts a line as the child's own rather than dropping it.
type CodexForkCopy struct {
	started bool
	active  bool
	prevAt  float64
	prevSet bool
}

// Copied reports whether line belongs to the parent's copy. Call it once per line, in order.
func (c *CodexForkCopy) Copied(line []byte) bool {
	if !c.started {
		c.started = true
		c.active = bytes.Contains(line, sessionMetaType) && hasForkedFrom(line)
		return false
	}
	if !c.active {
		return false
	}
	at, ok := lineTimestamp(line)
	if !ok || (c.prevSet && (at < c.prevAt || at-c.prevAt >= CodexForkCopyGapMs)) {
		c.active = false
		return false
	}
	c.prevAt, c.prevSet = at, true
	return true
}

// hasForkedFrom: the line names a non-empty forked_from_id string.
func hasForkedFrom(line []byte) bool {
	value, ok := stringAfter(line, forkedFromKey)
	return ok && textjs.Trim(value) != ""
}

// lineTimestamp reads the first "timestamp" of a line without parsing the rest of it.
func lineTimestamp(line []byte) (float64, bool) {
	text, ok := stringAfter(line, timestampKey)
	if !ok {
		return 0, false
	}
	return textjs.ParseTimestamp(text)
}

// stringAfter is the text from the end of key to the next quote. Fine for ids and timestamps, which hold no escapes.
func stringAfter(line, key []byte) (string, bool) {
	start := bytes.Index(line, key)
	if start < 0 {
		return "", false
	}
	rest := line[start+len(key):]
	end := bytes.IndexByte(rest, '"')
	if end < 0 {
		return "", false
	}
	return string(rest[:end]), true
}
