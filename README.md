# JustQuiet

A World of Warcraft addon that turns down the game sounds most likely to bother people with
misophonia or sound sensitivity: page turns, rustling paper, quill scratching and rustling bags,
cloth and leather. It works out of the box. Install it and those sounds are quieter, with no
sound lists to build.

Works on Retail and WoW Forever.

## Why JustQuiet

Misophonia is a strong, involuntary reaction to certain everyday sounds. For many people it is
eating, breathing or rustling; for my partner, who is kind enough to play with me, it is raspy
sounds like paper rubbing on paper. The game is full of them, so I made JustQuiet to turn them
down. If it helps you or someone you play with too, that makes it even better.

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

### Quieter or silent?

The volume slider works on sounds the game's interface plays, so those get quieter. Other sounds
the game plays directly, and an addon can only switch those off.

- **Quieter:** opening and closing the quest log, spellbook and map (and talents on WoW Forever), and turning pages.
- **Silent below 100%:** sounds such as picking up items, putting them down and skinning.

To hear the silenced sounds again, set Volume to 100% or untick their category.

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
