-- SPDX-License-Identifier: GPL-3.0-or-later
-- Copyright (C) 2026 wealdly
-- Curated sound presets. Each category lists FileDataIDs (WoW Forever build 1.60.1.71139,
-- names from the wowdev community listfile). tools/gen_kit_map.py reads the IDs below to
-- build KitMap_Retail.lua and KitMap_Forever.lua, so keep one "[id] = name," entry per line.
local _, ns = ...

-- default: whether the category is on for a new install. The volume slider applies to every
-- category that is on.
ns.CATEGORIES = {
    {
        key = "paper",
        label = "Paper, pages and writing",
        tooltip = "Page turns, quest log, talent and map panels, parchment, books and quill scratching.",
        default = true,
        files = {
            [567472] = "iabilitiesturnpagea",
            [567502] = "iabilitiesturnpageb",
            [567457] = "iabilitiesturnpagec",
            [567440] = "iabilitiesopena",
            [567496] = "iabilitiesclosea",
            [567504] = "iquestlogopena",
            [567508] = "iquestlogclosea",
            [567412] = "talentscreenopen",
            [567424] = "talentscreenclose",
            [567529] = "uminimapopen",
            [567515] = "uminimapclose",
            [567445] = "writequesta",
            [567503] = "writequestb",
            [567396] = "writequestc",
            [567562] = "pickupparchment_paper",
            [567556] = "putdownparchment_paper",
            [567545] = "pickupbook",
            [567548] = "putdownbook",
            [567615] = "usecrinklingpaper",
        },
    },
    {
        key = "rustle",
        label = "Rustling bags, cloth and leather",
        tooltip = "Picking up and putting down bags, cloth and leather, bag sorting and skinning.",
        default = true,
        files = {
            [567543] = "pickupbag",
            [567559] = "putdownbag",
            [567565] = "pickupcloth_leather01",
            [567571] = "putdowncloth_leather01",
            [1045703] = "ui_bagsorting_01",
            [567454] = "skinninga",
            [567494] = "skinningb",
            [567417] = "skinningc",
        },
    },
}
