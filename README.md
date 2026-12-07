# JustQuiet

A World of Warcraft addon that turns down game sounds that commonly bother people with
misophonia. It starts with eating, drinking and other mouth sounds, and can also cover paper,
rustling, dripping water and hissing.

The list holds about 510 sounds (about 260 on WoW Forever). Install it and it starts working
right away, and you can still choose single sounds.

Works on Retail and WoW Forever.

## Why JustQuiet

Misophonia is a strong reaction to certain everyday sounds, often chewing or breathing. I made
JustQuiet for my partner, who is kind enough to play with me. Mouth sounds bother her most, along
with raspy sounds like paper on paper, hissing and dripping water. The game is full of them. I
hope it helps you or someone you play with too.

Triggers differ from person to person, and every sound you turn down is something you stop
hearing in the game. JustQuiet starts with the most common triggers and lets you add or remove
the rest.

## What it covers

The **Coverage** choice sets how much of the list is used.

| Coverage | Adds |
|---|---|
| **Strongest triggers** | Eating, chewing, drinking and other mouth sounds, including your own eating and drinking, biting, brews and the kiss emote |
| **Common triggers** (default) | Sniffing, coughing and other nose and throat sounds, plus sighs, yawns and breathing |
| **Everything on the list** | Paper and writing, rustling bags and cloth, dripping water, hissing steam, and whistling, clapping and ticking |

## Options

Type `/jq` or open Options > AddOns > JustQuiet.

- **Enable JustQuiet** turns the addon on or off.
- **Volume** sets how loud the chosen sounds play, starting at 25%.
- **Coverage** picks one of the three levels above.
- **Category checkboxes** add or remove a whole group on top of Coverage.
- **Category pages** list every sound in a group by what you hear, such as "Spellbook: turn
  page". Each has its own checkbox and a **Play** button so you can hear it first. A choice here
  wins over the category checkbox. Sounds marked **(quieter)** play at your Volume setting when
  the interface plays them or you do them yourself.
- **Your sounds** lists the sounds you added yourself. Find more there by name or file ID.
- **Reset all** brings back the defaults. Your own sounds stay.

### Quieter or silent?

JustQuiet plays a sound at your Volume setting wherever an addon can. That covers interface
sounds and a few of your own actions. Most other sounds can only be switched off.

- **Quieter:** the quest log, spellbook and map opening and closing, turning pages, quest text
  writing out, countdown ticks and the fishing reel-in (and talents on WoW Forever). Your own
  eating, drinking, skinning and fishing cast play quieter too.
- **Silent unless you are fishing:** the bobber splash. It plays while your own line is out, so
  you still hear your bite, and is silent the rest of the time.
- **Silent below 100%:** everything else, such as other players eating, drinking and fishing,
  emotes, picking up items and sounds in the world.

To get a silenced sound back, untick it or its category. Setting Volume to 100% brings them all
back.

## Adding your own sounds

On the **Your sounds** page, type part of a sound's name, such as `tiger stand`. Matches
appear as you type. Each has a **Play** button so you can check it is the right one. Tick the
ones you want and press **Add ticked sounds**. One sound is often several files the game picks between,
so JustQuiet then offers the rest of that set.

You can also type one or more file IDs there, or use `/jq add <id>`. Give a sound your own name
with its **Rename** button. An added sound is muted like most of the list. Please tell us about it
too, so it can join the list.

The names come in a second addon folder, **JustQuiet: sound names**, which loads only when you
search or add there. If you switch it off, adding by file ID still works.

## Commands

| Command | What it does |
|---|---|
| `/jq` | Open the options |
| `/jq toggle` | Turn JustQuiet on or off |
| `/jq add <id>` / `/jq remove <id>` | Add or remove sounds by file ID |
| `/jq find <name>` | Look up a sound's file ID by name |
| `/jq play <id>` | Play a sound |
| `/jq list` | Show the sounds you added |
| `/jq status` | Show your settings |
| `/jq log` | Print each sound as JustQuiet quiets it |

## Notes

- Your volume settings and all other sounds stay the same.
- Removing JustQuiet? Untick Enable JustQuiet first. If you only disable it in the AddOns list,
  its sounds stay muted until you restart the game.
- Some auto-loot addons unmute sounds while you loot, which can undo a mute for a moment.
  JustQuiet puts its mutes back when the loot window closes.
- Missing a sound? Open an issue and tell us what you were doing when you heard it.

## The sound list, for other projects

The list is [Data/sounds.csv](Data/sounds.csv). Each row has a file ID, a category, the clients
that play it (`retail`, `forever`), the file path and an optional note. It is public domain
(CC0), so you can use it in any project without asking. See [Data/README.md](Data/README.md).

## License

Addon code is GPL-3.0-or-later. `Data/sounds.csv` is CC0 1.0. Sound file names come from the
community [wow-listfile](https://github.com/wowdev/wow-listfile) and sound kit data from
[wago.tools](https://wago.tools). JustQuiet ships no game audio.

The options use these embedded libraries, each under its own license:
[Ace3](https://www.wowace.com/projects/ace3) (AceConfig and AceGUI) by the WoWAce community,
[LibStub](https://www.wowace.com/projects/libstub) (public domain) and
[CallbackHandler-1.0](https://www.wowace.com/projects/callbackhandler).
