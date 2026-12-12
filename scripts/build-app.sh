#!/usr/bin/env bash
# Builds and signs the Electron app `Winch.app` (EL-R7) into build/electron/mac-<arch>/.
#
#   scripts/build-app.sh                 development build: Developer ID when present, else ad-hoc
#   scripts/build-app.sh --distribution  release candidate: Developer ID required, plus a DMG beside the app
#
# Signing: the Developer ID identity is used when it is in the keychain (override the name with
# SPACEVIBE_SIGNING_IDENTITY). Without it a development build is ad-hoc signed, which runs fine but makes macOS ask
# again for folder access (Documents, Desktop) after each rebuild. Notarization and the update feed belong to the
# release path, which the Electron shell does not have yet (spec 2026-12-12-electron-shell, EL-R7).
set -euo pipefail

cd "$(dirname "$0")/.."

DISTRIBUTION=0
case "${1:-}" in
  "") ;;
  --distribution) DISTRIBUTION=1 ;;
  --help) echo "Usage: scripts/build-app.sh [--distribution]"; exit 0 ;;
  *) echo "Unknown build option: $1" >&2; exit 2 ;;
esac
if [[ $# -gt 1 ]]; then echo "Too many build arguments" >&2; exit 2; fi

SIGNING_IDENTITY="${SPACEVIBE_SIGNING_IDENTITY:-Developer ID Application: VAN BINH TRAN (DJDD3T8LH7)}"
VERSION="$(node -p 'require("./app/package.json").version')"

[ -d app/node_modules ] || (cd app && npm ci)

# The core goes in as an extra resource (app/electron-builder.yml), stamped with the app's version.
scripts/build-core.sh .build/app-core/winch "${VERSION}"

# The app icon, rendered from the mark on every build so the artwork has one source.
echo "==> icon"
ICON_WORK_DIR="$(mktemp -d "${TMPDIR:-/tmp}/winch-icon.XXXXXX")"
trap 'rm -rf "${ICON_WORK_DIR}"' EXIT
swift scripts/build-icon.swift Resources/AppIcon.svg "${ICON_WORK_DIR}/AppIcon.iconset"
mkdir -p .build/app-icon
iconutil -c icns "${ICON_WORK_DIR}/AppIcon.iconset" -o .build/app-icon/AppIcon.icns

echo "==> electron-vite build"
(cd app && npm run --silent build)

TARGETS=(--mac dir)
[[ "${DISTRIBUTION}" == 1 ]] && TARGETS=(--mac dir dmg)
SIGN=()
if security find-identity -v -p codesigning | grep -qF "\"${SIGNING_IDENTITY}\""; then
  echo "==> signing with ${SIGNING_IDENTITY}"
  SIGN=(-c.mac.identity="${SIGNING_IDENTITY#Developer ID Application: }")
elif [[ "${DISTRIBUTION}" == 1 ]]; then
  echo "A distribution build needs the Developer ID identity in the keychain: ${SIGNING_IDENTITY}" >&2
  exit 1
else
  echo "==> identity not found in the keychain: ad-hoc signature (folder consent will not survive a rebuild)"
  SIGN=(-c.mac.identity=-)
fi

echo "==> electron-builder ${TARGETS[*]}"
rm -rf build/electron
(cd app && CSC_IDENTITY_AUTO_DISCOVERY=false npx electron-builder "${TARGETS[@]}" "${SIGN[@]}" -c.mac.notarize=false --publish never)

APP_BUNDLE="$(ls -d build/electron/mac*/Winch.app | head -1)"
echo "==> verify ${APP_BUNDLE}"
codesign --verify --deep --strict --verbose=2 "${APP_BUNDLE}"
codesign -dv "${APP_BUNDLE}" 2>&1 | grep -E '^(Identifier|Authority|TeamIdentifier)=' | head -3
test -x "${APP_BUNDLE}/Contents/Resources/core/winch"
ls "${APP_BUNDLE}/Contents/Resources/Licenses"
echo "==> built ${APP_BUNDLE}"
