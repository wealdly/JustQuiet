# Changelog

## [Unreleased]

## [1.11.0] - 2026-12-21

### Sounds

- **New Coverage levels: Low, Medium and High.** They replace Strongest triggers, Common triggers
  and Everything on the list, and are regrouped to follow studies of misophonia. This changes what
  you hear:
  - **Low** now includes nose, throat and breathing sounds.
  - **Medium**, the default, now includes ticking, clapping, whistling, paper and rustling.
  - **Tradeskills** moved to High. To keep them quiet on Medium, tick Tradeskills on the General page.
- **Sound recorder.** Can't name the sound that bothers you? Open the new recorder window, click the
  red button while the sound plays, then play back what it caught and tick what to quiet. You can set
  a hotkey for it on the Your sounds page or type `/jquiet record`. For spells, loot and
  creatures near you it lists the sounds they can make, because the game does not say which one it
  played. Ambience and plain weapon swings are never listed.

### Settings

- **Custom coverage.** Ticking or unticking a category switches Coverage to **Custom**. Picking a
  level sets the categories back to it. If you had already changed any categories, you start on
  Custom with the same categories on as before.
- **Profiles.** Keep several sets of settings, your own sounds included, and pick one for each
  character. Your current settings become the Default profile, which every character starts on.
- **Share a profile.** Copy a profile as text from the Profiles page and send it to someone. They
  paste it in as a new profile, so nothing of theirs is replaced.
- **About misophonia.** A new page explains the condition in a few lines, with tips for finding your
  settings and for playing with someone who has it.
- **Tidier page list.** The category pages now sit under Categories, and the list is wide enough
  for their names.
- **Wider volume sliders.** They now fill the page.

## [1.10.0] - 2026-12-20

### Sounds

- **Squishy hits and bleeding.** A new category silences weapons and claws striking flesh, and the
  bleeding and gore of abilities such as Rend, Gouge and Eviscerate. It is on at the default
  Coverage, so fights are quieter after this update. To hear those hits again, untick it on the
  General page. Each sound's variants share one checkbox.

### Settings

- **Tidier Your sounds page.** Each sound's buttons now stay on its own line. **Edit** opens a name
  box with **Remove** beside it.

## [1.9.0] - 2026-12-19

### Settings

- **Show Advanced Settings is gone.** The category pages and Your sounds are back in the list
  beside General, and Reset all is back on the General page. Your settings are unchanged.

- **Clearer options.** Tooltips and page texts are shorter and say what an option does. The Fishing
  page groups what it mutes nearby apart from the game volumes it turns down.

### Fishing

- **Background sound while fishing.** The option that keeps the game's sound on while another
  window is in front, so you still hear your bite, has a clearer name and now sits at the top of
  the Fishing page. While your line is out it also silences music, ambience, dialog, emotes, pet
  sounds and error speech, whether or not the game is in front. Your settings come back when the
  line is in.

### Sounds

- **Skyborne Elf yawn.** The male yawn joins Sighs, yawns and breathing on WoW Forever. The game files
  name it "bored", so it had been missed.

### Fixes

- Fixed a possible error at login with a fishing pole equipped.

## [1.8.1] - 2026-12-15

### Sounds

- **Cannibalize.** The Undead racial's eating sound joins Eating and chewing, so it is silenced by
  default.

## [1.8.0] - 2026-12-14

### Settings

- **Show Advanced Settings.** A new switch under Enable, off by default and shared by all
  your characters. With it off, JustQuiet's options are one short page: Enable, Volume,
  Coverage and the category checkboxes. Turn it on for the category pages, Your sounds and
  Reset all. Hidden options keep working as you set them, and `/jquiet add` still works.

## [1.7.0] - 2026-12-13

### Fishing

- **Shore creatures.** New options on the Fishing page silence the footsteps and idle
  sounds of crabs, frogs, turtles, fish and birds nearby while you fish. Their combat sounds
  still play. All of Fishing turns them on with the others.
- **Waves and waterfalls, dock and boat creaks.** Two more Fishing options silence these
  while you fish. Most of this noise plays as sound effects, so turning ambience down
  did not reach it.
- **Mute other splashing** now also covers splashing water and bobbing buoys.
- **Sound in background.** A new Fishing option keeps the game's sound on while another window
  is in front, so you still hear your bite. Your own setting comes back when you stop fishing.
- **Fishing lasts while you hold a fishing pole**, not only while your line is out, so the
  options stay on between casts.
- **Fishing helper loud button.** If your fishing helper addon's bar has a Loud button, it now
  turns JustQuiet's Fishing options on and off while JustQuiet is on. The two used to change
  the same volume settings, and a volume could stay changed after fishing.
- **Fishing sounds folded away.** The cast, reel-in and bobber splash rows now sit at the bottom of
  the Fishing page behind a button that shows them, with the bobber splash last.

### Options

- **Categories follow Coverage.** The category list now runs from the strongest triggers to the
  widest, the order Coverage adds them. Fishing comes last, set apart from the sound categories.
- **Fishing page grouped.** The options that silence sounds come first, then the game volumes.

## [1.6.0] - 2026-12-13

### Changed

- The short chat command is now **/jquiet**. **/jq** no longer opens JustQuiet, so it cannot clash with another addon that uses the same command. **/justquiet** still works.

## [1.5.0] - 2026-12-08

### Sounds

- **Tradeskills.** A new category for profession sounds. Cooking, tailoring, leatherworking,
  herbalism and sharpening stones are silenced at the default Coverage. Mining, blacksmithing,
  alchemy and engineering are listed too, and keep playing until you tick them.

## [1.4.0] - 2026-12-08

### Fishing

- **New Fishing page.** The fishing cast, reel-in and bobber splash move there from Dripping water.
- **Fishing sounds stay on.** They tell you what your line is doing, so Coverage and category checkboxes no longer silence them, and each row carries a warning. Tick one yourself to silence it.
- **Cut distractions while your line is out (in testing).** Three options help your own bite stand out. The Fishing checkbox turns on all three, or pick them one by one. Coverage never turns them on.
  - **Mute other splashing** silences characters and creatures wading through or dropping into water nearby.
  - **Turn down water and other ambience** lowers the game's Ambience volume.
  - **Turn down music** lowers the game's Music volume.
  - A slider sets how loud ambience and music play while you fish, never louder than your own setting. Your own settings come back when your line comes in, when you turn JustQuiet off or log out, or after a loading screen. If you move one of those sliders while fishing, your change stands.

### Languages

- **JustQuiet speaks your language.** Options, tooltips, chat messages, sound names and the AddOns list description follow your game language: German, French, Spanish, Brazilian Portuguese, Italian, Russian, Korean, and Simplified and Traditional Chinese. Sound pages sort by the translated names.
- **First translations.** Native speakers have not checked them yet. If a word reads oddly or differs from the game's own term, please leave a comment or open an issue.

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
