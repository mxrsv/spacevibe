# Redesign mock, 2026-11-27

Static HTML mock of SpaceVibe in the reference system the owner chose on 2026-11-27, dark theme, drawn for a 1440x900 window. It is the build reference of the [redesign decision ledger](../../docs/specs/2026-11-27-reference-system-redesign-decisions.md); the requirements of the one approved page are in the [Skills page spec](../../docs/specs/2026-11-27-skills-page-redesign.md). Do not import from this folder.

## What is approved

| Screens (`screens/*.png`) | State |
| --- | --- |
| `skills-c`, `skills-c-idle`, `skills-c-unused`, `skills-c-add`, `skills-c-select` | The Skills page. Look approved by the owner's eye (ND12), then changed by ND13, ND14, ND23, ND25 and ND26; not looked at again since. |
| `subagents*`, `hooks*`, `rules*` | Drawn from the same parts, reviewed once by an independent agent, never commented on by the owner. |
| `agents-config` | The Agents configuration screen with the ten supported agents (ND28). Never commented on by the owner. |

## Files

- `src/build.mjs` and `src/base.css`: the shared system (tokens, sidebar, helpers) and the Skills page. `src/pages/*.mjs`: one module per other page, each default-exporting `(lib) => [{ file, title, active, body, css }]`.
- `data.md`: the only product facts the mock may show. All data is synthetic; `data.md` still carries the first placeholder names (Gemini CLI, Cursor, twenty agents); the mock itself follows ND28.
- `system.md`: the system written down for whoever draws the next page. Read its first paragraph: parts of it are older than the latest decisions.
- `vendor/marks.json`: agent logos as SVG paths from Simple Icons 16.38.1 (CC0), with that project's licence and disclaimer. Agents it has no mark for show a letter tile.
- Interface icons are Lucide (ISC) paths typed into `src/build.mjs`; they have not been compared with the Lucide package.

## Build

```bash
node mocks/redesign-2026-11-27/src/build.mjs
```

It writes self-contained `out/*.html` (git-ignored) with Inter from `Resources/Fonts` embedded. `src/shoot.sh` shows how the screens were captured.
