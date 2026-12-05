# Changelog

## [Unreleased]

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
