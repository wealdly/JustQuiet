# JustQuiet contributor instructions

Lua 5.1 addon for Retail and WoW Forever that mutes or replays quieter the game sounds that
commonly trigger misophonia. Read [JustQuiet.toc](JustQuiet.toc) for interfaces, version and
load order, and the two companion TOCs (`JustQuiet_Names_Retail/`, `JustQuiet_Names_Forever/`)
for the load-on-demand sound name indexes; do not duplicate those inventories here.

## Workflow

- State a short plan (goal, files, verification) before building. Changes to which sounds are
  muted by default, Coverage tiers, new defaults and other player-visible behavior wait for
  approval.
- Edit and test in this development checkout, never in `D:\.src\WOW\runtime\JustQuiet\` or through a
  client addon junction. After a validated change to files the game loads, deploy from the
  checkout with `python ..\..\tools\deploy.py --apply JustQuiet`. That local deploy
  has standing authorization; it is not a build or a release. See
  [runtime deploy](Documentation/DEV_TOOLING.md#runtime-deploy).
- Keep release notes player-facing in [UNRELEASED.md](UNRELEASED.md). Tooling, tests and docs
  do not belong there.
- Preserve unrelated work. Do not build, commit, push, tag or publish without authorization.
  Never bump the version unless asked; `release.ps1` does that as part of a requested release.
- No AI or tooling attribution anywhere in project files or commits (no co-author trailers,
  "generated with" lines or model names). Keep required upstream license credits.
- Never name another addon as the cause of a bug; write the generic kind ("an auto-loot
  addon"). Official libraries (Ace3, LibStub, CallbackHandler) and exact identifiers may be
  named.
- Smallest change that solves the problem; no speculative abstractions; comments explain why.
- Preserve each file's line endings (all tracked text files are LF today).

## Cross-client rules

- One checkout and one runtime serve both clients. Shared code branches on
  `WOW_PROJECT_ID == WOW_PROJECT_MAINLINE` / `WOW_PROJECT_CAMELOT` (Forever); keep checks in
  the existing places (`OnThisClient`, the `NAMES_ADDON` choice, the generated file gates).
- A sound belongs to a client only if that client's `SoundKitEntry` plays it (the `clients`
  column of `Data/sounds.csv`). Data changes cover both clients from one build each.
- Never guess WoW API behavior. Check `..\..\reference\wow-ui-source` (Retail) or
  `..\..\reference\wow-ui-source-forever` for the matching client.

## Lua safety

- Four spaces, locals for everything except the declared globals in `.luacheckrc`; localize
  hot-path API lookups as `Core.lua` does.
- Never touch Blizzard's `Settings` API: its entries taint action button clicks. The options
  are an AceConfig table; `tests/test_panel.py` enforces this.
- `MuteSoundFile` lasts until the client restarts, so mutes are re-applied on login and a
  removed sound must be unmuted explicitly (`mutedByUs`). Re-mute only files JustQuiet owns.
- Wrap calls that can fail (sound playback, `LoadAddOn`) in `pcall`.
- Never hand-edit generated Lua (`Sounds.lua`, `KitMap_*.lua`, `JustQuiet_Names_*/Names.lua`,
  marked `GENERATED`). Change `Data/sounds.csv` or `tools/` and regenerate; see
  [data generation](Documentation/DEV_TOOLING.md#data-generation).
- Every interface text goes through `L["English text"]` and needs an entry in each
  `Locales/*.lua`; `tests/test_locales.py` fails on a missing or leftover key.

## Validation

- `python tools/run_lua_tests.py` (needs `pip install lupa`): load test of every TOC on each
  client it lists, then `tests/test_*.py`. For a logic bug the tests can reach, add the
  failing test first.
- `.\tools\check.ps1 <changed .lua files>` (no arguments = whole addon): luacheck plus Lua 5.1
  compile limits. Add no errors or warnings; the tree is at zero.
- Agents cannot drive the game client, so in-game behavior stays unverified until the player
  checks it. After deploying, say so and name what would confirm it: `/jquiet status`,
  `/jquiet log` (prints each quieted kit as it plays), `/jquiet play <id>`,
  `/jquiet find <name>`, `/jquiet list`.

## Read only what the task needs

`Documentation/` is this project's wiki and [Documentation/README.md](Documentation/README.md)
is the index; do not create `docs/wiki/`. For a localized code or test change start with the
source and its test. Record a non-obvious finding in the page that owns the topic, or add a
page and an index row when none does.
