-- SPDX-License-Identifier: GPL-3.0-or-later
-- Copyright (C) 2026 wealdly
-- Sound categories in display order: by Coverage level, then Fishing, which is not a kind of
-- sound but a helper for one activity. The sounds in each come from Data/sounds.csv (generated
-- into Sounds.lua). tier: the Coverage level that turns the category on (1 = Low, 2 = Medium,
-- 3 = High), or 4 = never by Coverage, only by the category's own checkbox. Why each category
-- sits where it does: Documentation/COVERAGE_LEVELS.md.
local _, ns = ...

ns.CATEGORIES = {
    {
        key = "eating",
        label = "Eating and chewing",
        tooltip = "Players and creatures eating, biting and chewing, food being picked up or put down, and tavern plates and cutlery.",
        tier = 1,
    },
    {
        key = "mouth",
        label = "Drinking and mouth sounds",
        tooltip = "Drinking, licking and the kiss emote.",
        tier = 1,
    },
    {
        key = "nose",
        label = "Nose and throat",
        tooltip = "Sniffing and snorting, coughing, belching and vomiting.",
        tier = 1,
    },
    {
        key = "breath",
        label = "Sighs, yawns and breathing",
        tooltip = "Sigh and yawn emotes, breathing and panting.",
        tier = 1,
    },
    {
        key = "hands",
        label = "Whistling, clapping and ticking",
        tooltip = "Whistle and clap emotes, knuckle cracking, clocks and countdown ticks.",
        tier = 2,
    },
    {
        key = "paper",
        label = "Paper, pages and writing",
        tooltip = "Page turns, books, the quest log, spellbook and map, and the quill as quest text writes out.",
        tier = 2,
    },
    {
        key = "rustle",
        label = "Rustling bags, cloth and leather",
        tooltip = "Moving bags, cloth and leather, sorting bags, and skinning.",
        tier = 2,
    },
    {
        key = "flesh",
        label = "Squishy hits and bleeding",
        tooltip = "Weapons striking flesh, and the bleeding and gore of abilities such as Rend and Gouge. Hits on metal, wood and other materials still play.",
        tier = 2,
        merged = true, -- hundreds of near-identical variants, so sounds sharing a label share a row
    },
    {
        key = "drip",
        label = "Dripping water",
        tooltip = "Drips in caves and buildings. Drips that are part of a cave's ambience still play.",
        tier = 3,
    },
    {
        key = "hiss",
        label = "Hissing and steam",
        tooltip = "Steam vents and pipes, sizzling, fizzing, naga hisses and ambient whispering.",
        tier = 3,
    },
    {
        key = "tradeskill",
        label = "Tradeskills",
        tooltip = "Cooking, tailoring, leatherworking, herbalism and sharpening stones. Mining, blacksmithing, alchemy and engineering are listed too, but muted only by their own checkboxes.",
        tier = 3,
    },
    {
        key = "fishing",
        label = "Fishing",
        tooltip = "Cut distractions while you fish: other splashing, waves, creaking, shore creatures, ambience and music.",
        tier = 4, -- it changes the game's own volume settings, so only its checkbox turns it on
    },
}
