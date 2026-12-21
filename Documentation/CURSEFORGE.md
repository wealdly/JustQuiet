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

The list holds about 1,000 sounds (about 700 on WoW Forever), so there are no sound IDs to look up. Install it and it starts working right away.

### Why JustQuiet

I made JustQuiet for my partner, who is kind enough to play with me. Mouth sounds bother her most, along with raspy sounds like paper on paper, hissing and dripping water. The game is full of them. I hope it helps you or someone you play with too.

Every sound you turn down is something you stop hearing in the game. JustQuiet starts with the most common triggers and lets you add or remove the rest.

### About misophonia

People with misophonia react strongly to certain everyday sounds, most often eating, sniffing and breathing. The reaction is usually irritation, anger or disgust, and it can be hard to control. Even a quiet sound can set it off. Triggers vary from person to person, so every sound in JustQuiet has its own checkbox.

Sources: a [clinic study of 575 patients](https://journals.plos.org/plosone/article?id=10.1371/journal.pone.0231390) and an [expert consensus definition](https://pmc.ncbi.nlm.nih.gov/articles/PMC8969743).

- **Finding your settings:** start on Medium. If a sound still bothers you, add it under Your sounds. If you miss one, untick it.
- **Playing with someone who has misophonia:** ask which sounds bother them. On voice chat, use push-to-talk and mute yourself while you eat. JustQuiet can't change voice chat.
- **Getting help:** JustQuiet is not a treatment. If misophonia is affecting your daily life, talk to a doctor or an audiologist.

### What it covers

The **Coverage** choice sets how much of the list is used.

- **Low** covers eating, chewing, drinking and other mouth sounds, including your own eating and drinking, biting, brews and the kiss emote. Also sniffing, coughing and other nose and throat sounds, sighs, yawns and breathing.
- **Medium** is the default. It adds whistling, clapping and ticking, paper and writing, rustling bags and cloth, and squishy hits and bleeding: weapons and claws striking flesh, and abilities such as Rend and Gouge.
- **High** adds dripping water, hissing steam, and tradeskills: cooking, tailoring, leatherworking, herbalism and sharpening stones.
- **Custom** is exactly the categories you tick.

### Options

Type **/jquiet** or open Options > AddOns > JustQuiet.

- **Enable JustQuiet** turns the addon on or off.
- **Volume** sets how loud the chosen sounds play, starting at 25%.
- **Coverage** picks one of the levels above.
- **Category checkboxes** turn a whole group on or off. Changing one switches Coverage to **Custom**, starting from what is on now. Picking a level again sets the groups back to it.
- **Categories** has a page for each group, listing its sounds by what you hear, such as "Spellbook: turn page". Each has a checkbox and a **Play** button so you can hear it first. On the squishy hits page, all variants of a sound share one checkbox. Sounds marked **(quieter)** play at your Volume setting when the interface plays them or you do them yourself.
- **Your sounds** lists the sounds you added. Find more there by typing part of a name, such as tiger stand, or a file ID. Play a match to check it, tick it and add it. JustQuiet then offers the other files the game plays in its place. You can rename your sounds.
- **Sound recorder** helps you find a sound you can't name. Open its small window from Your sounds or press your own hotkey, let the sound play, then play back what was caught and tick the ones to quiet. The game does not tell addons which sounds it plays, so for spells, loot and creatures near you it lists the sounds they can make. Ambience and plain weapon swings never appear.
- **Reset all** brings back the defaults. Your own sounds stay.
- **Profiles** keeps several sets of settings, your own sounds included. Pick a different one for any character.
- **Share a profile** as text: copy it from the Profiles page and send it to someone, who pastes it in on theirs. It is always added as a new profile, so nothing is replaced.

### Quieter or silent?

JustQuiet plays a sound at your Volume setting wherever an addon can. That covers interface sounds and a few of your own actions. Most other sounds can only be switched off.

- **Quieter:** the quest log, spellbook and map opening and closing, turning pages, quest text writing out, countdown ticks (and talents on WoW Forever). Your own eating, drinking and skinning play quieter too, and the fishing cast and reel-in if you tick them.
- **Never muted unless you tick it:** the fishing cast, reel-in and bobber splash, since they tell you what your line is doing. Coverage and category checkboxes leave them alone. If you tick the bobber splash yourself, it still plays while you fish.
- **Listed but off unless you tick them:** mining, blacksmithing, alchemy and engineering, on the Tradeskills page.
- **Silent below 100%:** everything else, such as other players eating, drinking and fishing, emotes, picking up items and sounds in the world.

To get a silenced sound back, untick it or its category. Setting Volume to 100% brings them all back.

### Fishing

The **Fishing** page has options that apply only while you fish (a fishing pole in your hand or your line out), so your bite stands out. Coverage never turns them on; the Fishing checkbox turns them on together, or pick them one by one. An option you changed yourself keeps your choice.

- **Background sound while fishing** keeps the game's sound on while another window is in front, so you still hear your bite. While your line is out, music, ambience, dialog, emotes, pet sounds and error speech are silent, also with the game in front, because an addon cannot tell which window is in front. Effects such as nearby spells and footsteps still play.
- **Shore creatures** (crabs, frogs, turtles, fish, birds) silences their footsteps and idle sounds nearby. Their combat sounds still play.
- **Other splashing** silences splashes that can sound like a bite: characters and creatures wading or dropping into water, splashing water and bobbing buoys.
- **Waves and waterfalls** silences waves on the shore and waterfalls nearby.
- **Dock and boat creaks** silences creaking ropes, docks and boats nearby.
- **Turn down ambience** lowers the game's Ambience volume, which carries the sound of the water.
- **Turn down music** lowers the game's Music volume.

If a fishing helper addon's bar has a **Loud** button, it turns these options on and off while JustQuiet is on, so the two never change the same volumes.

A slider sets how loud ambience and music play while you fish. Your own volume settings are put back when you stop fishing. These options are in testing.

The page also lists the cast, reel-in and bobber splash. They tell you what your line is doing, so Coverage and the Fishing checkbox never mute them, and each carries a warning. Only their own checkboxes mute them.

### Commands

- **/jquiet** opens the options
- **/jquiet toggle** turns JustQuiet on or off
- **/jquiet add &lt;id&gt;** and **/jquiet remove &lt;id&gt;** add or remove sounds by file ID
- **/jquiet find &lt;name&gt;** looks up a sound's file ID by name
- **/jquiet play &lt;id&gt;** plays a sound
- **/jquiet list** shows the sounds you added
- **/jquiet status** shows your settings
- **/jquiet log** prints each sound as JustQuiet quiets it

### For addon authors

The sound list is a plain CSV in the GitHub repo at Data/sounds.csv. It is public domain (CC0), so you can use it in any project.

### Notes

- Your volume settings and all other sounds stay the same, unless you turn on the fishing options, which change some of the game's sound settings only while you fish.
- Removing JustQuiet? Untick **Enable JustQuiet** first. If you only disable it in the AddOns list, its sounds stay muted until you restart the game.
- Works on **Retail** and **WoW Forever**.
- Missing a sound? Leave a comment or open a GitHub issue and tell us what you were doing when you heard it.

### Credits

- Sound names: the community [wow-listfile](https://github.com/wowdev/wow-listfile).
- Which sounds the interface, spells, items and creatures can play: the game's own data tables, exported from [wago.tools](https://wago.tools).
- Embedded libraries: Ace3 by the Ace3 Development Team, and LibStub.

The full list is in the [README](https://github.com/wealdly/JustQuiet#credits). JustQuiet ships no game audio or images. World of Warcraft belongs to Blizzard Entertainment, which has no part in this addon.

## Source / Issues links

- Source: https://github.com/wealdly/JustQuiet
- Issues: https://github.com/wealdly/JustQuiet/issues

## License

GNU General Public License version 3 (GPLv3). The sound list (Data/sounds.csv) is CC0 1.0. The embedded Ace3 and LibStub libraries keep their own licenses.
