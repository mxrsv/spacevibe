package identity

import (
	"strings"
	"testing"
)

// The product was renamed from SpaceVibe to Winch, but the environment prefix and
// the data folder kept the old name so the frozen goldens stay valid (SV5, B6).
// This test pins that split: a change to either constant must be a deliberate
// migration that regenerates the fixtures, not a drive-by.
const (
	legacyEnvPrefix = "SPACEVIBE_"
	legacyDataDir   = ".spacevibe"
)

func TestNamesShareOneIdentity(t *testing.T) {
	if Name != strings.ToLower(Name) || Name == "" {
		t.Fatalf("Name %q must be a non-empty lowercase word", Name)
	}
	if EnvPrefix != legacyEnvPrefix {
		t.Fatalf("EnvPrefix %q: the frozen goldens record %q", EnvPrefix, legacyEnvPrefix)
	}
	if DataDir != legacyDataDir {
		t.Fatalf("DataDir %q: the frozen fixtures hold %q", DataDir, legacyDataDir)
	}
	if Version == "" {
		t.Fatal("Version is empty")
	}
}
