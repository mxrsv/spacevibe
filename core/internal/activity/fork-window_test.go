package activity

import (
	"os"
	"path/filepath"
	"strings"
	"testing"
)

// A fork larger than the read window: the tail read starts inside the parent's copy, and the parent's prompt, edit and
// failed command in that window are still the parent's. The fork's own turn after the burst is its own. Plain and
// compressed logs alike.
func TestCodexForkLargerThanWindow(t *testing.T) {
	at := func(ms float64) string { return activityIso(activityNowMs + ms) }
	line := func(ms float64, kind string, payload obj) string {
		return activityJSON(obj{"timestamp": at(ms), "type": kind, "payload": payload})
	}
	item := func(ms float64, it obj) string {
		return line(ms, "event_msg", obj{"type": "item_completed", "item": it})
	}
	filler := strings.Repeat("x", 400)
	rows := []string{
		line(0, "session_meta", obj{"id": "child", "forked_from_id": "parent", "cwd": "/tmp/p"}),
		line(1, "session_meta", obj{"id": "parent", "cwd": "/tmp/p"}),
	}
	// 600 copied lines 1 ms apart: a 600 ms burst of about 300 KiB, its prompt, edit and failure near the end.
	for i := 0; i < 600; i++ {
		ms := float64(2 + i)
		switch i {
		case 560:
			rows = append(rows, line(ms, "event_msg", obj{"type": "user_message", "message": "parent asks to refactor"}))
		case 570:
			rows = append(rows, item(ms, obj{"type": "FileChange", "id": "e1", "status": "completed", "changes": obj{"/tmp/p/a.go": obj{}}}))
		case 580:
			rows = append(rows, item(ms, obj{"type": "CommandExecution", "id": "c1", "command": "go test ./...", "exit_code": 1, "aggregated_output": "FAIL"}))
		case 590:
			rows = append(rows, line(ms, "event_msg", obj{"type": "task_complete"}))
		default:
			rows = append(rows, line(ms, "response_item", obj{"type": "message", "role": "assistant", "content": []any{obj{"text": filler}}}))
		}
	}
	rows = append(rows,
		line(602, "event_msg", obj{"type": "thread_settings_applied"}),
		line(1_500, "event_msg", obj{"type": "task_started"}),
		line(1_500, "turn_context", obj{"model": "gpt-5.5", "cwd": "/tmp/p"}),
		line(1_501, "event_msg", obj{"type": "user_message", "message": "child asks for tests"}),
	)
	text := []byte(strings.Join(rows, "\n") + "\n")
	const window = 32 * 1024
	dir := t.TempDir()
	plain := filepath.Join(dir, "rollout-child.jsonl")
	compressed := filepath.Join(dir, "rollout-child-old.jsonl.zst")
	if err := os.WriteFile(plain, text, 0o644); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(compressed, rawZstd(text), 0o644); err != nil {
		t.Fatal(err)
	}
	for _, path := range []string{plain, compressed} {
		entry, _ := NewEngine().advance(logFile{path: path, cli: CLICodex}, window, activityNowMs+10_000)
		if entry == nil || !entry.truncated {
			t.Fatalf("%s: want a truncated read, got %+v", filepath.Base(path), entry)
		}
		st := entry.state
		if st.firstPrompt != "child asks for tests" || st.status != "busy" || len(st.edits) != 0 || len(st.failures) != 0 {
			t.Errorf("%s: want the fork's own prompt and turn and none of the parent's edits or failures, got prompt %q, status %q, %d edits, %d failures",
				filepath.Base(path), st.firstPrompt, st.status, len(st.edits), len(st.failures))
		}
	}
	// Without the copy (the same lines in a rollout that is not a fork) the window is all its own.
	notFork := []byte(strings.Replace(string(text), `"forked_from_id":"parent",`, "", 1))
	if err := os.WriteFile(plain, notFork, 0o644); err != nil {
		t.Fatal(err)
	}
	entry, _ := NewEngine().advance(logFile{path: plain, cli: CLICodex}, window, activityNowMs+10_000)
	if st := entry.state; st.firstPrompt != "parent asks to refactor" || len(st.edits) != 1 || len(st.failures) != 1 {
		t.Errorf("not a fork: want the window's prompt, edit and failure, got %q, %d edits, %d failures", st.firstPrompt, len(st.edits), len(st.failures))
	}
}

// rawZstd is content as a zstd frame of raw blocks (RFC 8878 section 3.1.1.2), so a test needs no compressor.
func rawZstd(content []byte) []byte {
	const blockMax = 128 * 1024
	out := []byte{0x28, 0xB5, 0x2F, 0xFD, 0x00, 0x48}
	for offset := 0; ; {
		end := min(len(content), offset+blockMax)
		header := uint32(end-offset) << 3
		if end == len(content) {
			header |= 1
		}
		out = append(out, byte(header), byte(header>>8), byte(header>>16))
		out = append(out, content[offset:end]...)
		if offset = end; offset >= len(content) {
			return out
		}
	}
}
