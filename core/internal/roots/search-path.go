package roots

import (
	"os"
	"path/filepath"
	"slices"
	"strings"

	"spacevibe.dev/core/internal/config"
)

// SearchPath is the absolute folders of cfg.Path, in order and once each: where an agent's command is looked for (MC8).
// Nothing is run from them (S-R4). Under SPACEVIBE_TEST=1 only those inside HOME are kept, and none when HOME is unset,
// so a test sees the binaries it planted and never the machine's.
func SearchPath(cfg config.Config) []string {
	var out []string
	for _, dir := range strings.Split(cfg.Path, string(os.PathListSeparator)) {
		if dir == "" || !filepath.IsAbs(dir) {
			continue
		}
		dir = filepath.Clean(dir)
		// Compared through real paths: /var and /private/var name one folder on macOS.
		if cfg.Test && (cfg.UserHome == "" || !insideFolder(realPathOrClean(cfg.UserHome), realPathOrClean(dir))) {
			continue
		}
		if !slices.Contains(out, dir) {
			out = append(out, dir)
		}
	}
	return out
}

// OnPath reports whether a file named binary with an execute bit is in one of the folders. Links are followed, as a
// shell follows them; nothing is opened or run.
func OnPath(folders []string, binary string) bool {
	if binary == "" {
		return false
	}
	for _, dir := range folders {
		info, err := os.Stat(filepath.Join(dir, binary))
		if err == nil && info.Mode().IsRegular() && info.Mode().Perm()&0o111 != 0 {
			return true
		}
	}
	return false
}

// realPathOrClean is path with its links resolved, or path cleaned when it cannot be resolved (a folder that does not
// exist).
func realPathOrClean(path string) string {
	if real, err := filepath.EvalSymlinks(path); err == nil {
		return real
	}
	return filepath.Clean(path)
}

func insideFolder(parent, path string) bool {
	return path == parent || strings.HasPrefix(path, parent+string(filepath.Separator))
}
