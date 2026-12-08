package rules

import (
	"os"
	"testing"

	"winch.spacevibe.dev/core/internal/config"
	"winch.spacevibe.dev/core/internal/fsx"
)

// TestMain arms the real-home write guard for the whole package: every test writes only under t.TempDir().
func TestMain(m *testing.M) {
	fsx.InstallWriteGuard(config.Config{Test: true})
	os.Exit(m.Run())
}

func homeConfig(root string) config.Config {
	return config.Config{Test: true, UserHome: root, ClaudeConfigDir: root + "/.claude", CodexHome: root + "/.codex", Home: root + "/.spacevibe"}
}
