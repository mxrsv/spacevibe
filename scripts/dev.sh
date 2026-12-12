#!/usr/bin/env bash
# The inner loop: electron-vite in watch mode with the core built fresh. Opens a window and reads the real ~/.claude
# and ~/.codex unless HOME, CLAUDE_CONFIG_DIR, CODEX_HOME and SPACEVIBE_HOME point at a synthetic folder first; never
# test a write with it (S-R1). scripts/dev-fixture.sh runs the same app on a synthetic home.
set -euo pipefail

cd "$(dirname "$0")/.."

[ -d app/node_modules ] || (cd app && npm ci)
export SPACEVIBE_CORE_BINARY="${PWD}/.build/winch-core/winch"
scripts/build-core.sh "${SPACEVIBE_CORE_BINARY}"
cd app && exec npm run dev
