# CurseForge project text

Copy these into the CurseForge project form. Not packaged.

## Name

JustQuiet

## Summary

Turns down eating, mouth and breathing sounds for players with misophonia. Ready to use on install.

## Category

Audio & Video (secondary: Miscellaneous)

## Description

**JustQuiet** turns down game sounds that commonly bother players with misophonia. It starts with eating, drinking and other mouth sounds, and can also cover paper, rustling, dripping water and hissing.

The list holds about 510 sounds (about 260 on WoW Forever), so there are no sound IDs to look up. Install it and it starts working right away.

### Why JustQuiet

Misophonia is a strong reaction to certain everyday sounds, often chewing or breathing. I made JustQuiet for my partner, who is kind enough to play with me. Mouth sounds bother her most, along with raspy sounds like paper on paper, hissing and dripping water. The game is full of them. I hope it helps you or someone you play with too.

Triggers differ from person to person, and every sound you turn down is something you stop hearing in the game. JustQuiet starts with the most common triggers and lets you add or remove the rest.

### What it covers

The **Coverage** choice sets how much of the list is used.

- **Strongest triggers** covers eating, chewing, drinking and other mouth sounds, including your own eating and drinking, biting, brews and the kiss emote.
- **Common triggers** is the default. It adds sniffing, coughing and other nose and throat sounds, plus sighs, yawns and breathing.
- **Everything on the list** adds paper and writing, rustling bags and cloth, dripping water, hissing steam, and whistling, clapping and ticking.

### Options

Type **/jq** or open Options > AddOns > JustQuiet.

- **Enable JustQuiet** turns the addon on or off.
- **Volume** sets how loud the chosen sounds play, starting at 25%.
- **Coverage** picks one of the three levels above.
- **Category checkboxes** add or remove a whole group on top of Coverage.
- **Category pages** list every sound in a group by what you hear, such as "Spellbook: turn page". Each has its own checkbox and a **Play** button so you can hear it first. Sounds marked **(quieter)** play at your Volume setting when the interface plays them or you do them yourself.
- **Your sounds** lists the sounds you added. Find more there by typing part of a name, such as tiger stand, or a file ID. Play a match to check it, tick it and add it. JustQuiet then offers the other files the game plays in its place. You can rename your sounds.
- **Reset all** brings back the defaults. Your own sounds stay.

### Quieter or silent?

JustQuiet plays a sound at your Volume setting wherever an addon can. That covers interface sounds and a few of your own actions. Most other sounds can only be switched off.

- **Quieter:** the quest log, spellbook and map opening and closing, turning pages, quest text writing out, countdown ticks and the fishing reel-in (and talents on WoW Forever). Your own eating, drinking, skinning and fishing cast play quieter too.
- **Silent unless you are fishing:** the bobber splash. It plays while your own line is out, so you still hear your bite, and is silent the rest of the time.
- **Silent below 100%:** everything else, such as other players eating, drinking and fishing, emotes, picking up items and sounds in the world.

To get a silenced sound back, untick it or its category. Setting Volume to 100% brings them all back.

### Commands

- **/jq** opens the options
- **/jq toggle** turns JustQuiet on or off
- **/jq add &lt;id&gt;** and **/jq remove &lt;id&gt;** add or remove sounds by file ID
- **/jq find &lt;name&gt;** looks up a sound's file ID by name
- **/jq play &lt;id&gt;** plays a sound
- **/jq list** shows the sounds you added
- **/jq status** shows your settings
- **/jq log** prints each sound as JustQuiet quiets it

### For addon authors

The sound list is a plain CSV in the GitHub repo at Data/sounds.csv. It is public domain (CC0), so you can use it in any project.

### Notes

- Your volume settings and all other sounds stay the same.
- Removing JustQuiet? Untick **Enable JustQuiet** first. If you only disable it in the AddOns list, its sounds stay muted until you restart the game.
- Works on **Retail** and **WoW Forever**.
- Missing a sound? Leave a comment or open a GitHub issue and tell us what you were doing when you heard it.

JustQuiet ships no game audio. Sound names come from the community wow-listfile and sound kit data from wago.tools.

## Source / Issues links

- Source: https://github.com/wealdly/JustQuiet
- Issues: https://github.com/wealdly/JustQuiet/issues

## License

GNU General Public License version 3 (GPLv3). The sound list (Data/sounds.csv) is CC0 1.0. The embedded Ace3, LibStub and CallbackHandler libraries keep their own licenses.
