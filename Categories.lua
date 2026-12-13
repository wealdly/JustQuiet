-- SPDX-License-Identifier: GPL-3.0-or-later
-- Copyright (C) 2026 wealdly
-- Sound categories in display order: by Coverage level, then Fishing, which is not a kind of
-- sound but a helper for one activity. The sounds in each come from Data/sounds.csv (generated
-- into Sounds.lua). tier: the Coverage level that turns the category on. 1 = strongest
-- triggers in misophonia research, 2 = other common triggers, 3 = everything on the list,
-- 4 = never by Coverage, only by the category's own checkbox.
local _, ns = ...

ns.CATEGORIES = {
    {
        key = "eating",
        label = "Eating and chewing",
        tooltip = "Your eating sound, picking up and putting down food, biting and chewing, creatures eating, and plates and cutlery in taverns.",
        tier = 1,
    },
    {
        key = "mouth",
        label = "Drinking and mouth sounds",
        tooltip = "Your drinking sound, drinking brews and tea, licking, and the kiss emote for every race.",
        tier = 1,
    },
    {
        key = "nose",
        label = "Nose and throat",
        tooltip = "Sniffing and snorting, coughing, belching and vomiting.",
        tier = 2,
    },
    {
        key = "breath",
        label = "Sighs, yawns and breathing",
        tooltip = "The sigh and yawn emotes, character and creature breathing, and panting.",
        tier = 2,
    },
    {
        key = "tradeskill",
        label = "Tradeskills",
        tooltip = "Cooking, tailoring, leatherworking, herbalism and sharpening stones. Mining, blacksmithing, alchemy and engineering are listed too, but only their own checkboxes mute them.",
        tier = 2,
    },
    {
        key = "paper",
        label = "Paper, pages and writing",
        tooltip = "Page turns, the quest log, spellbook and map, parchment, books, and quill scratching while quest text writes out.",
        tier = 3,
    },
    {
        key = "rustle",
        label = "Rustling bags, cloth and leather",
        tooltip = "Picking up and putting down bags, cloth and leather, bag sorting and skinning.",
        tier = 3,
    },
    {
        key = "drip",
        label = "Dripping water",
        tooltip = "Water, oil and other drips in caves and buildings. Drips mixed into a whole cave's ambience are not included.",
        tier = 3,
    },
    {
        key = "hiss",
        label = "Hissing and steam",
        tooltip = "Steam vents and pipes, sizzling, fizzing, naga hisses and ambient whispering.",
        tier = 3,
    },
    {
        key = "hands",
        label = "Whistling, clapping and ticking",
        tooltip = "The whistle and clap emotes, knuckle cracking, a ticking clock and countdown ticks.",
        tier = 3,
    },
    {
        key = "fishing",
        label = "Fishing",
        tooltip = "Cuts distractions while you fish: other splashing, waves, creaking, shore creatures, ambience and music. The cast, reel-in and bobber splash are muted only by their own checkboxes.",
        tier = 4, -- it changes the game's own volume settings, so only its checkbox turns it on
    },
}
