# JustQuiet sound list

`sounds.csv` lists World of Warcraft sound files that commonly trigger misophonia. It was made
for JustQuiet, and you can use it in your own addon or tool.

## License

`sounds.csv` is dedicated to the public domain under
[CC0 1.0 Universal](https://creativecommons.org/publicdomain/zero/1.0/). Copy, change and use it
for any purpose without asking or giving credit. A link back is welcome.

## Columns

| Column | Meaning |
|---|---|
| `file_id` | The sound's FileDataID, as used by `MuteSoundFile` and `PlaySoundFile` |
| `category` | `eating`, `mouth`, `nose`, `breath`, `paper`, `rustle`, `drip`, `hiss`, `hands` (whistling, clapping, ticking), `tradeskill` or `flesh` (weapon hits on flesh, bleeding and gore) |
| `clients` | Clients whose sound kits play the file: `retail`, `forever` or both joined by `+` |
| `path` | File path from the community listfile |
| `note` | Optional: a readable name for the sound, shown in JustQuiet's options |

JustQuiet's Coverage levels group the categories: `eating` and `mouth` are the strongest
triggers, `nose`, `breath`, `tradeskill` and `flesh` are common triggers, and `paper`, `rustle`, `drip`, `hiss` and `hands` join
at the widest level.

## How it was made

Candidates were matched by file name in the community listfile and kept only if a client's
`SoundKitEntry` table plays them (Retail 12.1.7.71240, WoW Forever 1.60.1.71139). Every entry was
then checked by hand, except `flesh`, which was chosen by file name alone. Other combat hits and
spell impacts, boss and NPC voice lines and sounds that warn the player of something were left out. File names can mislead, so a few entries may not sound
like their category. Issues and pull requests are welcome.

## Using it

```lua
-- Mute every eating sound (myEatingIDs is a list of file IDs from the CSV)
for _, fileID in ipairs(myEatingIDs) do MuteSoundFile(fileID) end
```

A `MuteSoundFile` mute lasts until the game client restarts, so mute again on every login.
`Core.lua` in JustQuiet also shows how to replay interface sounds quieter instead of muting them.
