// Package tracking says, for every agent in the registry, whether it is found on this Mac, tracked and pinned
// (docs/specs/2026-11-19-multi-cli.md, MC-R3 and MC-R18; ND20 and ND32 of the redesign ledger), and keeps the person's
// choices across launches.
//
//   - Found: the agent's configuration folder exists, or a file named as its command is in a folder of PATH (MC8).
//     Nothing is run (S-R4). Under SPACEVIBE_TEST=1 only PATH folders inside HOME are looked in, so a test sees the
//     binaries it planted and never the machine's.
//   - Tracked: found, and not turned off by the person. A found agent is tracked by itself (MC9).
//   - Pinned: tracked, and in the pinned order, at most MaxPinned. An agent is never pinned by itself, with one
//     exception: the first read that finds no agents.json and at least one tracked agent pins the tracked agents in
//     registry order, up to MaxPinned, and stores that order at once, so the pages have agents on the first launch and
//     an agent found later is not pinned by itself. Before any agent is found nothing is stored.
//
// The choices live in <data>/agents.json. Every change is one journaled file edit, so journal.undo restores the file
// as it was. The first-launch order is stored by clis.state outside the journal, as loadout.rows stores first-seen.json
// (best effort: a data folder that cannot be written leaves the order worked out again on each read). A write stores
// the pinned order as it stands at that moment, so an agent that is pinned but no longer found loses its place at the
// next change and can never make a sixth pin.
package tracking

import (
	"bytes"
	"context"
	"encoding/json"
	"errors"
	"io/fs"
	"os"
	"path/filepath"
	"slices"
	"strconv"
	"strings"
	"syscall"

	"spacevibe.dev/core/internal/cliregistry"
	"spacevibe.dev/core/internal/config"
	"spacevibe.dev/core/internal/coreerr"
	"spacevibe.dev/core/internal/fsx"
	"spacevibe.dev/core/internal/mutate"
	"spacevibe.dev/core/internal/roots"
)

const (
	// File is the choices file inside the data folder.
	File = "agents.json"
	// MaxPinned is how many agents can be pinned (ND20).
	MaxPinned = 5
	version   = 1
	// maxFileBytes caps the read: a handful of short ids.
	maxFileBytes = 1 << 20
)

// Refusals. None quotes the file.
const (
	unreadableSuffix = " could not be read as SpaceVibe's list of tracked and pinned agents, so nothing was changed."
	unreadableOnRead = " could not be read as SpaceVibe's list of tracked and pinned agents."
	linkSuffix       = " is a link, so SpaceVibe left it alone."
	unknownAgent     = "SpaceVibe does not know that agent."
	reorderMismatch  = "The new order must name each pinned agent once, so nothing was reordered."
)

// store is the file: {"version":1,"pinned":[ids in order],"untracked":[ids]}. Pinned is null until the first change.
type store struct {
	Version   int              `json:"version"`
	Pinned    []cliregistry.ID `json:"pinned"`
	Untracked []cliregistry.ID `json:"untracked"`
}

// Agent is one agent's state in clis.state.
type Agent struct {
	ID cliregistry.ID `json:"id"`
	// Found: its configuration folder exists, or its command is on PATH.
	Found bool `json:"found"`
	// Tracked: found and not turned off.
	Tracked bool `json:"tracked"`
	// Pinned: tracked and in the pinned order.
	Pinned bool `json:"pinned"`
	// Skills is the agent's own global skills folder, where a copy for it goes; whether it exists is not checked.
	Skills string `json:"skills"`
}

// State is the result of clis.state: every agent in registry order, and the pinned ones in their order.
type State struct {
	Agents []Agent          `json:"agents"`
	Pinned []cliregistry.ID `json:"pinned"`
	// MaxPinned is how many can be pinned.
	MaxPinned int `json:"maxPinned"`
}

// TrackParams is the params of clis.track.
type TrackParams struct {
	CLI     cliregistry.ID `json:"cli"`
	Tracked bool           `json:"tracked"`
}

// PinParams is the params of clis.pin. Replaces names the pinned agent a sixth takes the place of; it is required
// when MaxPinned are pinned already, and the new one takes its place in the order.
type PinParams struct {
	CLI      cliregistry.ID  `json:"cli"`
	Pinned   bool            `json:"pinned"`
	Replaces *cliregistry.ID `json:"replaces,omitempty"`
}

// ReorderParams is the params of clis.reorder: every pinned agent once, in the new order.
type ReorderParams struct {
	Pinned []cliregistry.ID `json:"pinned"`
}

// Service holds clis.state, clis.track, clis.pin and clis.reorder.
type Service struct {
	roots roots.Roots
	// path are the folders of PATH that are looked in for an agent's command.
	path []string
	// max is MaxPinned. The registry holds five agents, so only a test that lowers it can reach a sixth pin.
	max int
}

// NewService returns a service over the roots and PATH of cfg.
func NewService(cfg config.Config, r roots.Roots) *Service {
	return &Service{roots: r, path: searchPath(cfg), max: MaxPinned}
}

// searchPath is the absolute folders of cfg.Path, in order and once each. Under SPACEVIBE_TEST=1 only those inside
// HOME are kept, and none when HOME is unset.
func searchPath(cfg config.Config) []string {
	var out []string
	for _, dir := range strings.Split(cfg.Path, string(os.PathListSeparator)) {
		if dir == "" || !filepath.IsAbs(dir) {
			continue
		}
		dir = filepath.Clean(dir)
		// Compared through real paths: /var and /private/var name one folder on macOS.
		if cfg.Test && (cfg.UserHome == "" || !inside(realPath(cfg.UserHome), realPath(dir))) {
			continue
		}
		if !slices.Contains(out, dir) {
			out = append(out, dir)
		}
	}
	return out
}

// realPath is path with its links resolved, or path cleaned when it cannot be resolved (a folder that does not exist).
func realPath(path string) string {
	if real, err := filepath.EvalSymlinks(path); err == nil {
		return real
	}
	return filepath.Clean(path)
}

func inside(parent, path string) bool {
	return path == parent || strings.HasPrefix(path, parent+string(filepath.Separator))
}

func (s *Service) file() string { return filepath.Join(s.roots.Data, File) }

// folders are an agent's configuration folder and its own skills folder; false for an id the roots do not know.
func (s *Service) folders(id cliregistry.ID) (root, skills string, ok bool) {
	switch id {
	case cliregistry.Claude:
		return s.roots.Claude.Root, s.roots.Claude.Skills, true
	case cliregistry.Codex:
		return s.roots.Codex.Root, s.roots.Codex.Skills, true
	}
	if agent, ok := s.roots.SkillsAgent(id); ok {
		return agent.Root, agent.Skills, true
	}
	return "", "", false
}

// found is MC8: the folder is a folder, or the command is a file with an execute bit in a PATH folder. Links are
// followed, as a shell follows them; nothing is opened or run.
func (s *Service) found(cli cliregistry.CLI) bool {
	if root, _, ok := s.folders(cli.ID); ok {
		if info, err := os.Stat(root); err == nil && info.IsDir() {
			return true
		}
	}
	if cli.Binary == "" {
		return false
	}
	for _, dir := range s.path {
		info, err := os.Stat(filepath.Join(dir, cli.Binary))
		if err == nil && info.Mode().IsRegular() && info.Mode().Perm()&0o111 != 0 {
			return true
		}
	}
	return false
}

// State is clis.state. A missing file is the first launch: nothing turned off, the default pins, which are stored once
// (seed). A file that cannot be read as the list is a 409, never read as empty.
func (s *Service) State(ctx context.Context) (State, error) {
	if err := ctx.Err(); err != nil {
		return State{}, err
	}
	stored, missing, err := read(s.file())
	if err != nil {
		return State{}, err
	}
	state := s.resolve(stored)
	// Nothing found yet is not a choice: the default is worked out again until an agent can be pinned.
	if missing && len(state.Pinned) > 0 {
		s.seed(ctx, state)
	}
	return state, nil
}

// seed stores the first-launch pins under the write lock, unless a file appeared meanwhile (another read seeded it, or a
// write made it). Best effort and outside the journal: a failure leaves the file missing and the next read tries again.
func (s *Service) seed(ctx context.Context, state State) {
	path := s.file()
	text, err := encode(store{Version: version, Pinned: state.Pinned, Untracked: []cliregistry.ID{}})
	if err != nil {
		return
	}
	// The bare write lock, not mutate's: a read takes no part in a write's own steps (mutate.begin's Clean recovery).
	_ = fsx.WithWriteLockContext(ctx, s.roots.Data, func() error {
		if _, err := os.Lstat(path); !errors.Is(err, fs.ErrNotExist) {
			return nil
		}
		if err := os.MkdirAll(s.roots.Data, 0o700); err != nil {
			return err
		}
		return fsx.AtomicWrite(path, []byte(text), 0o600, fsx.AtomicWriteOptions{Validate: func(b []byte) error {
			return validText(path)(string(b))
		}})
	})
}

// resolve applies the rules to the stored choices and what is found now.
func (s *Service) resolve(stored store) State {
	registry := cliregistry.All()
	tracked := map[cliregistry.ID]bool{}
	agents := make([]Agent, 0, len(registry))
	for _, cli := range registry {
		_, skills, _ := s.folders(cli.ID)
		found := s.found(cli)
		on := found && !slices.Contains(stored.Untracked, cli.ID)
		tracked[cli.ID] = on
		agents = append(agents, Agent{ID: cli.ID, Found: found, Tracked: on, Skills: skills})
	}
	pinned := []cliregistry.ID{}
	if stored.Pinned == nil {
		for _, cli := range registry {
			if tracked[cli.ID] && len(pinned) < s.max {
				pinned = append(pinned, cli.ID)
			}
		}
	} else {
		for _, id := range stored.Pinned {
			if tracked[id] && !slices.Contains(pinned, id) && len(pinned) < s.max {
				pinned = append(pinned, id)
			}
		}
	}
	for i := range agents {
		agents[i].Pinned = slices.Contains(pinned, agents[i].ID)
	}
	return State{Agents: agents, Pinned: pinned, MaxPinned: s.max}
}

// Track is clis.track. Turning tracking off for a pinned agent unpins it too (ND20: the shell asks before it sends).
func (s *Service) Track(ctx context.Context, p TrackParams) (mutate.EntryResult, error) {
	cli, err := lookup(p.CLI)
	if err != nil {
		return mutate.EntryResult{}, err
	}
	label := "Tracked " + cli.Name
	if !p.Tracked {
		label = "Stopped tracking " + cli.Name
	}
	return s.edit(ctx, label, func(state State, next *store) error {
		agent := state.agent(cli.ID)
		if p.Tracked {
			if !agent.Found {
				return conflict(cli.Name + " is not found on this Mac, so it cannot be tracked.")
			}
			if agent.Tracked {
				return conflict(cli.Name + " is tracked already.")
			}
			next.Untracked = without(next.Untracked, cli.ID)
			return nil
		}
		if !agent.Tracked {
			return conflict(cli.Name + " is not tracked.")
		}
		next.Untracked = append(next.Untracked, cli.ID)
		next.Pinned = without(next.Pinned, cli.ID)
		return nil
	})
}

// Pin is clis.pin. A pin needs tracking; a sixth needs Replaces, so a pin never pushes one out silently (ND20).
func (s *Service) Pin(ctx context.Context, p PinParams) (mutate.EntryResult, error) {
	cli, err := lookup(p.CLI)
	if err != nil {
		return mutate.EntryResult{}, err
	}
	var replaced cliregistry.CLI
	if p.Replaces != nil {
		if !p.Pinned {
			return mutate.EntryResult{}, coreerr.New("Only a pin can replace another agent.")
		}
		if replaced, err = lookup(*p.Replaces); err != nil {
			return mutate.EntryResult{}, err
		}
	}
	label := "Pinned " + cli.Name
	switch {
	case !p.Pinned:
		label = "Unpinned " + cli.Name
	case p.Replaces != nil:
		label = "Pinned " + cli.Name + " in place of " + replaced.Name
	}
	return s.edit(ctx, label, func(state State, next *store) error {
		agent := state.agent(cli.ID)
		if !p.Pinned {
			if !agent.Pinned {
				return conflict(cli.Name + " is not pinned.")
			}
			next.Pinned = without(next.Pinned, cli.ID)
			return nil
		}
		if !agent.Tracked {
			return conflict(cli.Name + " is not tracked, so it cannot be pinned.")
		}
		if agent.Pinned {
			return conflict(cli.Name + " is pinned already.")
		}
		if p.Replaces != nil {
			at := slices.Index(next.Pinned, replaced.ID)
			if at < 0 {
				return conflict(replaced.Name + " is not pinned, so " + cli.Name + " cannot take its place.")
			}
			next.Pinned[at] = cli.ID
			return nil
		}
		if len(next.Pinned) >= s.max {
			return conflict(pinnedCount(s.max) + " are pinned already. Choose the one " + cli.Name + " replaces.")
		}
		next.Pinned = append(next.Pinned, cli.ID)
		return nil
	})
}

// Reorder is clis.reorder: the same pinned agents in a new order.
func (s *Service) Reorder(ctx context.Context, p ReorderParams) (mutate.EntryResult, error) {
	for _, id := range p.Pinned {
		if _, err := lookup(id); err != nil {
			return mutate.EntryResult{}, err
		}
	}
	return s.edit(ctx, "Reordered the pinned agents", func(state State, next *store) error {
		sorted, current := slices.Clone(p.Pinned), slices.Clone(state.Pinned)
		slices.Sort(sorted)
		slices.Sort(current)
		same := slices.Equal(sorted, current) && len(slices.Compact(sorted)) == len(current)
		if !same {
			return conflict(reorderMismatch)
		}
		if slices.Equal(p.Pinned, state.Pinned) {
			return conflict("The pinned agents are in that order already.")
		}
		next.Pinned = slices.Clone(p.Pinned)
		return nil
	})
}

// edit is one journaled write of the file under the write lock. change sees the state as it stands now and edits the
// next file, which starts with the pinned order as it stands now (never null) and the stored untracked list.
func (s *Service) edit(ctx context.Context, label string, change func(State, *store) error) (mutate.EntryResult, error) {
	if err := ctx.Err(); err != nil {
		return mutate.EntryResult{}, err
	}
	path := s.file()
	var entry *mutate.Entry
	err := mutate.WithLockContext(ctx, s.roots, func(tx *mutate.Tx) error {
		if err := ctx.Err(); err != nil {
			return err
		}
		if info, err := os.Lstat(path); err == nil && info.Mode()&fs.ModeSymlink != 0 {
			return conflict(path + linkSuffix)
		}
		var err error
		entry, err = tx.Edit(path, label, validText(path), func(current *string) (*string, error) {
			stored := store{Version: version, Untracked: []cliregistry.ID{}}
			if current != nil {
				parsed, err := parse([]byte(*current))
				if err != nil {
					return nil, conflict(path + unreadableSuffix)
				}
				stored = parsed
			}
			state := s.resolve(stored)
			next := store{Version: version, Pinned: slices.Clone(state.Pinned), Untracked: slices.Clone(stored.Untracked)}
			if err := change(state, &next); err != nil {
				return nil, err
			}
			text, err := encode(next)
			if err != nil {
				return nil, err
			}
			return &text, nil
		})
		return err
	})
	if err != nil {
		return mutate.EntryResult{}, err
	}
	if entry == nil { // every accepted change differs from the file; kept for safety, never a silent success
		return mutate.EntryResult{}, conflict("Nothing changed.")
	}
	return mutate.EntryResult{Entry: entry.Ref()}, nil
}

func (s State) agent(id cliregistry.ID) Agent {
	for _, a := range s.Agents {
		if a.ID == id {
			return a
		}
	}
	return Agent{ID: id}
}

func lookup(id cliregistry.ID) (cliregistry.CLI, error) {
	cli, ok := cliregistry.Lookup(id)
	if !ok {
		return cliregistry.CLI{}, coreerr.New(unknownAgent)
	}
	return cli, nil
}

// pinnedCount is "Five agents" for the limit the app ships with.
func pinnedCount(n int) string {
	words := []string{"No agents", "One agent", "Two agents", "Three agents", "Four agents", "Five agents"}
	if n >= 0 && n < len(words) {
		return words[n]
	}
	return strconv.Itoa(n) + " agents"
}

func conflict(message string) error { return coreerr.NewStatus(message, coreerr.StatusConflict) }

func without(ids []cliregistry.ID, id cliregistry.ID) []cliregistry.ID {
	return slices.DeleteFunc(slices.Clone(ids), func(x cliregistry.ID) bool { return x == id })
}

// read is the stored choices at path; missing is true for the first launch (no file). Anything else that is not the
// list is a 409.
func read(path string) (st store, missing bool, err error) {
	if info, err := os.Lstat(path); err == nil && info.Mode()&fs.ModeSymlink != 0 {
		return store{}, false, conflict(path + linkSuffix)
	}
	data, err := fsx.ReadRegular(path, maxFileBytes)
	if err != nil {
		if errors.Is(err, fs.ErrNotExist) {
			return store{Version: version, Untracked: []cliregistry.ID{}}, true, nil
		}
		if errors.Is(err, syscall.ENOTDIR) {
			return store{Version: version, Untracked: []cliregistry.ID{}}, false, nil
		}
		return store{}, false, conflict(path + unreadableOnRead)
	}
	parsed, err := parse(data)
	if err != nil {
		return store{}, false, conflict(path + unreadableOnRead)
	}
	return parsed, false, nil
}

var errNotTheList = errors.New("not the list of tracked and pinned agents")

// parse is the choices of a file: version 1, a pinned array or null, an untracked array of ids. A repeated id is kept
// once, at its first place. An id the registry no longer holds is kept and ignored (resolve never finds it tracked).
// Any other shape, a newer version or an id that is not lowercase letters, digits and dashes included, is an error, so
// the file is never overwritten or read as empty.
func parse(data []byte) (store, error) {
	var st store
	dec := json.NewDecoder(bytes.NewReader(data))
	dec.DisallowUnknownFields()
	if err := dec.Decode(&st); err != nil || dec.More() || st.Version != version || st.Untracked == nil {
		return store{}, errNotTheList
	}
	clean := func(ids []cliregistry.ID) ([]cliregistry.ID, error) {
		if ids == nil {
			return nil, nil
		}
		out := []cliregistry.ID{}
		for _, id := range ids {
			if !validID(id) {
				return nil, errNotTheList
			}
			if !slices.Contains(out, id) {
				out = append(out, id)
			}
		}
		return out, nil
	}
	var err error
	if st.Pinned, err = clean(st.Pinned); err != nil {
		return store{}, err
	}
	if st.Untracked, err = clean(st.Untracked); err != nil {
		return store{}, err
	}
	return st, nil
}

// validID is the shape of a registry id: 1 to 64 bytes of lowercase ASCII letters, digits and dashes.
func validID(id cliregistry.ID) bool {
	if id == "" || len(id) > 64 {
		return false
	}
	for _, r := range id {
		if (r < 'a' || r > 'z') && (r < '0' || r > '9') && r != '-' {
			return false
		}
	}
	return true
}

// encode is the file text: compact JSON and a final newline.
func encode(st store) (string, error) {
	var buf bytes.Buffer
	enc := json.NewEncoder(&buf)
	enc.SetEscapeHTML(false)
	if err := enc.Encode(st); err != nil {
		return "", err
	}
	return buf.String(), nil
}

// validText is the check of the bytes read back from the temp file before the rename.
func validText(path string) func(string) error {
	return func(text string) error {
		if _, err := parse([]byte(text)); err != nil {
			return coreerr.NewStatus(path+unreadableSuffix, coreerr.StatusInternalFailure)
		}
		return nil
	}
}
