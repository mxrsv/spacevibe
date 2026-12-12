# Release runbook

There is no release path today, so no Winch build ships (B9 in [AGENTS.md](../../AGENTS.md)). The app was rebuilt in Electron, and its update layer is not built yet ([EL-R7](../specs/2026-12-12-electron-shell.md)). Never publish a build, a tag or a GitHub release until the steps below exist. Decisions behind the identity: SV11 and SV14 in the [SV ledger](../specs/2026-11-07-core-port-and-spacevibe-identity-decisions.md).

## What exists

[`scripts/build-app.sh`](../../scripts/build-app.sh) packages the app with electron-builder ([`app/electron-builder.yml`](../../app/electron-builder.yml)) into `build/electron/mac-arm64/Winch.app`, with the core at `Contents/Resources/core/winch`, stamped with the app's version.

- **Signing.** The Developer ID identity is used when it is in the login keychain (name overridable with `SPACEVIBE_SIGNING_IDENTITY`); otherwise the build is ad-hoc signed, which is fine for development but makes macOS ask again for folder access after each rebuild. The hardened runtime is on.
- **`--distribution`** refuses without the Developer ID identity and adds `Winch-<version>.dmg` beside the app. That DMG is not notarized, so it is for local testing only.
- **Version.** `version` in [`app/package.json`](../../app/package.json) (0.2.0, unreleased). The app's version and the core's stamped version both come from it.
- **Bundle id and team** are load-bearing (B3): `appId` `dev.spacevibe.winch` and the Developer ID team key macOS folder consent; changing either starts preferences and consent fresh.

## What the release layer still has to add

1. **Updates.** `electron-updater` reading the GitHub releases of `spacevibe-lab/winch`. The repository must stay public under that name once a build has shipped, or installed copies stop updating.
2. **Notarization and stapling** of the app and the DMG. `build-app.sh` passes `-c.mac.notarize=false` today.
3. **Release steps.** Raise `version` in `app/package.json` and commit on a clean `main`; build the distribution DMG from that committed revision; then the owner tags, pushes and runs `gh release create` by hand with the assets electron-updater needs. Agents never publish.
4. **This page and B9** rewritten to those steps once they exist.

## Old copies

`v0.1.0` copies (bundle id `dev.spacevibe.reins`) are not updated to Winch (SV11); that release stays, marked deprecated (SV14). No Winch build has shipped, so no installed copy needs a migration path.
