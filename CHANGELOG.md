# Changelog

## [Unreleased]

## [1.3.0] - 2026-12-07

### Your sounds

- **Find a sound by name.** On the Your sounds page, type part of a name, such as tiger stand, and matching sounds appear as you type. `/jq find` does the same in chat. The names load only when you search or add a sound there.
- **Try before you add.** Names and file IDs are listed with a Play button first. Tick the ones you want, then add them. Several file IDs can be typed at once.
- **Whole sounds, not single files.** After you add a sound, JustQuiet offers the other files the game plays in its place.
- **Rename your sounds.** Sounds you add show their file name, and you can give each your own name.
- **Already quieted sounds are marked.** A match JustQuiet already quiets says so and cannot be added twice.

### Options

- **Volume explains itself.** A line under the Volume slider says what your setting does right now.
- **Category sizes.** Each category checkbox shows how many sounds it holds.
- **Category checkbox on every page.** Each category page can turn its whole category on or off, so you no longer go back to General for it.

### Sounds

- **Tiger and saber cat idle growl.** The growl that tigers and saber cat mounts make while standing joins Sighs, yawns and breathing.

## [1.2.0] - 2026-12-06

### Sounds

- **Other players' fishing goes silent (in testing).** The fishing cast, reel-in and bobber splash join Dripping water. Other players' casts and reel-ins are silenced. The bobber splash is silenced too, except while your own line is out, so you still hear your bite.
- **Your own actions play quieter (in testing).** Your own eating, drinking and skinning now play at your Volume setting instead of going silent, and so do your fishing cast and reel-in. From other players they are silent.
- **Countdown tick (in testing).** The countdown tick joins Whistling, clapping and ticking and plays at your Volume setting.

## [1.1.0] - 2026-12-06

### Sounds

- **About 70 more sounds.** A new category, Whistling, clapping and ticking, covers the whistle and clap emotes, knuckle cracking and a ticking clock. Plates and cutlery in taverns join Eating. Warhorse breathing, blowing paper, ink and quill, rain drips and an air brake hiss join their categories.

### Options

- **Readable sound names.** Category pages list each sound by what you hear, such as "Spellbook: turn page" or "Blood Elf female: sigh", grouped under Interface and items, Characters, Creatures, World and Spells.
- **Quieter or silent, at a glance.** Sounds that play at your Volume setting when the interface plays them are marked **(quieter)**. The rest are silenced below 100%, and each sound's tooltip says which it is.
- **Greyed out when off.** With Enable JustQuiet unticked, the other options grey out.
- **AddOns menu.** JustQuiet is in the AddOns menu on the minimap.

## [1.0.0] - 2026-12-05

First release, for Retail and WoW Forever.

### Sounds

- **About 440 sounds** that commonly bother players with misophonia, in eight groups: eating, mouth sounds, nose and throat, breathing, paper, rustling, dripping water and hissing. Each client lists only the sounds it plays.
- **Quieter or silent.** Interface sounds such as the quest log, spellbook and map play at your chosen volume. Other sounds are silenced below 100%.

### Options

- **Coverage** picks how much of the list is used: Strongest triggers, Common triggers (the default) or Everything on the list.
- **Category checkboxes** add or remove a whole category on top of Coverage.
- **Category pages** list every sound in a category with its own checkbox and a **Play** button, so you can hear a sound before you decide.
- **Your sounds** takes any sound the list misses, by file ID. **/jq add** does the same.
- **Reset all** brings back the defaults and keeps your own sounds.
- Open the options with **/jq** or from Options > AddOns > JustQuiet.

### For addon authors

- The sound list is a public-domain CSV (Data/sounds.csv on GitHub) that any project can use.
