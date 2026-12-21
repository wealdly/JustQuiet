# Documentation index

Use this as a router, not a reading list. Read the one section that answers the question,
then the code. Version, interfaces and load order live in [JustQuiet.toc](../JustQuiet.toc).

## Working references

| Question | Read |
|---|---|
| Contributor rules | [AGENTS.md](../AGENTS.md) |
| Player features, options, commands, license credits | [Project README](../README.md) |
| Which Coverage level each category is in, and the studies behind it | [COVERAGE_LEVELS.md](COVERAGE_LEVELS.md) |
| How muting and quieter replay work (PlaySound hook, action cues, fishing) | Header comments in [Core.lua](../Core.lua) |
| Sound categories and Coverage tiers | [Categories.lua](../Categories.lua) |
| The sound list: columns, license, how it was made | [Data/README.md](../Data/README.md) |
| Offline tests and lint | [DEV_TOOLING.md](DEV_TOOLING.md#tests) |
| Regenerating `Sounds.lua`, kit maps and name indexes | [DEV_TOOLING.md](DEV_TOOLING.md#data-generation) |
| Deploying to the runtime both clients load | [DEV_TOOLING.md](DEV_TOOLING.md#runtime-deploy) |
| Cutting a release (CurseForge) | [DEV_TOOLING.md](DEV_TOOLING.md#release) |
| CurseForge project text | [CURSEFORGE.md](CURSEFORGE.md) |

JustQuiet exposes no API for other addons. `JustQuietNames` is set only by its own
companion name-index addons, and `JustQuiet_OnAddonCompartmentClick` is the TOC's
compartment handler.

## Maintenance

- Durable rules go in [AGENTS.md](../AGENTS.md), operational detail in the page that owns it.
  Link instead of copying tables.
- Do not copy version numbers, sound counts or build labels here; they change with each
  regeneration. The generated files' second line names the build they came from.
- `Documentation/`, `tools/`, `tests/`, `Data/` and the root docs are excluded from the
  package by [.pkgmeta](../.pkgmeta).
