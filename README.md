# JustQuiet

A World of Warcraft addon that turns down the game sounds most likely to bother people with
misophonia or sound sensitivity: page turns, rustling paper, quill scratching and rustling bags,
cloth and leather. It works out of the box. Install it and those sounds are quieter, with no
sound lists to build.

Works on Retail and WoW Forever.

## What it quiets

**Paper, pages and writing**
- Opening, closing and turning the pages of the spellbook
- Opening and closing the quest log and the world map, and talents on WoW Forever
- Quill scratching when quests update
- Picking up and putting down parchment and books, crinkling paper

**Rustling bags, cloth and leather**
- Picking up and putting down bags, cloth and leather
- Bag sorting
- Skinning

## Options

Type `/jq` (or open Options > AddOns > JustQuiet):

- **Enable JustQuiet:** turn it off to hear everything normally again.
- **Volume:** how loud the chosen sounds play, from Off to 100%. Starts at 25%.
- **One checkbox per category**, both on to start.

Some sounds can be made quieter. Others the game plays in a way an addon can only silence, so
below 100% those are off. Menu sounds such as the quest log, spellbook and map are made quieter;
item pickup and skinning sounds are usually silenced.

## Commands

| Command | What it does |
|---|---|
| `/jq` | Open the options |
| `/jq toggle` | Turn JustQuiet on or off |
| `/jq status` | Show your settings |
| `/jq log` | Print each sound JustQuiet quiets as it plays |

## Notes

- Your game volume sliders and other sounds are not changed.
- Removing JustQuiet? Untick Enable JustQuiet first. Disabling it in the AddOns list leaves
  its sounds muted until you restart the game.
- Another addon that mutes and unmutes the same sounds (some auto-loot addons do this while
  looting) can briefly undo a mute. JustQuiet restores its mutes after the loot window closes.
- Missing a sound that bothers you? Open an issue with what you were doing when you heard it.

## License

GPL-3.0-or-later. Sound file names come from the community
[wow-listfile](https://github.com/wowdev/wow-listfile) and sound kit data from
[wago.tools](https://wago.tools). JustQuiet ships no game audio.
