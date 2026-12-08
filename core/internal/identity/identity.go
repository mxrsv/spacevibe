// Package identity holds the product's names, one constant each (SV12).
package identity

const (
	// Name is the binary and product name.
	Name = "winch"
	// EnvPrefix starts every environment variable the core reads. It keeps the
	// name the product had before the rename to Winch: the frozen goldens (SV5)
	// record these variable names.
	EnvPrefix = "SPACEVIBE_"
	// DataDir is the data folder under the home directory. It also keeps the
	// pre-rename name, because the frozen fixtures hold a `.spacevibe` folder and
	// every path-hashed id depends on it (B6).
	DataDir = ".spacevibe"
)

// Version is set at build time: -ldflags "-X winch.spacevibe.dev/core/internal/identity.Version=1.2.3".
var Version = "dev"
