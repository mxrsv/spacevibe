package tracking

import (
	"os"
	"path/filepath"
	"slices"
	"strings"
	"testing"

	"spacevibe.dev/core/internal/cliregistry"
	"spacevibe.dev/core/internal/config"
	"spacevibe.dev/core/internal/coreerr"
	"spacevibe.dev/core/internal/fsx"
	"spacevibe.dev/core/internal/mutate"
	"spacevibe.dev/core/internal/roots"
)

// TestMain arms the real-home write guard: every test here writes only under t.TempDir() (S-R1).
func TestMain(m *testing.M) {
	fsx.InstallWriteGuard(config.Config{Test: true})
	os.Exit(m.Run())
}

// home is a throwaway home with the configuration folders of `found` (registry ids) and PATH set to `path`.
type home struct {
	root string
	cfg  config.Config
	r    roots.Roots
}

func newHome(t *testing.T, found ...cliregistry.ID) *home {
	t.Helper()
	root, err := filepath.EvalSymlinks(t.TempDir())
	if err != nil {
		t.Fatal(err)
	}
	h := &home{root: root}
	h.cfg = config.Config{Test: true, UserHome: root, ClaudeConfigDir: root + "/.claude", CodexHome: root + "/.codex", Home: root + "/.spacevibe"}
	h.resolve(t)
	for _, id := range found {
		h.install(t, id)
	}
	return h
}

func (h *home) resolve(t *testing.T) {
	t.Helper()
	r, err := roots.Resolve(h.cfg, t.TempDir())
	if err != nil {
		t.Fatal(err)
	}
	h.r = r
}

// install creates the agent's configuration folder.
func (h *home) install(t *testing.T, id cliregistry.ID) {
	t.Helper()
	svc := NewService(h.cfg, h.r)
	root, _, ok := svc.folders(id)
	if !ok {
		t.Fatalf("no folders for %s", id)
	}
	if err := os.MkdirAll(root, 0o755); err != nil {
		t.Fatal(err)
	}
}

func (h *home) uninstall(t *testing.T, id cliregistry.ID) {
	t.Helper()
	root, _, _ := NewService(h.cfg, h.r).folders(id)
	if err := os.RemoveAll(root); err != nil {
		t.Fatal(err)
	}
}

// service is a new service over the home: a new core process reads the same file.
func (h *home) service() *Service { return NewService(h.cfg, h.r) }

func state(t *testing.T, s *Service) State {
	t.Helper()
	st, err := s.State(t.Context())
	if err != nil {
		t.Fatalf("clis.state: %v", err)
	}
	return st
}

func status(err error) int {
	if e, ok := coreerr.As(err); ok {
		return e.Status
	}
	return 0
}

func ids(xs ...cliregistry.ID) []cliregistry.ID { return xs }

func agent(st State, id cliregistry.ID) Agent { return st.agent(id) }

// The first launch with no session log anywhere: found by folder, tracked by itself, and every tracked agent pinned in
// registry order (ND39's fallback, so a fresh install is not empty).
func TestFirstLaunchPinsTheFoundAgentsInRegistryOrder(t *testing.T) {
	h := newHome(t, cliregistry.Cursor, cliregistry.Claude, cliregistry.OpenCode)
	st := state(t, h.service())
	if want := ids(cliregistry.Claude, cliregistry.OpenCode, cliregistry.Cursor); !slices.Equal(st.Pinned, want) {
		t.Fatalf("pinned = %v, want %v", st.Pinned, want)
	}
	if st.MaxPinned != 5 || len(st.Agents) != len(cliregistry.All()) {
		t.Fatalf("maxPinned %d, %d agents", st.MaxPinned, len(st.Agents))
	}
	for i, cli := range cliregistry.All() {
		a := st.Agents[i]
		want := cli.ID == cliregistry.Claude || cli.ID == cliregistry.Cursor || cli.ID == cliregistry.OpenCode
		if a.ID != cli.ID || a.Found != want || a.Tracked != want || a.Pinned != want {
			t.Errorf("agent %d = %+v, want found, tracked and pinned %v", i, a, want)
		}
		if a.Skills == "" {
			t.Errorf("%s has no skills folder", a.ID)
		}
	}
	if got := agent(st, cliregistry.Codex).Skills; got != h.root+"/.codex/skills" {
		t.Errorf("codex skills = %q", got)
	}
	data, err := os.ReadFile(filepath.Join(h.r.Data, File))
	if err != nil {
		t.Fatalf("the first read did not store the first-launch order: %v", err)
	}
	if got, want := string(data), `{"version":1,"pinned":["claude","opencode","cursor"],"untracked":[]}`+"\n"; got != want {
		t.Fatalf("file = %q, want %q", got, want)
	}
	// An agent found after the first read is tracked by itself and never pinned by itself (ND32).
	h.install(t, cliregistry.Antigravity)
	again := state(t, h.service())
	if a := agent(again, cliregistry.Antigravity); !a.Found || !a.Tracked || a.Pinned || len(again.Pinned) != 3 {
		t.Fatalf("antigravity after the first read: %+v, pinned %v", a, again.Pinned)
	}
	m := mutate.NewService(h.r)
	if hist, err := m.History(t.Context()); err != nil || len(hist.Entries) != 0 {
		t.Fatalf("the first-launch order is not a journal entry: %v %v", hist.Entries, err)
	}
}

// writeLog puts a session log with one line where the usage scan looks for the agent's logs.
func (h *home) writeLog(t *testing.T, rel string, text string) {
	t.Helper()
	path := filepath.Join(h.root, rel)
	if err := os.MkdirAll(filepath.Dir(path), 0o755); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(path, []byte(text), 0o644); err != nil {
		t.Fatal(err)
	}
}

// ND39: the first launch pins only the agents with evidence of real use, a session log the usage scan would count. A
// folder or a command alone is no such evidence, nor is an empty log; the skills-only agents keep no countable log, so
// they are tracked and not pinned.
func TestFirstLaunchPinsOnlyTheAgentsWithSessionLogs(t *testing.T) {
	h := newHome(t, cliregistry.Claude, cliregistry.Codex, cliregistry.OpenCode, cliregistry.Cursor)
	h.writeLog(t, ".claude/projects/-p/s1.jsonl", "{}\n")
	h.writeLog(t, ".codex/sessions/2026/11/30/rollout-1.jsonl", "")
	st := state(t, h.service())
	if want := ids(cliregistry.Claude); !slices.Equal(st.Pinned, want) {
		t.Fatalf("pinned = %v, want %v", st.Pinned, want)
	}
	for _, id := range ids(cliregistry.Codex, cliregistry.OpenCode, cliregistry.Cursor) {
		if a := agent(st, id); !a.Found || !a.Tracked || a.Pinned {
			t.Errorf("%s = %+v, want found and tracked, not pinned", id, a)
		}
	}
	data, err := os.ReadFile(filepath.Join(h.r.Data, File))
	if err != nil || string(data) != `{"version":1,"pinned":["claude"],"untracked":[]}`+"\n" {
		t.Fatalf("stored %q, %v", data, err)
	}
	// Stored once: Codex's first session afterwards does not pin it by itself.
	h.writeLog(t, ".codex/sessions/2026/11/30/rollout-2.jsonl.zst", "x")
	if st := state(t, h.service()); !slices.Equal(st.Pinned, ids(cliregistry.Claude)) {
		t.Fatalf("after a Codex session: pinned %v", st.Pinned)
	}
}

// A compressed Codex rollout counts as evidence like a plain one, and Claude Code with no log stays unpinned.
func TestFirstLaunchCountsACompressedCodexLog(t *testing.T) {
	h := newHome(t, cliregistry.Claude, cliregistry.Codex)
	h.writeLog(t, ".codex/sessions/2026/11/03/rollout-1.jsonl.zst", "x")
	if st := state(t, h.service()); !slices.Equal(st.Pinned, ids(cliregistry.Codex)) {
		t.Fatalf("pinned = %v, want codex", st.Pinned)
	}
}

// An agents.json that exists is never rewritten by a read, whatever the logs say now.
func TestAnExistingListIsNotReseeded(t *testing.T) {
	h := newHome(t, cliregistry.Claude, cliregistry.Codex, cliregistry.Cursor)
	h.writeLog(t, ".claude/projects/-p/s1.jsonl", "{}\n")
	path := filepath.Join(h.r.Data, File)
	if err := os.MkdirAll(h.r.Data, 0o700); err != nil {
		t.Fatal(err)
	}
	text := `{"version":1,"pinned":["cursor","codex"],"untracked":[]}`
	if err := os.WriteFile(path, []byte(text), 0o600); err != nil {
		t.Fatal(err)
	}
	if st := state(t, h.service()); !slices.Equal(st.Pinned, ids(cliregistry.Cursor, cliregistry.Codex)) {
		t.Fatalf("pinned = %v", st.Pinned)
	}
	if got, _ := os.ReadFile(path); string(got) != text {
		t.Fatalf("file rewritten: %q", got)
	}
}

// Nothing found is not a first launch to store: an agent installed afterwards is still pinned by the default.
func TestFirstLaunchWithNoAgentStoresNothing(t *testing.T) {
	h := newHome(t)
	if st := state(t, h.service()); len(st.Pinned) != 0 {
		t.Fatalf("pinned = %v", st.Pinned)
	}
	if _, err := os.Stat(filepath.Join(h.r.Data, File)); !os.IsNotExist(err) {
		t.Fatalf("an empty first launch was stored: %v", err)
	}
	h.install(t, cliregistry.Codex)
	if st := state(t, h.service()); !slices.Equal(st.Pinned, ids(cliregistry.Codex)) {
		t.Fatalf("after installing Codex: pinned = %v", st.Pinned)
	}
}

// Under SPACEVIBE_TEST=1 a PATH folder inside HOME counts whichever way the two are spelled (/var or /private/var).
func TestSearchPathUnderTestComparesRealPaths(t *testing.T) {
	root := t.TempDir()
	real, err := filepath.EvalSymlinks(root)
	if err != nil {
		t.Fatal(err)
	}
	bin := filepath.Join(real, "bin")
	if err := os.MkdirAll(bin, 0o755); err != nil {
		t.Fatal(err)
	}
	link := filepath.Join(t.TempDir(), "home")
	if err := os.Symlink(real, link); err != nil {
		t.Fatal(err)
	}
	cfg := config.Config{Test: true, UserHome: link, Path: bin}
	if got := roots.SearchPath(cfg); !slices.Equal(got, []string{bin}) {
		t.Fatalf("HOME through a link: %v", got)
	}
	cfg.UserHome, cfg.Path = real, filepath.Join(link, "bin")
	if got := roots.SearchPath(cfg); !slices.Equal(got, []string{filepath.Join(link, "bin")}) {
		t.Fatalf("PATH through a link: %v", got)
	}
}

// MC-R3 acceptance: the folders of three agents and the binary of a fourth on a fake PATH give exactly those four.
func TestThreeFoldersAndABinaryFindFour(t *testing.T) {
	h := newHome(t, cliregistry.Claude, cliregistry.Codex, cliregistry.Cursor)
	bin := filepath.Join(h.root, "fake-path")
	if err := os.MkdirAll(bin, 0o755); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(filepath.Join(bin, "agy"), []byte("#!/bin/sh\nexit 1\n"), 0o755); err != nil {
		t.Fatal(err)
	}
	h.cfg.Path = bin
	found := []cliregistry.ID{}
	for _, a := range state(t, h.service()).Agents {
		if a.Found {
			found = append(found, a.ID)
		}
	}
	if want := ids(cliregistry.Claude, cliregistry.Codex, cliregistry.Cursor, cliregistry.Antigravity); !slices.Equal(found, want) {
		t.Fatalf("found = %v, want %v", found, want)
	}
}

// A file named as the command, with an execute bit, in a PATH folder inside HOME is found; outside HOME under
// SPACEVIBE_TEST=1, without the bit, or a folder of that name is not.
func TestFoundByBinaryOnPath(t *testing.T) {
	h := newHome(t)
	bin := filepath.Join(h.root, "bin")
	other := filepath.Join(h.root, "other")
	for _, dir := range []string{bin, other} {
		if err := os.MkdirAll(dir, 0o755); err != nil {
			t.Fatal(err)
		}
	}
	write := func(path string, mode os.FileMode) {
		if err := os.WriteFile(path, []byte("#!/bin/sh\n"), mode); err != nil {
			t.Fatal(err)
		}
	}
	write(filepath.Join(bin, "opencode"), 0o755)
	write(filepath.Join(bin, "codex"), 0o644)                          // no execute bit
	if err := os.Mkdir(filepath.Join(bin, "agy"), 0o755); err != nil { // a folder, not a file
		t.Fatal(err)
	}
	write(filepath.Join(other, "cursor-agent"), 0o755)
	outside := t.TempDir() // not inside HOME: ignored under SPACEVIBE_TEST=1
	write(filepath.Join(outside, "claude"), 0o755)
	h.cfg.Path = strings.Join([]string{"relative/bin", outside, bin, other}, string(os.PathListSeparator))
	st := state(t, h.service())
	found := []cliregistry.ID{}
	for _, a := range st.Agents {
		if a.Found {
			found = append(found, a.ID)
		}
	}
	if want := ids(cliregistry.OpenCode, cliregistry.Cursor); !slices.Equal(found, want) {
		t.Fatalf("found = %v, want %v", found, want)
	}
	// Without SPACEVIBE_TEST=1 a folder outside HOME counts.
	h.cfg.Test = false
	if !agent(state(t, h.service()), cliregistry.Claude).Found {
		t.Fatal("claude on PATH outside HOME not found without the test flag")
	}
}

func TestSearchPathKeepsAbsoluteFoldersOnceAndHomeOnlyUnderTest(t *testing.T) {
	cfg := config.Config{Test: true, UserHome: "/h", Path: "/h/bin::/h/bin/:rel:/usr/bin:/h2/bin:/h"}
	if got, want := roots.SearchPath(cfg), []string{"/h/bin", "/h"}; !slices.Equal(got, want) {
		t.Fatalf("test path = %v, want %v", got, want)
	}
	cfg.UserHome = ""
	if got := roots.SearchPath(cfg); len(got) != 0 {
		t.Fatalf("no HOME under test: %v", got)
	}
	cfg.Test = false
	if got, want := roots.SearchPath(cfg), []string{"/h/bin", "/usr/bin", "/h2/bin", "/h"}; !slices.Equal(got, want) {
		t.Fatalf("path = %v, want %v", got, want)
	}
}

// Tracked and pinned survive a new core process, and a newly found agent is tracked but not pinned by itself.
func TestChoicesSurviveARestartAndANewAgentIsNotPinnedByItself(t *testing.T) {
	h := newHome(t, cliregistry.Claude, cliregistry.Codex, cliregistry.OpenCode)
	s := h.service()
	if _, err := s.Pin(t.Context(), PinParams{CLI: cliregistry.Codex, Pinned: true}); status(err) != 409 {
		t.Fatalf("pin a pinned agent: %v", err)
	}
	if _, err := s.Track(t.Context(), TrackParams{CLI: cliregistry.OpenCode, Tracked: false}); err != nil {
		t.Fatal(err)
	}
	h.install(t, cliregistry.Cursor)
	st := state(t, h.service())
	if want := ids(cliregistry.Claude, cliregistry.Codex); !slices.Equal(st.Pinned, want) {
		t.Fatalf("pinned = %v, want %v", st.Pinned, want)
	}
	if a := agent(st, cliregistry.OpenCode); !a.Found || a.Tracked || a.Pinned {
		t.Fatalf("opencode = %+v, want found, not tracked", a)
	}
	if a := agent(st, cliregistry.Cursor); !a.Found || !a.Tracked || a.Pinned {
		t.Fatalf("cursor = %+v, want found and tracked, not pinned", a)
	}
	data, err := os.ReadFile(filepath.Join(h.r.Data, File))
	if err != nil {
		t.Fatal(err)
	}
	if got, want := string(data), `{"version":1,"pinned":["claude","codex"],"untracked":["opencode"]}`+"\n"; got != want {
		t.Fatalf("file = %q, want %q", got, want)
	}
}

// Pinning needs tracking, tracking needs the agent to be found, and turning tracking off for a pinned agent unpins it.
func TestPinNeedsTrackingAndTrackingNeedsFound(t *testing.T) {
	h := newHome(t, cliregistry.Claude, cliregistry.Codex)
	s := h.service()
	ctx := t.Context()
	if _, err := s.Track(ctx, TrackParams{CLI: cliregistry.Cursor, Tracked: true}); status(err) != 409 || !strings.Contains(err.Error(), "Cursor CLI is not found on this Mac") {
		t.Fatalf("track a missing agent: %v", err)
	}
	if _, err := s.Pin(ctx, PinParams{CLI: cliregistry.Cursor, Pinned: true}); status(err) != 409 || !strings.Contains(err.Error(), "not tracked") {
		t.Fatalf("pin a missing agent: %v", err)
	}
	if _, err := s.Track(ctx, TrackParams{CLI: cliregistry.Codex, Tracked: true}); status(err) != 409 {
		t.Fatalf("track a tracked agent: %v", err)
	}
	if _, err := s.Track(ctx, TrackParams{CLI: "gemini", Tracked: true}); status(err) != 400 {
		t.Fatalf("unknown id: %v", err)
	}
	res, err := s.Track(ctx, TrackParams{CLI: cliregistry.Codex, Tracked: false})
	if err != nil {
		t.Fatal(err)
	}
	if res.Entry.Label != "Stopped tracking Codex" {
		t.Fatalf("label = %q", res.Entry.Label)
	}
	st := state(t, s)
	if a := agent(st, cliregistry.Codex); a.Tracked || a.Pinned || !slices.Equal(st.Pinned, ids(cliregistry.Claude)) {
		t.Fatalf("after untrack: codex %+v, pinned %v", a, st.Pinned)
	}
	if _, err := s.Pin(ctx, PinParams{CLI: cliregistry.Codex, Pinned: true}); status(err) != 409 {
		t.Fatalf("pin an untracked agent: %v", err)
	}
	if _, err := s.Track(ctx, TrackParams{CLI: cliregistry.Codex, Tracked: true}); err != nil {
		t.Fatal(err)
	}
	if st := state(t, s); slices.Contains(st.Pinned, cliregistry.Codex) {
		t.Fatal("tracking again pinned it by itself")
	}
	res, err = s.Pin(ctx, PinParams{CLI: cliregistry.Codex, Pinned: true})
	if err != nil || res.Entry.Label != "Pinned Codex" {
		t.Fatalf("pin: %v %q", err, res.Entry.Label)
	}
	if st := state(t, s); !slices.Equal(st.Pinned, ids(cliregistry.Claude, cliregistry.Codex)) {
		t.Fatalf("pinned = %v", st.Pinned)
	}
	if _, err := s.Pin(ctx, PinParams{CLI: cliregistry.Claude, Pinned: false}); err != nil {
		t.Fatal(err)
	}
	if _, err := s.Pin(ctx, PinParams{CLI: cliregistry.Claude, Pinned: false}); status(err) != 409 {
		t.Fatalf("unpin an unpinned agent: %v", err)
	}
}

// A pin past the limit is refused without a replacement and takes the replaced agent's place with one.
func TestASixthPinNeedsAReplacement(t *testing.T) {
	h := newHome(t, cliregistry.Claude, cliregistry.Codex, cliregistry.OpenCode, cliregistry.Cursor)
	s := h.service()
	s.max = 3 // the registry holds five agents: a lower limit stands in for a sixth
	ctx := t.Context()
	st := state(t, s)
	if want := ids(cliregistry.Claude, cliregistry.Codex, cliregistry.OpenCode); !slices.Equal(st.Pinned, want) {
		t.Fatalf("pinned = %v, want %v", st.Pinned, want)
	}
	_, err := s.Pin(ctx, PinParams{CLI: cliregistry.Cursor, Pinned: true})
	if status(err) != 409 || err.Error() != "Three agents are pinned already. Choose the one Cursor CLI replaces." {
		t.Fatalf("pin past the limit: %v", err)
	}
	notPinned := cliregistry.Antigravity
	if _, err := s.Pin(ctx, PinParams{CLI: cliregistry.Cursor, Pinned: true, Replaces: &notPinned}); status(err) != 409 {
		t.Fatalf("replace an agent that is not pinned: %v", err)
	}
	unknown := cliregistry.ID("gemini")
	if _, err := s.Pin(ctx, PinParams{CLI: cliregistry.Cursor, Pinned: true, Replaces: &unknown}); status(err) != 400 {
		t.Fatalf("replace an unknown agent: %v", err)
	}
	codex := cliregistry.Codex
	if _, err := s.Pin(ctx, PinParams{CLI: cliregistry.Cursor, Pinned: false, Replaces: &codex}); status(err) != 400 {
		t.Fatalf("replaces on an unpin: %v", err)
	}
	res, err := s.Pin(ctx, PinParams{CLI: cliregistry.Cursor, Pinned: true, Replaces: &codex})
	if err != nil || res.Entry.Label != "Pinned Cursor CLI in place of Codex" {
		t.Fatalf("pin with replaces: %v %q", err, res.Entry.Label)
	}
	if st := state(t, s); !slices.Equal(st.Pinned, ids(cliregistry.Claude, cliregistry.Cursor, cliregistry.OpenCode)) {
		t.Fatalf("pinned = %v", st.Pinned)
	}
}

func TestReorderTakesThePinnedAgentsOnce(t *testing.T) {
	h := newHome(t, cliregistry.Claude, cliregistry.Codex, cliregistry.OpenCode)
	s := h.service()
	ctx := t.Context()
	for _, bad := range [][]cliregistry.ID{
		ids(cliregistry.Codex, cliregistry.Claude),
		ids(cliregistry.Codex, cliregistry.Claude, cliregistry.Claude),
		ids(cliregistry.Codex, cliregistry.Claude, cliregistry.Cursor),
		ids(cliregistry.Claude, cliregistry.Codex, cliregistry.OpenCode),
	} {
		if _, err := s.Reorder(ctx, ReorderParams{Pinned: bad}); status(err) != 409 {
			t.Fatalf("reorder %v: %v", bad, err)
		}
	}
	if _, err := s.Reorder(ctx, ReorderParams{Pinned: ids("gemini")}); status(err) != 400 {
		t.Fatalf("unknown id: %v", err)
	}
	want := ids(cliregistry.OpenCode, cliregistry.Claude, cliregistry.Codex)
	if _, err := s.Reorder(ctx, ReorderParams{Pinned: want}); err != nil {
		t.Fatal(err)
	}
	if st := state(t, h.service()); !slices.Equal(st.Pinned, want) {
		t.Fatalf("pinned = %v, want %v", st.Pinned, want)
	}
}

// An agent pinned and then no longer found leaves the order; the next write stores the order without it, so it never
// comes back as a sixth.
func TestAnAgentThatIsGoneLosesItsPlaceAtTheNextWrite(t *testing.T) {
	h := newHome(t, cliregistry.Claude, cliregistry.Codex)
	s := h.service()
	ctx := t.Context()
	if _, err := s.Reorder(ctx, ReorderParams{Pinned: ids(cliregistry.Codex, cliregistry.Claude)}); err != nil {
		t.Fatal(err)
	}
	h.uninstall(t, cliregistry.Codex)
	st := state(t, s)
	if a := agent(st, cliregistry.Codex); a.Found || a.Tracked || a.Pinned || !slices.Equal(st.Pinned, ids(cliregistry.Claude)) {
		t.Fatalf("codex gone: %+v, pinned %v", a, st.Pinned)
	}
	h.install(t, cliregistry.Codex)
	if st := state(t, s); !slices.Equal(st.Pinned, ids(cliregistry.Codex, cliregistry.Claude)) {
		t.Fatalf("back with no write between: pinned %v", st.Pinned)
	}
	h.uninstall(t, cliregistry.Codex)
	h.install(t, cliregistry.OpenCode)
	if _, err := s.Pin(ctx, PinParams{CLI: cliregistry.OpenCode, Pinned: true}); err != nil {
		t.Fatal(err)
	}
	h.install(t, cliregistry.Codex)
	if st := state(t, s); !slices.Equal(st.Pinned, ids(cliregistry.Claude, cliregistry.OpenCode)) {
		t.Fatalf("after a write while gone: pinned %v", st.Pinned)
	}
}

// Each write is one journal entry: Undo restores the file byte for byte, newest first.
func TestUndoRestoresTheList(t *testing.T) {
	h := newHome(t, cliregistry.Claude, cliregistry.Codex)
	s := h.service()
	ctx := t.Context()
	first, err := s.Pin(ctx, PinParams{CLI: cliregistry.Codex, Pinned: false})
	if err != nil {
		t.Fatal(err)
	}
	path := filepath.Join(h.r.Data, File)
	before, err := os.ReadFile(path)
	if err != nil {
		t.Fatal(err)
	}
	second, err := s.Track(ctx, TrackParams{CLI: cliregistry.Claude, Tracked: false})
	if err != nil {
		t.Fatal(err)
	}
	m := mutate.NewService(h.r)
	if _, err := m.Undo(ctx, mutate.IDParams{ID: second.Entry.ID}); err != nil {
		t.Fatalf("undo: %v", err)
	}
	after, err := os.ReadFile(path)
	if err != nil {
		t.Fatal(err)
	}
	if string(after) != string(before) {
		t.Fatalf("after undo %q, want %q", after, before)
	}
	if _, err := m.Undo(ctx, mutate.IDParams{ID: first.Entry.ID}); err != nil {
		t.Fatalf("undo the first: %v", err)
	}
	if _, err := os.Stat(path); !os.IsNotExist(err) {
		t.Fatalf("undoing the first write leaves no file: %v", err)
	}
	if st := state(t, s); !slices.Equal(st.Pinned, ids(cliregistry.Claude, cliregistry.Codex)) {
		t.Fatalf("pinned = %v", st.Pinned)
	}
}

// A file that is not the list is refused on read and on write, never read as empty; a link is left alone; an id the
// registry no longer holds is kept and ignored.
func TestAFileThatIsNotTheListIsRefused(t *testing.T) {
	h := newHome(t, cliregistry.Claude, cliregistry.Codex)
	s := h.service()
	ctx := t.Context()
	path := filepath.Join(h.r.Data, File)
	if err := os.MkdirAll(h.r.Data, 0o700); err != nil {
		t.Fatal(err)
	}
	for _, text := range []string{
		"{",
		`{"version":2,"pinned":null,"untracked":[]}`,
		`{"version":1,"pinned":null}`,
		`{"version":1,"pinned":null,"untracked":[],"extra":1}`,
		`{"version":1,"pinned":["Claude"],"untracked":[]}`,
		`{"version":1,"pinned":[],"untracked":[]} {}`,
	} {
		if err := os.WriteFile(path, []byte(text), 0o600); err != nil {
			t.Fatal(err)
		}
		if _, err := s.State(ctx); status(err) != 409 || strings.Contains(err.Error(), "Claude\"") {
			t.Fatalf("read %q: %v", text, err)
		}
		if _, err := s.Pin(ctx, PinParams{CLI: cliregistry.Codex, Pinned: false}); status(err) != 409 {
			t.Fatalf("write over %q: %v", text, err)
		}
		if got, _ := os.ReadFile(path); string(got) != text {
			t.Fatalf("file changed: %q", got)
		}
	}
	if err := os.WriteFile(path, []byte(`{"version":1,"pinned":["gemini","codex"],"untracked":["copilot"]}`), 0o600); err != nil {
		t.Fatal(err)
	}
	if st := state(t, s); !slices.Equal(st.Pinned, ids(cliregistry.Codex)) {
		t.Fatalf("pinned = %v", st.Pinned)
	}
	if _, err := s.Pin(ctx, PinParams{CLI: cliregistry.Claude, Pinned: true}); err != nil {
		t.Fatal(err)
	}
	if got, _ := os.ReadFile(path); string(got) != `{"version":1,"pinned":["codex","claude"],"untracked":["copilot"]}`+"\n" {
		t.Fatalf("file = %q", got)
	}
	if err := os.Remove(path); err != nil {
		t.Fatal(err)
	}
	if err := os.Symlink(filepath.Join(h.root, "elsewhere.json"), path); err != nil {
		t.Fatal(err)
	}
	if _, err := s.State(ctx); status(err) != 409 || !strings.Contains(err.Error(), "is a link") {
		t.Fatalf("read a link: %v", err)
	}
	if _, err := s.Pin(ctx, PinParams{CLI: cliregistry.Codex, Pinned: false}); status(err) != 409 {
		t.Fatalf("write a link: %v", err)
	}
}
