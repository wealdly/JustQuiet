# Development tooling

All commands run from the checkout root.

## Tests

`python tools/run_lua_tests.py` (needs `pip install lupa`) runs:

1. A load test: every Lua file each TOC loads (the root TOC and the two
   `JustQuiet_Names_*/` companion TOCs) is compiled and run at file scope under Lua 5.1, once
   per client the TOC's Interface line lists. Unknown WoW globals are no-op stubs, so this
   catches syntax and file-scope errors, not behavior. `Libs/` and XML are skipped.
2. Each `tests/test_*.py` in its own process:
   - `test_core.py`: login on each client, default-Coverage mutes, `/jquiet` toggle/add/remove and
     the PlaySound replay.
   - `test_panel.py`: the AceConfig options (never Blizzard's `Settings` API), per-sound
     choices, the Your sounds page, name index loading, fishing options.
   - `test_locales.py`: every `L[...]` key used is translated in each `Locales/*.lua`, nothing
     is left over, format tokens match, and the panel and commands run in each language.

Each test file can also be run alone (`python tests/test_panel.py`).

## Lint

`.\tools\check.ps1 [files...]` runs luacheck with [.luacheckrc](../.luacheckrc) (whole addon
when no files are given; `Libs/` and `tools/` are excluded), then the Lua 5.1 compile-limit
check (60 upvalues, 200 locals per function). `luacheck.exe` and `luasyntax.py` are taken from
`tools/` when present, otherwise from the sibling `..\JustAC\tools\`. Exit 0 = clean,
1 = findings, 2 = no checker. The tree is at zero warnings; new globals the code reads go in
`read_globals`, globals it writes in `globals`.

The local agent hook in `.claude/` (gitignored) runs this on every edited `.lua` file and
refuses edits to generated files.

## Data generation

`python tools/gen_data.py [--retail <csv>] [--forever <csv>] [--listfile <csv>] [--spells <folder>]`

- Always rewrites `Sounds.lua` from [Data/sounds.csv](../Data/sounds.csv); it reads the
  category keys from `Categories.lua`.
- With a client's `SoundKitEntry` CSV (from `https://wago.tools/db2/SoundKitEntry/csv?build=<build>`)
  it also rewrites `KitMap_<Client>.lua`. The kit maps hold only files listed in
  `sounds.csv`, so after adding or removing a listed sound, regenerate with both clients' CSVs
  or the kit maps go stale (a newly listed file is muted but never replayed quieter).
- With `--listfile` (the community `community-listfile.csv` from
  `https://github.com/wowdev/wow-listfile`) as well it rewrites
  `JustQuiet_Names_<Client>/Names.lua`, the search index.
- With `--spells` it rewrites `JustQuiet_Names_<Client>/Spells.lua`, the spell, item and creature lookup for
  the sound recorder. The folder needs, per client, the tables and `SoundKitConstants.lua`
  named in the script's header, from the same build as the `SoundKitEntry` CSV.
- Labels come from `tools/sound_labels.py`: a row's `note`, else a `NAMED` pattern, else the
  parsed file name. A file name nothing matches is an error; add it to `NAMED`.
- Keep the downloaded CSVs outside the checkout. Use one complete build per client, and
  update the build numbers in [Data/README.md](../Data/README.md#how-it-was-made) when they
  change. Then run the tests.

## Recorder art

`python tools/gen_media.py [--preview <file.png>]` draws `Media/*.tga` for the sound recorder. Change
the script, not the textures.

## What an addon can hear

Checked 2026-12-21 against the sound API documentation in both UI source trees. No function or
event reports a sound the game engine plays itself (footsteps, creatures, ambience, weapon swings,
spells). `C_Sound.IsPlaying` needs a handle from a sound the addon started. The sound recorder
([Recorder.lua](../Recorder.lua)) therefore hooks the interface's play functions, and for spells records `UNIT_SPELLCAST_*` spell IDs
and looks up the kits they can play. Loot works the same way (`Item.ItemGroupSoundsID` to
`ItemGroupSounds`), and so do creatures: a hidden `PlayerModel` gives the display ID, which leads to
`CreatureDisplayInfo` or `CreatureModelData`, then `CreatureSoundData`, and `FootstepTerrainLookup` for footsteps.
A creature or item only shows what could have played. Spell IDs, units and cast GUIDs can be secret values while
casts are restricted; check each with `issecretvalue` before comparing it or using it as a key.

## Runtime deploy

Both clients load `D:\.src\WOW\runtime\JustQuiet\` through junctions: `JustQuiet`,
`JustQuiet_Names_Retail` and `JustQuiet_Names_Forever` are three sibling folders there.
Deploy with `python ..\..\tools\deploy.py --apply JustQuiet` (without `--apply` it only plans
and exits 1 if anything differs). The `JustQuiet` entry in `D:\.src\WOW\addons.json` lists all
three folders and the clients each goes to.

## Release

Only when a release is requested:

1. `.\release.ps1 -Version X.Y.Z` moves `UNRELEASED.md` into `CHANGELOG.md` under
   `## [X.Y.Z] - date`, sets the `.toc` version and resets `UNRELEASED.md`. It does not commit.
2. Review the diff, then `git commit`, `git tag vX.Y.Z`, `git push`, and push the tag by name:
   `git push origin vX.Y.Z`. `--follow-tags` skips these lightweight tags.
3. The tag push runs [.github/workflows/release.yml](../.github/workflows/release.yml):
   BigWigsMods packager, `.pkgmeta` packaging (the companion folders are moved beside
   `JustQuiet`), upload to CurseForge project `X-Curse-Project-ID` from the TOC, one file
   for every client the Interface line lists. Needs the `CF_API_KEY` repository secret.
