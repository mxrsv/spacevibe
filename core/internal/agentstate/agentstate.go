// Package agentstate reads and writes the text of <data>/agents.json, the person's tracked and pinned choices
// (docs/specs/2026-11-19-multi-cli.md, MC-R18). It is the part of found, tracked and pinned that both
// internal/tracking (clis.state and its writes) and internal/inventory (who reads a skills folder) need; it imports no
// write path, so the inventory can use it without a cycle. The rules themselves live in internal/tracking.
package agentstate

import (
	"bytes"
	"encoding/json"
	"errors"
	"io/fs"
	"os"
	"path/filepath"
	"slices"
	"syscall"

	"spacevibe.dev/core/internal/cliregistry"
	"spacevibe.dev/core/internal/coreerr"
	"spacevibe.dev/core/internal/fsx"
)

const (
	// File is the choices file inside the data folder.
	File = "agents.json"
	// Version is the one shape of the file.
	Version = 1
	// maxFileBytes caps the read: a handful of short ids.
	maxFileBytes = 1 << 20
)

// Refusals. None quotes the file.
const (
	// UnreadableOnRead follows the path when the file is not the list.
	UnreadableOnRead = " could not be read as SpaceVibe's list of tracked and pinned agents."
	// LinkSuffix follows the path when the file is a link.
	LinkSuffix = " is a link, so SpaceVibe left it alone."
)

// Store is the file: {"version":1,"pinned":[ids in order],"untracked":[ids]}. Pinned is null until the first change.
type Store struct {
	Version   int              `json:"version"`
	Pinned    []cliregistry.ID `json:"pinned"`
	Untracked []cliregistry.ID `json:"untracked"`
}

// Path is the file inside the data folder.
func Path(data string) string { return filepath.Join(data, File) }

// Empty is the choices of the first launch: nothing pinned yet (null) and nothing turned off.
func Empty() Store { return Store{Version: Version, Untracked: []cliregistry.ID{}} }

// Read is the stored choices at path; missing is true for the first launch (no file). Anything else that is not the
// list is a 409, never read as empty.
func Read(path string) (st Store, missing bool, err error) {
	if info, err := os.Lstat(path); err == nil && info.Mode()&fs.ModeSymlink != 0 {
		return Store{}, false, conflict(path + LinkSuffix)
	}
	data, err := fsx.ReadRegular(path, maxFileBytes)
	if err != nil {
		if errors.Is(err, fs.ErrNotExist) {
			return Empty(), true, nil
		}
		if errors.Is(err, syscall.ENOTDIR) {
			return Empty(), false, nil
		}
		return Store{}, false, conflict(path + UnreadableOnRead)
	}
	parsed, err := Parse(data)
	if err != nil {
		return Store{}, false, conflict(path + UnreadableOnRead)
	}
	return parsed, false, nil
}

// Untracked are the agents the person turned off, as the inventory needs them: a missing file is nothing turned off,
// and so is a file that cannot be read as the list. clis.state refuses such a file (409) and every page says so; the
// inventory meanwhile keeps reading every agent it finds, so a removal never takes a file an agent might still load
// without naming it.
func Untracked(data string) []cliregistry.ID {
	st, _, err := Read(Path(data))
	if err != nil {
		return nil
	}
	return st.Untracked
}

var errNotTheList = errors.New("not the list of tracked and pinned agents")

// Parse is the choices of a file: version 1, a pinned array or null, an untracked array of ids. A repeated id is kept
// once, at its first place. An id the registry no longer holds is kept and ignored (nothing finds it tracked). Any
// other shape, a newer version or an id that is not lowercase letters, digits and dashes included, is an error, so the
// file is never overwritten or read as empty.
func Parse(data []byte) (Store, error) {
	var st Store
	dec := json.NewDecoder(bytes.NewReader(data))
	dec.DisallowUnknownFields()
	if err := dec.Decode(&st); err != nil || dec.More() || st.Version != Version || st.Untracked == nil {
		return Store{}, errNotTheList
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
		return Store{}, err
	}
	if st.Untracked, err = clean(st.Untracked); err != nil {
		return Store{}, err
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

// Encode is the file text: compact JSON and a final newline.
func Encode(st Store) (string, error) {
	var buf bytes.Buffer
	enc := json.NewEncoder(&buf)
	enc.SetEscapeHTML(false)
	if err := enc.Encode(st); err != nil {
		return "", err
	}
	return buf.String(), nil
}

func conflict(message string) error { return coreerr.NewStatus(message, coreerr.StatusConflict) }
