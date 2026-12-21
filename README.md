# JustQuiet

A World of Warcraft addon that turns down game sounds that commonly bother people with
misophonia. It starts with eating, drinking and other mouth sounds, and can also cover paper,
rustling, dripping water and hissing.

The list holds about 1,000 sounds (about 700 on WoW Forever). Install it and it starts working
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
| **Common triggers** (default) | Sniffing, coughing and other nose and throat sounds, sighs, yawns and breathing, plus tradeskills: cooking, tailoring, leatherworking, herbalism and sharpening stones. Also squishy hits and bleeding: weapons and claws striking flesh, and abilities such as Rend and Gouge |
| **Everything on the list** | Paper and writing, rustling bags and cloth, dripping water, hissing steam, and whistling, clapping and ticking |

## Options

Type `/jquiet` or open Options > AddOns > JustQuiet.

- **Enable JustQuiet** turns the addon on or off.
- **Volume** sets how loud the chosen sounds play, starting at 25%.
- **Coverage** picks one of the three levels above.
- **Category checkboxes** add or remove a whole group on top of Coverage.
- **Category pages** list every sound in a group by what you hear, such as "Spellbook: turn
  page". Each has a checkbox and a **Play** button so you can hear it first. A choice here
  wins over the category checkbox. Sounds marked **(quieter)** play at your Volume setting when
  the interface plays them or you do them yourself.
  On the squishy hits page, all variants of a sound share one checkbox.
- **Your sounds** lists the sounds you added yourself. Find more there by name or file ID.
- **Reset all** brings back the defaults. Your own sounds stay.

### Quieter or silent?

JustQuiet plays a sound at your Volume setting wherever an addon can. That covers interface
sounds and a few of your own actions. Most other sounds can only be switched off.

- **Quieter:** the quest log, spellbook and map opening and closing, turning pages, quest text
  writing out and countdown ticks (and talents on WoW Forever). Your own eating, drinking and
  skinning play quieter too, and the fishing cast and reel-in if you tick them.
- **Never muted unless you tick it:** the fishing cast, reel-in and bobber splash, since they
  tell you what your line is doing. Coverage and category checkboxes leave them alone. If you tick
  the bobber splash yourself, it still plays while you fish.
- **Listed but off unless you tick them:** mining, blacksmithing, alchemy and engineering, on
  the Tradeskills page.
- **Silent below 100%:** everything else, such as other players eating, drinking and fishing,
  emotes, picking up items and sounds in the world.

To get a silenced sound back, untick it or its category. Setting Volume to 100% brings them all
back.

## Fishing

The **Fishing** page has options that apply only while you fish (a fishing pole in your hand
or your line out), so your bite stands out. Coverage never turns them on; the Fishing checkbox
turns them on together, or pick them one by one. An option you changed yourself keeps your choice.

- **Background sound while fishing** keeps the game's sound on while another window is in front, so
  you still hear your bite. While your line is out, music, ambience, dialog, emotes, pet sounds
  and error speech are silent, also with the game in front, because an addon cannot tell which
  window is in front. Effects such as nearby spells and footsteps still play.
- **Shore creatures** (crabs, frogs, turtles, fish, birds) silences their footsteps and idle sounds nearby.
  Their combat sounds still play.
- **Other splashing** silences splashes that can sound like a bite: characters and
  creatures wading or dropping into water, splashing water and bobbing buoys.
- **Waves and waterfalls** silences waves on the shore and waterfalls nearby.
- **Dock and boat creaks** silences creaking ropes, docks and boats nearby.
- **Turn down ambience** lowers the game's Ambience volume, which carries the
  sound of the water.
- **Turn down music** lowers the game's Music volume.

If a fishing helper addon's bar has a **Loud** button, it turns these options on and off while
JustQuiet is on, so the two never change the same volumes.

A slider sets how loud ambience and music play while you fish. Your own volume settings are put
back when you stop fishing. These options are in testing.

The page also lists the cast, reel-in and bobber splash. They tell you what your line is doing,
so Coverage and the Fishing checkbox never mute them, and each carries a warning. Only their own
checkboxes mute them.

## Adding your own sounds

On the **Your sounds** page, type part of a sound's name, such as `tiger stand`. Matches
appear as you type. Each has a **Play** button so you can check it is the right one. Tick the
ones you want and press **Add ticked sounds**. One sound is often several files the game picks between,
so JustQuiet then offers the rest of that set.

You can also type one or more file IDs there, or use `/jquiet add <id>`. Give a sound your own name
with its **Edit** button. An added sound is muted like most of the list. Please tell us about it
too, so it can join the list.

The names come in a second addon folder, **JustQuiet: sound names**, which loads only when you
search or add there. If you switch it off, adding by file ID still works.

## Commands

| Command | What it does |
|---|---|
| `/jquiet` | Open the options |
| `/jquiet toggle` | Turn JustQuiet on or off |
| `/jquiet add <id>` / `/jquiet remove <id>` | Add or remove sounds by file ID |
| `/jquiet find <name>` | Look up a sound's file ID by name |
| `/jquiet play <id>` | Play a sound |
| `/jquiet list` | Show the sounds you added |
| `/jquiet status` | Show your settings |
| `/jquiet log` | Print each sound as JustQuiet quiets it |

## Notes

- Your volume settings and all other sounds stay the same, unless you turn on the fishing
  options, which change some of the game's sound settings only while you fish.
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
