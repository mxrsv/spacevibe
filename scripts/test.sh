#!/usr/bin/env bash
# Runs every check: the Go core (vet, tests, frozen goldens), then the Electron app (typecheck, unit tests against the
# built core, the built app launched on a synthetic home). Tests build their own temporary HOME; SPACEVIBE_TEST=1 turns
# on the core's real-home guard (S-R1).
set -euo pipefail

cd "$(dirname "$0")/.."

export SPACEVIBE_TEST=1
(cd core && go vet ./... && go test -count=1 ./...)
# The frozen goldens (SV5) must be byte-identical to the committed hashes.
(cd core/testdata/fixtures && shasum -a 256 -c --quiet SHA256SUMS)
export SPACEVIBE_CORE_BINARY="${PWD}/.build/winch-core/winch"
scripts/build-core.sh "${SPACEVIBE_CORE_BINARY}"
# The Electron shell (app/, spec 2026-12-12-electron-shell).
[ -d app/node_modules ] || (cd app && npm ci)
(cd app && npm run --silent typecheck && npm test --silent && npm run --silent build && npx playwright test)
