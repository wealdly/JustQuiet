-- SPDX-License-Identifier: GPL-3.0-or-later
-- Copyright (C) 2026 wealdly
-- Quiets sounds that commonly trigger misophonia.
--
-- How a sound gets quieter: with the volume below 100%, every chosen file is muted. When the
-- interface asks for a sound kit through PlaySound, the original call is silent (its file is
-- muted), so the hook lifts that kit's muted files, replays the kit with a volume override and
-- mutes them again, all in the same instant. Sounds the game engine plays without PlaySound
-- (item pickup on the cursor, creatures) never reach the hook, so they stay silent instead. A few
-- of the player's own actions are the exception: see Action cues below.
local ADDON_NAME, ns = ...
ns.KIT_FILES = ns.KIT_FILES or {} -- a client without sound kit data: mute only
local ADDON_VERSION = C_AddOns and C_AddOns.GetAddOnMetadata(ADDON_NAME, "Version") or "dev"
-- Interface text. Locale.lua makes ns.L and the Locales files fill it for the game's language;
-- a text with no translation reads as itself.
local L = ns.L or setmetatable({}, { __index = function(_, key) return key end })

local MuteSoundFile = MuteSoundFile
local UnmuteSoundFile = UnmuteSoundFile
local C_Timer = C_Timer
local pcall = pcall
local pairs = pairs
local ipairs = ipairs
local type = type
local print = print
local tostring = tostring
local tonumber = tonumber

local PREFIX = "|cff00ff00JustQuiet|r"
local DEFAULT_VOLUME = 25
local DEFAULT_COVERAGE = 2
local COVERAGE_NAMES = { L["Low"], L["Medium"], L["High"], custom = L["Custom"] }
-- One line each: the options page cuts longer choices off.
local COVERAGE_CHOICES = {
    L["Low: eating, drinking, mouth, nose and breathing sounds"],
    L["Medium: adds ticking, paper, rustling and squishy hits"],
    L["High: adds dripping, hissing and tradeskills"],
    custom = L["Custom: only the categories you tick"],
}
local HELPER_TIER = 4 -- Fishing: Coverage never turns it on or off, and it is not part of Custom
-- Profiles hold the player's choices. What JustQuiet has changed in the game itself is shared
-- by all of them, so switching profiles or characters can still undo it.
local DB_DEFAULTS = {
    profile = {
        enabled = true, volume = DEFAULT_VOLUME, coverage = DEFAULT_COVERAGE, categories = {}, sounds = {},
        custom = {}, labels = {}, names = {}, fishing = { level = 0 },
    },
    global = { muted = {}, fishingSaved = {} },
}
local db -- the AceDB database, from PLAYER_LOGIN on

local fileLevel = {} -- fileID -> level (0..1) for files below 100%
local kitLevel = {}  -- soundKitID -> level for kits that play a muted file
local onClient = {}  -- fileID -> true when a sound kit on this client plays it
local soundInfo = {} -- fileID -> entry from ns.SOUNDS
local mutedByUs      -- fileID -> true, saved so a /reload can undo mutes the player removed
local fishingSaved   -- game sound setting -> what the player had before fishing changed it, saved
local ownCall = false
local replaying = false
-- The player is fishing while their own line is out or a fishing pole is in their main hand,
-- so the fishing options hold between casts instead of coming and going with every line.
local fishing, lineOut, holdingPole = false, false, false
local SyncHelperButton -- set with the fishing helper takeover below
-- The bobber splash. The game does not say whose bobber splashed, so these are left to play
-- while the player fishes, to keep the bite audible, and are muted otherwise.
local WHILE_FISHING = { [568970] = true, [569044] = true, [569285] = true, [569816] = true }
-- Fishing sounds that tell the player what their line is doing: the cast, the reel-in and the
-- bobber splash. Neither Coverage nor a category checkbox ever mutes them, only their own.
local OWN_CHECKBOX = { [569807] = true, [3610663] = true, [3610665] = true, [569808] = true }
for fileID in pairs(WHILE_FISHING) do OWN_CHECKBOX[fileID] = true end
-- The fishing sounds above carry a warning on their row.
local WARNED = {}
for fileID in pairs(OWN_CHECKBOX) do WARNED[fileID] = true end
-- Tradeskill sounds that are listed but off unless their own checkbox is ticked: mining,
-- blacksmithing, alchemy and engineering.
for _, fileID in ipairs({ 569801, 569811, 569792, 569794, 569821, 569814, 569822, 569799, 569809,
    569819, 569820, 569793, 569802, 569812, 569823 }) do
    OWN_CHECKBOX[fileID] = true
end
-- Splashes that are easy to take for a bite: characters and creatures wading through shallow
-- water or dropping into it. Muted only while the player fishes, and only if they ask.
local SPLASH_FILES = {
    540249, 540250, 540251, 540252, 540253, 540254, 540255, 540256, 540257, 540258, 540259,
    540260, 540261, 540262, 540263, -- wading footsteps
    540231, 540232, 540233,         -- entering water
    -- splashing water and bobbing buoys placed in the world
    565760, 565900, 566209, 566262, 1020191, 1020192, 1020193, 1020194, 1020195, 1020196,
    1020197, 1020198, 1020199, 1020200,
}
-- Water and boat noise around fishing spots: waves, waterfalls and creaking ropes, docks and boats.
-- Most of it plays as sound effects, so turning the Ambience volume down does not reach it.
local NOISE_FILES = {
    waves = {
        565772, 566653, 566760, 567236, 567237, 567249, 567252, 567260, 567263, 567264,
        567267, 567268, 567269, 839242, 839955, 839957, 839959, 839961, 839963, 839965,
        839967, 839969, 839971, 839973, 3720485, 3720487, 3720489, 3720491, 3720493, 4217116,
        4217118, 4217120, 4217142, 4217144, 4217146, 5163499, 5163501, 5163503, 5746498, 5746500,
        5746502, 5746504, 6788140, 6788142, 6788144, 6788146, 6788148, 6788150, 6788152, 6788154,
        6788156, 6788158, 6788462, 6788464, 6788466, 6788468, 6788470, 6788472, 6788474, 6788476,
        6788478, 6788480, 6788782, 6788784, 6788786, 6788788, 6788790, 6788792, 6788794, 6788796,
        6788798, 6788800,
    },
    creaks = {
        565935, 565937, 566058, 566282, 566825, 595496, 596501, 597254, 597446, 597503,
        615573, 615575, 615577, 615579, 615581, 615583, 615585, 1839265, 1839266, 1839267,
        1839268, 1839269, 1839270, 1839271, 1839272, 1839273, 1888875, 1888876, 1888877, 1888878,
        1888879, 1888880, 1888881, 1888882, 1888883, 1888884, 1888885, 1888886, 1888893, 1888894,
    },
}
-- Shore creatures' footsteps and idle sounds, which mask the bite. Their combat and alert
-- sounds are left alone. Muted only while the player fishes, and only if they ask.
local SHORE_KEYS = { "crabs", "frogs", "turtles", "fish", "birds" }
local SHORE_NAMES = { crabs = L["Crabs"], frogs = L["Frogs"], turtles = L["Turtles"], fish = L["Fish"],
    birds = L["Birds"] }
local SHORE_FILES = {
    crabs = {
        546425, 546427, 546430, 546434, 4683209, 4683213, 4683215, 4683217, 4683219, 4683221,
        4683223, 4683225, 4683227, 4683229, 4683231, 4683233, 4683235, 4683237, 4683239, 4683241,
        4683243, 4683245, 4683247, 4683593, 4683595, 4683597, 4683599, 4683601, 4683603, 4683605,
        4683607, 4683609, 4683611, 4683613, 4683615, 4683617, 4683619, 4683621, 4683624, 4683626,
        4683628, 4683630, 4683633, 4683688, 4683690, 4683692, 4683694, 4683696, 4683698, 4683700,
        4683702, 4683704, 4683706, 4683708, 4686108, 4686110, 4686112, 4686114, 4686116, 4686118,
        4686120, 4686122, 4686124, 4686126, 4686128, 4686130, 4686287, 4686289, 4686291, 4686293,
        4686295, 4686297, 4686299, 4686301, 4686303, 4686305, 4686307, 4686309, 4686311, 4686313,
        4686315, 4686317, 4686319, 4686321, 4686323, 4686325, 4688321, 4688323, 4688325, 4688327,
        4688329, 4688331, 4688333, 4688335, 4688337, 4688339, 4688341, 4688343, 4688345,
    },
    frogs = {
        549325, 549326, 549327, 565614, 566006, 566428, 566569, 566949,
    },
    turtles = {
        4699083, 4699085,
    },
    fish = {
        540098, 540103, 540165, 540184, 5569132, 5569134, 5569136, 5569138, 5569140, 5569185,
        5569187, 5569189, 5569191, 5569193, 5569195, 5569197, 5569199, 5569478, 5569480, 5569482,
        5569484,
    },
    birds = {
        1067029, 1067030, 1067031, 1067032, 1067033, 1067034, 1067035, 1067036, 1067037, 1067038,
    },
}
-- Game sound settings changed while the player fishes: Ambience (which carries the sound of the
-- water) and Music are turned down, and sound in the background is turned on. With that on, all
-- but the effects channel, which carries the bite, is silent while the line is out. An addon
-- cannot tell whether the game window is in front, so this holds in both cases. Music and
-- ambience go by volume because switching them off and on restarts the zone music every cast.
-- What the player had is kept in fishingSaved until it is put back, so a game that
-- closes mid-cast is repaired at the next login.
local FISHING_CVARS = { ambience = "Sound_AmbienceVolume", music = "Sound_MusicVolume",
    background = "Sound_EnableSoundWhenGameIsInBG", dialog = "Sound_DialogVolume",
    emotes = "Sound_EnableEmoteSounds", pets = "Sound_EnablePetSounds",
    speech = "Sound_EnableErrorSpeech" }

local function ReadVolume(cvar)
    local get = GetCVar
    if C_CVar and C_CVar.GetCVar then get = C_CVar.GetCVar end
    if not get then return nil end
    local ok, value = pcall(get, cvar)
    if not ok or (issecretvalue and issecretvalue(value)) then return nil end
    return tonumber(value)
end

local function WriteVolume(cvar, value)
    local set = SetCVar
    if C_CVar and C_CVar.SetCVar then set = C_CVar.SetCVar end
    if set then pcall(set, cvar, tostring(value)) end
end

for _, files in pairs(ns.KIT_FILES) do
    for _, fileID in ipairs(files) do onClient[fileID] = true end
end
-- Files in a kit the interface plays by name (a SOUNDKIT constant) reach the PlaySound hook, so
-- they can play quieter. Everything else is played by the game engine and can only be silenced.
local playsQuieter = {}
if type(SOUNDKIT) == "table" then
    for _, kit in pairs(SOUNDKIT) do
        local files = ns.KIT_FILES[kit]
        if files then
            for _, fileID in ipairs(files) do playsQuieter[fileID] = true end
        end
    end
end
-- Sound names are translated here, once. The list comes sorted by page group and English name;
-- in another language it is sorted again by the translated name, keeping each group together.
local relabelled = false
for i, entry in ipairs(ns.SOUNDS) do
    soundInfo[entry[1]] = entry
    local label = L[entry[3]]
    if label ~= entry[3] then
        entry[3] = label
        relabelled = true
    end
    entry.index = i
end
if relabelled then
    table.sort(ns.SOUNDS, function(a, b)
        if a[4] ~= b[4] then return a[4] < b[4] end
        if a[3] ~= b[3] then return a[3] < b[3] end
        return a.index < b.index
    end)
end
local categoryByKey = {}
for _, cat in ipairs(ns.CATEGORIES) do
    categoryByKey[cat.key] = cat
    cat.label, cat.tooltip = L[cat.label], L[cat.tooltip]
end
for i, name in ipairs(ns.SOUND_GROUPS or {}) do ns.SOUND_GROUPS[i] = L[name] end

-- A listed sound this client actually plays (kit data decides; without it, assume yes).
local function OnThisClient(fileID)
    return onClient[fileID] ~= nil or next(ns.KIT_FILES) == nil
end

-- The current profile. Nil until login, and never kept by a caller past a profile switch.
local function GetSettings()
    return db and db.profile
end

local function SetFileMuted(fileID, mute)
    ownCall = true
    if mute then MuteSoundFile(fileID) else UnmuteSoundFile(fileID) end
    ownCall = false
end

-- A Coverage level turns categories on by tier; on Custom, and for Fishing, the category
-- checkboxes decide. A per-sound choice overrides its category.
local function CoverageIncludes(cat)
    local s = GetSettings()
    if s.coverage == "custom" or cat.tier == HELPER_TIER then return s.categories[cat.key] == true end
    return cat.tier <= s.coverage
end

local function IsCategoryOn(key)
    local choice = GetSettings().categories[key]
    if choice ~= nil then return choice end
    local cat = categoryByKey[key]
    return cat ~= nil and CoverageIncludes(cat)
end

-- What a sound does when the player has not chosen for it. The fishing and tradeskill sounds in
-- OWN_CHECKBOX are muted only by their own checkbox.
local function DefaultOn(fileID)
    if OWN_CHECKBOX[fileID] then return false end
    local entry = soundInfo[fileID]
    return entry ~= nil and IsCategoryOn(entry[2])
end

local function IsSoundOn(fileID)
    local choice = GetSettings().sounds[fileID]
    if choice ~= nil then return choice end
    return DefaultOn(fileID)
end

-- Change the chosen game sound settings while the player fishes, and put them back afterwards.
local function FishingOption(key)
    local value = GetSettings().fishing[key]
    if value ~= nil then return value end
    return IsCategoryOn("fishing")
end

-- wrote: the level JustQuiet last set, per volume. If the game's value no longer matches it, the
-- player moved the slider during the cast: their choice stands, and nothing is put back.
local wrote, playerTook = {}, {}

-- The value a game sound setting takes right now, or nil to leave it as the player has it.
local function FishingValue(key, level)
    local background = FishingOption("background")
    if key == "background" then return background and 1 or nil end
    if background and lineOut then return 0 end
    if (key == "ambience" or key == "music") and FishingOption(key) then return level / 100 end
end

local function ApplyFishingVolumes(s)
    if not s then return end -- before login
    local active = s.enabled and fishing
    if not fishing then
        for key in pairs(playerTook) do playerTook[key] = nil end
    end
    for key, cvar in pairs(FISHING_CVARS) do
        local saved = fishingSaved[key]
        local level = active and FishingValue(key, s.fishing.level)
        if level and not playerTook[key] then
            local now = ReadVolume(cvar)
            if wrote[key] ~= nil and now ~= nil and math.abs(now - wrote[key]) > 0.005 then
                playerTook[key] = true
                fishingSaved[key], wrote[key] = nil, nil
            else
                if saved == nil and now ~= nil then
                    saved = now
                    fishingSaved[key] = now
                end
                if saved ~= nil then
                    -- never louder than the player had it
                    if key ~= "background" and level > saved then level = saved end
                    if now ~= level then WriteVolume(cvar, level) end
                    wrote[key] = level
                end
            end
        elseif saved ~= nil and not playerTook[key] then
            local now = ReadVolume(cvar)
            local moved = wrote[key] ~= nil and now ~= nil and math.abs(now - wrote[key]) > 0.005
            if not moved then WriteVolume(cvar, saved) end
            fishingSaved[key], wrote[key] = nil, nil
        end
    end
end

-- Recompute levels from settings and bring the client's mutes in line with them.
local function ApplyMutes()
    local s = GetSettings()
    if not (s and mutedByUs) then return end -- before login has set up the settings; it applies them itself
    ApplyFishingVolumes(s)
    for k in pairs(fileLevel) do fileLevel[k] = nil end
    for k in pairs(kitLevel) do kitLevel[k] = nil end

    local volume = (s.volume or 100) / 100
    if s.enabled and volume < 1 then
        for _, entry in ipairs(ns.SOUNDS) do
            local fileID = entry[1]
            if OnThisClient(fileID) and IsSoundOn(fileID) and not (fishing and WHILE_FISHING[fileID]) then
                fileLevel[fileID] = volume
            end
        end
        for fileID, on in pairs(s.custom) do
            if on then fileLevel[fileID] = volume end
        end
    end
    if s.enabled and fishing then
        if FishingOption("splashes") then
            for _, fileID in ipairs(SPLASH_FILES) do fileLevel[fileID] = 0 end
        end
        for key, files in pairs(NOISE_FILES) do
            if FishingOption(key) then
                for _, fileID in ipairs(files) do fileLevel[fileID] = 0 end
            end
        end
        for _, key in ipairs(SHORE_KEYS) do
            if FishingOption(key) then
                for _, fileID in ipairs(SHORE_FILES[key]) do fileLevel[fileID] = 0 end
            end
        end
    end

    if SyncHelperButton then SyncHelperButton() end

    for fileID in pairs(mutedByUs) do
        if not fileLevel[fileID] then
            SetFileMuted(fileID, false)
            mutedByUs[fileID] = nil
        end
    end
    for fileID in pairs(fileLevel) do
        SetFileMuted(fileID, true)
        mutedByUs[fileID] = true
    end

    -- Replay a kit only when every listed file in it is muted. If the player left one of its
    -- files on, the game may pick that file at full volume, and a replay on top would play a
    -- second sound; the kit's muted files then simply stay silent.
    for kit, files in pairs(ns.KIT_FILES) do
        local level
        for _, fileID in ipairs(files) do
            local l = fileLevel[fileID]
            if l == nil then
                level = nil
                break
            end
            if level == nil or l < level then level = l end
        end
        kitLevel[kit] = level
    end
end

-- Mute again only what is ours; another addon may lift a shared file it also muted.
local function ReassertMutes()
    for fileID in pairs(fileLevel) do SetFileMuted(fileID, true) end
end

-- Lift our mutes on files, run play(), mute them again, all in one instant.
local function WithFilesUnmuted(files, play)
    replaying = true
    for _, fileID in ipairs(files) do
        if fileLevel[fileID] then SetFileMuted(fileID, false) end
    end
    pcall(play)
    for _, fileID in ipairs(files) do
        if fileLevel[fileID] then SetFileMuted(fileID, true) end
    end
    replaying = false
end

local function Replay(kit, forceNoDuplicates, volumeOverride)
    local level = kitLevel[kit]
    if db and db.global.log then
        local text = "unchanged"
        if level then text = tostring(level * 100) .. "%" end
        print(PREFIX .. " kit " .. tostring(kit) .. " -> " .. text)
    end
    if not level or level <= 0 then return end
    if not (C_Sound and C_Sound.PlaySoundWithOptions) then return end

    local volume = level
    if type(volumeOverride) == "number" then volume = volume * volumeOverride end
    WithFilesUnmuted(ns.KIT_FILES[kit], function()
        C_Sound.PlaySoundWithOptions({
            soundKitID = kit,
            forceNoDuplicates = forceNoDuplicates and true or false,
            volumeOverride = volume,
        })
    end)
end

-- Play one sound so the player can judge it. A click on Play means the player wants to hear
-- it, so it plays the file itself at the game's volume: playing it through its sound kit
-- would let the game pick another of the kit's files at random.
local function Preview(fileID)
    local played, handle
    WithFilesUnmuted({ fileID }, function() played, handle = PlaySoundFile(fileID, "SFX") end)
    if db and db.global.log then
        print(PREFIX .. " play " .. tostring(fileID) .. " -> " .. tostring(played) .. " " .. tostring(handle))
    end
    return played and true or false
end

hooksecurefunc("PlaySound", function(kit, _, forceNoDuplicates, _, _, volumeOverride)
    -- Secure callers may pass a secret kit ID (Retail); a tainted hook cannot use it as a key.
    if issecretvalue and issecretvalue(kit) then return end
    if replaying or not ns.KIT_FILES[kit] then return end
    Replay(kit, forceNoDuplicates, volumeOverride)
end)

-- An addon calling the global UnmuteSoundFile on one of our files: mute it again.
hooksecurefunc("UnmuteSoundFile", function(fileID)
    if ownCall or not fileLevel[fileID] then return end
    SetFileMuted(fileID, true)
end)

-- Action cues ---------------------------------------------------------------------------
-- The game engine plays these sounds itself, so the PlaySound hook never sees them. For the
-- player's own action a spellcast event marks the moment, and the sound's kit is replayed at
-- the chosen level instead of staying silent. Other players' stay silent: a replay has no
-- position in the world, so theirs would sound as if it came from the player. Spells are
-- matched by name, read from one known spell ID, because every food, rank and expansion has
-- its own ID. The first listed file this client plays picks the kit.
local ACTION_CUES = {
    { event = "UNIT_SPELLCAST_SUCCEEDED", spells = { 433, 44166, 170906 }, files = { 567525 } }, -- Food, Refreshment, Food & Drink
    { event = "UNIT_SPELLCAST_SUCCEEDED", spells = { 430 }, files = { 567492 } },                -- Drink
    { event = "UNIT_SPELLCAST_START", spells = { 8613 }, files = { 567454 } },                   -- Skinning
    { event = "UNIT_SPELLCAST_CHANNEL_START", spells = { 7620 }, files = { 3610663, 569807 } },  -- Fishing
}
local FISHING_SPELL = 7620
local cueKit = {}    -- event -> spell name -> soundKitID
local ownAction = {} -- fileID -> true for files replayed on the player's own action
local fishingName    -- the Fishing spell's name on this client

local function SpellName(spellID)
    local ok, name
    if C_Spell and C_Spell.GetSpellName then
        ok, name = pcall(C_Spell.GetSpellName, spellID)
    elseif GetSpellInfo then
        ok, name = pcall(GetSpellInfo, spellID)
    end
    if not ok or (issecretvalue and issecretvalue(name)) then return nil end
    if type(name) == "string" then return name end
end

-- The kit to replay for a file: the one with the fewest listed files (lowest ID on a tie), so
-- the game has the least to choose between.
local function KitForFile(fileID)
    local best, bestCount
    for kit, files in pairs(ns.KIT_FILES) do
        for _, id in ipairs(files) do
            if id == fileID then
                local count = #files
                if not best or count < bestCount or (count == bestCount and kit < best) then
                    best, bestCount = kit, count
                end
                break
            end
        end
    end
    return best
end

local function BuildActionCues()
    fishingName = SpellName(FISHING_SPELL)
    for _, cue in ipairs(ACTION_CUES) do
        local kit
        for _, fileID in ipairs(cue.files) do
            kit = KitForFile(fileID)
            if kit then break end
        end
        if kit then
            local names = cueKit[cue.event]
            if not names then
                names = {}
                cueKit[cue.event] = names
            end
            local found = false
            for _, spellID in ipairs(cue.spells) do
                local name = SpellName(spellID)
                if name then
                    names[name] = kit
                    found = true
                end
            end
            if found then
                for _, fileID in ipairs(ns.KIT_FILES[kit]) do ownAction[fileID] = true end
            end
        end
    end
end

local WEAPON_CLASS = Enum and Enum.ItemClass and Enum.ItemClass.Weapon or 2
local FISHING_POLE = Enum and Enum.ItemWeaponSubclass and Enum.ItemWeaponSubclass.Fishingpole or 20

local function HoldsFishingPole()
    local ok, itemID = pcall(GetInventoryItemID, "player", INVSLOT_MAINHAND or 16)
    if not ok or itemID == nil or (issecretvalue and issecretvalue(itemID)) then return false end
    if not (C_Item and C_Item.GetItemInfoInstant) then return false end
    local _, _, _, _, _, classID, subClassID = C_Item.GetItemInfoInstant(itemID)
    return classID == WEAPON_CLASS and subClassID == FISHING_POLE
end

local function UpdateFishing()
    local value = lineOut or holdingPole
    if fishing == value then return end
    fishing = value
    ApplyMutes()
end

local function SetFishing(value)
    if lineOut == value then return end
    lineOut = value
    if fishing and holdingPole then
        ApplyFishingVolumes(GetSettings()) -- still fishing: only the game's volumes follow the line
    else
        UpdateFishing()
    end
end

local function UpdateFishingPole()
    holdingPole = HoldsFishingPole()
    UpdateFishing()
end

-- A spellcast event for the player. Other units are ignored.
local function OnPlayerSpell(event, unit, spellID)
    -- A secret value may not be compared or tested, so each is checked before it is used.
    if issecretvalue and issecretvalue(unit) then return end
    if unit ~= "player" then return end
    if event == "UNIT_SPELLCAST_CHANNEL_STOP" then
        SetFishing(false) -- any channel ending: the line is in. The spell is not needed.
        return
    end
    if spellID == nil or (issecretvalue and issecretvalue(spellID)) then return end
    local name = SpellName(spellID)
    if not name then return end
    if event == "UNIT_SPELLCAST_CHANNEL_START" then SetFishing(name == fishingName) end
    local names = cueKit[event]
    local kit = names and names[name]
    if kit then Replay(kit) end
end

-- Options -------------------------------------------------------------------------------
-- Built with AceConfig, as in JustAC and JustJunk. AddToBlizOptions draws a canvas page and
-- registers no Settings entries. That matters: on a mouse click an action button looks up
-- "lockActionBars" by walking every registered Setting, and an addon's entry in that walk
-- taints the click, so the game blocks the action.

local OPTIONS_NAME = "JustQuiet"
local optionsTable
local ProfileChanged -- set below, after the option pages it rebuilds

local function OnOff(v)
    if v then return "|cff00ff00" .. L["on"] .. "|r" end
    return "|cffff0000" .. L["off"] .. "|r"
end

local function GetAceLib(name)
    if not LibStub then return nil end
    return LibStub(name, true)
end

-- Redraw an open options page; derived checkboxes follow Coverage and categories.
local function RefreshControls()
    local registry = GetAceLib("AceConfigRegistry-3.0")
    if registry and optionsTable then registry:NotifyChange(OPTIONS_NAME) end
end

-- Changes can arrive in bursts (Reset clears a whole list): apply once per frame. The open
-- page needs no redraw here: AceConfigDialog redraws it after every click, and the checkboxes
-- read their values from the settings, not from the mutes.
local applyPending = false
local function RequestApply()
    if applyPending then return end
    applyPending = true
    C_Timer.After(0, function()
        applyPending = false
        ApplyMutes()
        ns.RefreshRecorder() -- its window can be open beside the options
    end)
end

local QUIETER_WORD = "|cff80c0ff" .. L["(quieter)"] .. "|r"
local QUIETER_TAG = "  " .. QUIETER_WORD

local function SoundLabel(fileID, name)
    local label = name or (L["Sound %d"]:format(fileID))
    if playsQuieter[fileID] or ownAction[fileID] then label = label .. QUIETER_TAG end
    if WARNED[fileID] then label = label .. "  |cffff8040" .. L["(warning)"] .. "|r" end
    return label
end

local function SoundTooltip(fileID, fileName)
    local tooltip = L["Sound file %d"]:format(fileID)
    if fileName then tooltip = tooltip .. " (" .. fileName .. ")" end
    tooltip = tooltip .. ".\n\n"
    if WHILE_FISHING[fileID] then
        tooltip = tooltip .. "|cffff8040" .. L["Warning: the bobber splash is how you hear a bite."] .. "|r\n\n" .. L["Silent unless you are fishing."]
    elseif WARNED[fileID] then
        tooltip = tooltip .. "|cffff8040" .. L["Warning: this sound tells you what your line is doing."] .. "|r\n\n"
    end
    if playsQuieter[fileID] then
        tooltip = tooltip .. L["Plays at your Volume setting."]
    elseif ownAction[fileID] then
        tooltip = tooltip .. L["Your own plays at your Volume setting. Other players' are silent."]
        if not WARNED[fileID] then
            tooltip = tooltip .. "\n\n|cffffd100" .. L["In testing:"] .. "|r " .. L["This may play late, twice or not at all."]
        end
    elseif not WHILE_FISHING[fileID] then
        tooltip = tooltip .. L["Silent below 100% Volume."]
    end
    if OWN_CHECKBOX[fileID] then tooltip = tooltip .. " " .. L["Only this checkbox mutes it."] end
    return tooltip
end

local function IsDisabled()
    return not GetSettings().enabled
end

-- Shown at the top of a page only while JustQuiet is off, to explain its greyed controls.
local function OffNote()
    return {
        type = "description", order = 0.5, fontSize = "medium",
        name = "|cffffd100" .. L["JustQuiet is off."] .. "|r " .. L["Turn on Enable JustQuiet on the General page to change these."] .. "\n ",
        hidden = function() return not IsDisabled() end,
    }
end

-- Name index ----------------------------------------------------------------------------
-- Sound names live in a companion folder the game loads only on demand: an index is several
-- megabytes, and only searching, adding and the sound recorder need it. Each client has its own
-- folder and only ever loads that one. It sets the global JustQuietNames. Its contents for the
-- recorder are described in Recorder.lua. names is one long string: "@folder" lines, each followed by
-- "file name;fileID" lines. families has one ",id,id," line per set of files a sound kit
-- chooses between. Both are searched with plain finds, so no tables are built.
local NAMES_ADDON
if WOW_PROJECT_ID ~= nil and WOW_PROJECT_ID == WOW_PROJECT_CAMELOT then
    NAMES_ADDON = "JustQuiet_Names_Forever"
elseif WOW_PROJECT_ID ~= nil and WOW_PROJECT_ID == WOW_PROJECT_MAINLINE then
    NAMES_ADDON = "JustQuiet_Names_Retail"
end
local MAX_RESULTS = 25
local NAME_REACH = 160 -- longer than any file name in the index
local namesTried = false

-- The index if it is already loaded. Never loads it: login and plain adds stay cheap.
local function LoadedNames()
    local data = JustQuietNames
    if type(data) == "table" and type(data.names) == "string" and type(data.families) == "string" then
        return data
    end
end

-- The index, loading it on first use. nil when the folder is missing or switched off.
local function Names()
    local data = LoadedNames()
    if data or namesTried then return data end
    namesTried = true
    local loadAddOn = LoadAddOn
    if C_AddOns and C_AddOns.LoadAddOn then loadAddOn = C_AddOns.LoadAddOn end
    if loadAddOn and NAMES_ADDON then pcall(loadAddOn, NAMES_ADDON) end
    return LoadedNames()
end

-- The file name of a sound, or nil when the index is not loaded or does not know it.
local function NameOf(fileID)
    local data = LoadedNames()
    if not data then return nil end
    local at = string.find(data.names, ";" .. fileID .. "\n", 1, true)
    if not at then return nil end
    local from = at - NAME_REACH
    if from < 1 then from = 1 end
    return string.match(string.sub(data.names, from, at - 1), "([^\n]*)$")
end

-- Sounds whose file name, or the folder the file sits in, holds every word typed. Folders
-- higher up do not count: "eat" would match everything under "creature". Returns the first
-- MAX_RESULTS as { id, label, folder } and the total count.
--
-- The index is too long to walk line by line while someone types, so this jumps from one
-- occurrence of the longest word to the next and looks only at the lines it lands on. A hit in
-- a folder's own name makes every file in that folder a candidate.
local function FindByName(query)
    local words, found, total = {}, {}, 0
    for word in string.gmatch(strlower(query or ""), "%S+") do words[#words + 1] = word end
    local data = Names()
    if #words == 0 or not data then return found, total end
    local names = data.names
    local size = #names
    if string.byte(names) ~= 64 then return found, total end -- "@": the index opens with a folder
    local find, sub, byte = string.find, string.sub, string.byte
    local longest = words[1]
    for i = 2, #words do
        if #words[i] > #longest then longest = words[i] end
    end

    -- The folder block around a position: its path, its own (last) name, where its files
    -- start and where the next folder line starts.
    local folder, own, filesFrom, nextBlock = "", "", 1, 1
    local function EnterBlock(at)
        while nextBlock <= at do
            local lineEnd = find(names, "\n", nextBlock, true) or (size + 1)
            folder = sub(names, nextBlock + 1, lineEnd - 1)
            own = string.match(folder, "([^/]*)$")
            filesFrom = lineEnd + 1
            local nextAt = find(names, "\n@", lineEnd, true)
            if nextAt then nextBlock = nextAt + 1 else nextBlock = size + 1 end
        end
    end
    local function Check(line)
        local name, id = string.match(line, "^(.*);(%d+)$")
        if not name then return end
        local key = own .. "/" .. name
        for i = 1, #words do
            if not find(key, words[i], 1, true) then return end
        end
        total = total + 1
        if total <= MAX_RESULTS then
            found[total] = { id = tonumber(id), label = name, folder = folder }
        end
    end

    local pos = 1
    while pos <= size do
        local at = find(names, longest, pos, true)
        if not at then break end
        EnterBlock(at)
        if at < filesFrom then
            -- In a folder line. Its own name: check every file in it. Higher up: no match.
            if find(own, longest, 1, true) then
                for line in string.gmatch(sub(names, filesFrom, nextBlock - 1), "[^\n]+") do
                    Check(line)
                end
                pos = nextBlock
            else
                pos = filesFrom
            end
        else
            local from = at
            while from > filesFrom and byte(names, from - 1) ~= 10 do from = from - 1 end
            local lineEnd = find(names, "\n", at, true) or (size + 1)
            Check(sub(names, from, lineEnd - 1))
            pos = lineEnd + 1
        end
    end
    return found, total
end

-- The other files the game may play in place of this one: its smallest sound kit.
local function FamilyOf(fileID)
    local ids = {}
    local data = LoadedNames()
    if not data then return ids end
    local key, best = "," .. fileID .. ",", nil
    for line in string.gmatch(data.families, "[^\n]+") do
        if string.find(line, key, 1, true) and (not best or #line < #best) then best = line end
    end
    if best then
        for id in string.gmatch(best, "%d+") do
            id = tonumber(id)
            if id ~= fileID then ids[#ids + 1] = id end
        end
    end
    return ids
end

-- What to call a sound the player added: their own name for it, else its file name, which was
-- saved when it was added so that showing it never needs the index.
local function CustomName(fileID)
    local s = GetSettings()
    return s.labels[fileID] or s.names[fileID]
end

-- A sound JustQuiet already handles: one of the player's own, or a listed one that is on.
local function IsCovered(fileID)
    if GetSettings().custom[fileID] == true then return true end
    return soundInfo[fileID] ~= nil and OnThisClient(fileID) and IsSoundOn(fileID)
end

-- A listed sound this game client never plays: adding it would change nothing.
local function NotPlayedHere(fileID)
    return soundInfo[fileID] ~= nil and not OnThisClient(fileID)
end

-- Shared by /jquiet add and the Your sounds page. Returns a message for the player.
local function AddSound(id)
    local s = GetSettings()
    local entry = soundInfo[id]
    if entry and not OnThisClient(id) then
        return L["%d is listed but not used on this game client."]:format(id)
    elseif entry then
        s.sounds[id] = true
        return L["%d is already listed (%s); it is now on."]:format(id, entry[3])
    end
    s.custom[id] = true
    local name = NameOf(id)
    if name then
        s.names[id] = name
        return L["Added %d (%s)."]:format(id, name)
    end
    return L["Added %d."]:format(id)
end

local function RemoveSound(id)
    local s = GetSettings()
    if s.custom[id] ~= nil then
        s.custom[id] = nil
        s.labels[id] = nil
        s.names[id] = nil
        return L["Removed %d from your sounds."]:format(id)
    elseif soundInfo[id] then
        s.sounds[id] = false
        return L["%d is now left alone."]:format(id)
    end
    return L["%d is not on any list."]:format(id)
end

-- File IDs typed as text, separated by spaces or commas. Returns nil when any part is not one.
local function ParseIDs(text)
    local ids, seen = {}, {}
    for token in string.gmatch(text or "", "[^%s,;]+") do
        local id = string.match(token, "^%d+$") and tonumber(token)
        if not id or id <= 0 or id >= 2 ^ 31 or id ~= math.floor(id) then return nil end
        if not seen[id] then
            seen[id] = true
            ids[#ids + 1] = id
        end
    end
    if #ids == 0 then return nil end
    return ids
end

-- Custom starts from the categories that are on now, so moving to it changes nothing by itself.
local function StartCustom(s)
    if s.coverage == "custom" then return end
    for _, cat in ipairs(ns.CATEGORIES) do
        if cat.tier ~= HELPER_TIER then s.categories[cat.key] = CoverageIncludes(cat) or nil end
    end
    s.coverage = "custom"
end

local function SetCoverage(value)
    local s = GetSettings()
    if value == "custom" then
        StartCustom(s)
    else
        for _, cat in ipairs(ns.CATEGORIES) do
            if cat.tier ~= HELPER_TIER then s.categories[cat.key] = nil end
        end
        s.coverage = value
    end
    RequestApply()
end

local function SetCategory(cat, value)
    local s = GetSettings()
    if cat.tier ~= HELPER_TIER then StartCustom(s) end
    s.categories[cat.key] = value or nil
    RequestApply()
end

-- A fishing helper addon's bar (MastercraftFishBar) has a loud button that turns the game's
-- volumes up and music and ambience down while fishing. It writes the same volume settings as
-- the Fishing options, and each side then takes the other's write for the player's own change,
-- so a volume can stay changed after fishing. While JustQuiet is on, the button turns
-- JustQuiet's Fishing options on or off instead and the helper's own volume change stays off;
-- with JustQuiet off it works as the helper made it.
local HELPER_BAR = "MastercraftFishBar"
local helperBar, helperClick, helperTip

-- As the helper reads it: on unless its fishing module or the loud setting is turned off.
local function HelperLoudOn()
    local helperDB = _G.MastercraftDB
    local hs = type(helperDB) == "table" and helperDB.settings
    return type(hs) == "table" and hs.fishing ~= false and hs.fishSound ~= false
end

local function ShowHelperButton()
    local b = helperBar and helperBar.sound
    if not b or not GetSettings().enabled then return end
    local on = IsCategoryOn("fishing")
    if b.icon then b.icon:SetDesaturated(not on) end
    if b.label then b.label:SetText(on and L["Quiet"] or L["Sound"]) end
end

SyncHelperButton = function()
    if not helperBar then return end
    -- The helper's own click turns its loud mode off and puts back the volumes it changed.
    if GetSettings().enabled and HelperLoudOn() and helperClick then pcall(helperClick, helperBar.sound) end
    -- In combat the game blocks changes to some frames, so only our own touches are made then.
    if InCombatLockdown and InCombatLockdown() then ShowHelperButton() else pcall(helperBar.Refresh, helperBar) end
end

local function TakeOverHelperButton()
    if helperBar then return true end
    local bar = _G[HELPER_BAR]
    local b = type(bar) == "table" and bar.sound
    if type(b) ~= "table" or not b.GetScript or type(bar.Refresh) ~= "function" then return false end
    helperBar, helperClick, helperTip = bar, b:GetScript("OnClick"), b.Tip
    b:SetScript("OnClick", function(...)
        if not GetSettings().enabled then
            if helperClick then helperClick(...) end
            return
        end
        SetCategory(categoryByKey.fishing, not IsCategoryOn("fishing"))
        RefreshControls()
    end)
    b.Tip = function(self)
        if not GetSettings().enabled then
            if helperTip then helperTip(self) end
            return
        end
        GameTooltip:AddLine(L["JustQuiet fishing: %s"]:format(OnOff(IsCategoryOn("fishing"))))
        GameTooltip:AddLine(L["Turns JustQuiet's Fishing options on or off. While JustQuiet is on, this button no longer turns the game's volumes up."], 1, 1, 1, true)
    end
    hooksecurefunc(bar, "Refresh", ShowHelperButton)
    SyncHelperButton()
    return true
end

-- The helper builds its bar the first time it is shown, so look for it until it is there.
local function WatchForHelperBar()
    local loaded = C_AddOns and C_AddOns.IsAddOnLoaded
    if not (loaded and loaded("Mastercraft")) then return end
    local function Look()
        if not TakeOverHelperButton() then C_Timer.After(1, Look) end
    end
    Look()
end

local function PlayButton(fileID, order)
    return {
        type = "execute", order = order, width = "half", name = L["Play"],
        desc = L["Hear this sound at full volume."],
        func = function() Preview(fileID) end,
    }
end

-- The Fishing page also holds the options that apply while the player fishes.
-- A choice that matches the Fishing category is not stored, so the option follows it.
local function SetFishingOption(key, value)
    if value == IsCategoryOn("fishing") then value = nil end
    GetSettings().fishing[key] = value
    RequestApply()
end

-- The fishing sounds themselves sit below the options, folded away: muting them is rarely
-- wanted, and the bobber splash, the one that tells of a bite, comes last.
local fishingSoundsOpen = false
local PLUS = "|TInterface\\Buttons\\UI-PlusButton-Up:16|t "
local MINUS = "|TInterface\\Buttons\\UI-MinusButton-Up:16|t "

local function FoldFishingSounds(args)
    local folded = function() return not fishingSoundsOpen end
    for key, arg in pairs(args) do
        local fileID = tonumber(key:match("^[sp](%d+)$") or "")
        if fileID or key:match("^g%d+$") then
            arg.order = arg.order + 100
            if fileID and WHILE_FISHING[fileID] then arg.order = arg.order + 50 end
            arg.hidden = folded
        end
    end
    -- The reset clears choices made in these rows only, so it sits with them.
    args.reset.order = 300
    args.reset.hidden = folded
    args.fishingSounds = {
        type = "execute", order = 100, width = "full",
        name = function() return (fishingSoundsOpen and MINUS or PLUS) .. L["Fishing sounds: cast, reel-in and bobber splash"] end,
        desc = L["Show or hide the sounds that tell you what your line is doing."],
        func = function() fishingSoundsOpen = not fishingSoundsOpen end,
    }
end

local function AddFishingArgs(args)
    local f = GetSettings().fishing
    FoldFishingSounds(args)
    args.whole.desc = L["Turn the options below on or off. Options you changed yourself keep your choice."]
    args.intro.name = L["Help your bite stand out. These apply only while you hold a fishing pole or your line is out, and your own settings come back afterwards."] .. "\n"
    args.background = {
        type = "toggle", order = 4, width = "full", name = L["Background sound while fishing"],
        desc = L["Keep the game's sound on when another window is in front. While your line is out, only sound effects play, even with the game in front."],
        disabled = IsDisabled,
        get = function() return FishingOption("background") end,
        set = function(_, value) SetFishingOption("background", value) end,
    }
    args.muteHeader = { type = "header", order = 5, name = L["Mute nearby sounds"] }
    args.splashes = {
        type = "toggle", order = 5.1, width = "full", name = L["Other splashing"],
        desc = L["Silence splashes that sound like a bite, such as wading creatures and bobbing buoys."],
        disabled = IsDisabled,
        get = function() return FishingOption("splashes") end,
        set = function(_, value) SetFishingOption("splashes", value) end,
    }
    args.waves = {
        type = "toggle", order = 5.3, width = "full", name = L["Waves and waterfalls"],
        disabled = IsDisabled,
        get = function() return FishingOption("waves") end,
        set = function(_, value) SetFishingOption("waves", value) end,
    }
    args.creaks = {
        type = "toggle", order = 5.6, width = "full", name = L["Dock and boat creaks"],
        desc = L["Silence creaking ropes, docks and boats."],
        disabled = IsDisabled,
        get = function() return FishingOption("creaks") end,
        set = function(_, value) SetFishingOption("creaks", value) end,
    }
    args.shoreHeader = { type = "description", order = 5.8, fontSize = "medium", name = "\n" .. L["Shore creatures"] }
    for i, key in ipairs(SHORE_KEYS) do
        args[key] = {
            type = "toggle", order = 5.8 + i / 100, name = SHORE_NAMES[key],
            desc = L["Silence their footsteps and idle sounds. Combat sounds still play."],
            disabled = IsDisabled,
            get = function() return FishingOption(key) end,
            set = function(_, value) SetFishingOption(key, value) end,
        }
    end
    args.volumeHeader = { type = "header", order = 6, name = L["Game volumes"] }
    args.ambience = {
        type = "toggle", order = 6.1, width = "full", name = L["Turn down ambience"],
        desc = L["Lower the game's Ambience volume, which includes the sound of water."],
        disabled = IsDisabled,
        get = function() return FishingOption("ambience") end,
        set = function(_, value) SetFishingOption("ambience", value) end,
    }
    args.music = {
        type = "toggle", order = 6.2, width = "full", name = L["Turn down music"],
        desc = L["Lower the game's Music volume."],
        disabled = IsDisabled,
        get = function() return FishingOption("music") end,
        set = function(_, value) SetFishingOption("music", value) end,
    }
    args.level = {
        type = "range", order = 6.3, width = "full", name = L["Volume while fishing"],
        desc = L["How loud ambience and music play. Never louder than your own setting."],
        disabled = function() return IsDisabled() or not (FishingOption("ambience") or FishingOption("music")) end,
        min = 0, max = 1, step = 0.05, isPercent = true,
        get = function() return f.level / 100 end,
        set = function(_, value) f.level = math.floor(value * 100 + 0.5); RequestApply() end,
    }
end

local function BuildCategoryGroup(cat, order)
    local s = GetSettings()
    local args = {
        off = OffNote(),
        intro = {
            type = "description", order = 1, fontSize = "medium",
            name = cat.tooltip .. "\n\n" .. L["A sound's own checkbox wins over the category."] .. " "
                .. L["Sounds marked %s play at your Volume setting. The rest are silent below 100%%."]:format(QUIETER_WORD) .. "\n",
        },
        whole = {
            type = "toggle", order = 2, width = "double", name = L["All of %s"]:format(cat.label),
            desc = L["The same as the checkbox on the General page. Sounds you ticked or unticked yourself keep your choice."],
            disabled = IsDisabled,
            get = function() return IsCategoryOn(cat.key) end,
            set = function(_, value) SetCategory(cat, value) end,
        },
        reset = {
            type = "execute", order = 3, name = L["Reset this list"],
            desc = L["Clear your choices in this list and go back to the defaults."],
            disabled = function()
                if IsDisabled() then return true end
                for _, entry in ipairs(ns.SOUNDS) do
                    if entry[2] == cat.key and s.sounds[entry[1]] ~= nil then return false end
                end
                return true
            end,
            func = function()
                for _, entry in ipairs(ns.SOUNDS) do
                    if entry[2] == cat.key then s.sounds[entry[1]] = nil end
                end
                RequestApply()
            end,
        },
    }
    -- Labels that repeat among the sounds this client plays are numbered ("Skinning 1"), or
    -- share one row in a merged category.
    local variants, seen = {}, {}
    for _, entry in ipairs(ns.SOUNDS) do
        if entry[2] == cat.key and OnThisClient(entry[1]) then
            local files = variants[entry[3]] or {}
            variants[entry[3]] = files
            files[#files + 1] = entry[1]
        end
    end
    -- ns.SOUNDS is sorted by group, then label: a header starts each group. Every option gets
    -- its own order: AceConfigDialog sorts ties by name, which would misplace a header.
    local count, row, group = 0, 10, nil
    for _, entry in ipairs(ns.SOUNDS) do
        local fileID = entry[1]
        local files = variants[entry[3]]
        if entry[2] == cat.key and OnThisClient(fileID) and not (cat.merged and files[1] ~= fileID) then
            count = count + 1
            if entry[4] ~= group then
                group = entry[4]
                row = row + 2
                args["g" .. group] = { type = "header", order = row, name = ns.SOUND_GROUPS[group] or "" }
            end
            row = row + 2
            local label = entry[3]
            local name
            local tooltip = SoundTooltip(fileID, entry[5])
            if not cat.merged then files = { fileID } end
            if cat.merged and #files > 1 then
                tooltip = L["%d sound files. Play steps through them."]:format(#files) .. "\n\n" .. L["Silent below 100% Volume."]
                -- Variants can differ, such as one the player had added by hand: say how many are on.
                name = function()
                    local on = 0
                    for _, id in ipairs(files) do
                        if IsSoundOn(id) then on = on + 1 end
                    end
                    if on == 0 or on == #files then return label end
                    return label .. "  |cff808080" .. on .. "/" .. #files .. "|r"
                end
            elseif #variants[label] > 1 then
                seen[label] = (seen[label] or 0) + 1
                label = label .. " " .. seen[label]
            end
            name = name or SoundLabel(fileID, label)
            args["s" .. fileID] = {
                type = "toggle", order = row, width = "double",
                name = name,
                desc = tooltip,
                disabled = IsDisabled,
                get = function()
                    for _, id in ipairs(files) do
                        if not IsSoundOn(id) then return false end
                    end
                    return true
                end,
                set = function(_, value)
                    for _, id in ipairs(files) do
                        if value == DefaultOn(id) then
                            s.sounds[id] = nil
                        else
                            s.sounds[id] = value
                        end
                    end
                    RequestApply()
                end,
            }
            local play = PlayButton(fileID, row + 1)
            if #files > 1 then
                local nextFile = 0
                play.func = function()
                    nextFile = nextFile % #files + 1
                    Preview(files[nextFile])
                end
            end
            args["p" .. fileID] = play
        end
    end
    if count == 0 then return nil end
    if cat.key == "fishing" then AddFishingArgs(args) end
    return { type = "group", order = order, name = cat.label, args = args }
end

-- The Your sounds page changes as sounds are found, added and removed, so its rows are rebuilt.
-- Each row is a checkbox, Play and Edit, as wide as the options window holds. Edit opens a line
-- under its own row with a name box and Remove; editID is the sound whose line is open.
local editID
local FillResultArgs
local function FillCustomArgs(args)
    local s = GetSettings()
    for key in pairs(args) do
        if key:match("^[cpnrt]%d") then args[key] = nil end
    end
    if editID and s.custom[editID] == nil then editID = nil end
    local ids = {}
    for fileID in pairs(s.custom) do ids[#ids + 1] = fileID end
    table.sort(ids)
    for i, fileID in ipairs(ids) do
        local row = 200 + i * 5
        args["c" .. fileID] = {
            type = "toggle", order = row, width = 1.5,
            name = SoundLabel(fileID, CustomName(fileID)), desc = SoundTooltip(fileID, s.names[fileID]),
            disabled = IsDisabled,
            get = function() return s.custom[fileID] == true end,
            set = function(_, value)
                if s.custom[fileID] ~= nil then s.custom[fileID] = value end
                RequestApply()
            end,
        }
        args["p" .. fileID] = PlayButton(fileID, row + 1)
        args["n" .. fileID] = {
            type = "execute", order = row + 2, width = "half", name = L["Edit"],
            desc = L["Rename or remove this sound."],
            disabled = IsDisabled,
            func = function()
                if editID == fileID then editID = nil else editID = fileID end
            end,
        }
        args["r" .. fileID] = {
            type = "execute", order = row + 4, width = "half", name = L["Remove"],
            disabled = IsDisabled,
            hidden = function() return editID ~= fileID end,
            func = function()
                RemoveSound(fileID)
                FillCustomArgs(args)
                FillResultArgs(args)
                RequestApply()
            end,
        }
        args["t" .. fileID] = {
            type = "input", order = row + 3, width = "double", name = L["New name"],
            desc = L["Type a name and press Enter. Leave it empty to go back to the file name."],
            disabled = IsDisabled,
            hidden = function() return editID ~= fileID end,
            get = function() return s.labels[fileID] or "" end,
            set = function(_, value)
                value = strtrim(value or "")
                if value == "" then s.labels[fileID] = nil else s.labels[fileID] = value end
                editID = nil
                FillCustomArgs(args)
            end,
        }
    end
end

-- What the search found, waiting to be played and added: { id, label, pick }. findText is
-- what the find box holds, kept so the box still shows it after the page redraws.
local results = {}
local resultsNote = ""
local findText = ""
local function ClearSearch()
    results, resultsNote, findText, editID = {}, "", "", nil
end
local liveTooShort = false -- set while the find box reports text too short to search

-- The find box searches as you type. AceConfig's input only reports on Enter, so this is the
-- standard edit box with one addition: a short while after typing stops it reports the text
-- the same way Enter does. AceConfigDialog then redraws the page, which rebuilds the box, so
-- the cursor is put back afterwards.
local SEARCH_BOX = "JustQuietSearchBox"
local SEARCH_PAUSE = 0.25 -- seconds of no typing before a search
local SEARCH_MIN = 2      -- letters before a search; an empty box clears the results
local liveBox             -- the find box now on the page, if any
local searchBoxReady = false

local function LiveSearch(box, typed)
    if liveBox ~= box or box.typed ~= typed then return end
    local text = box.editbox:GetText() or ""
    if text == findText then return end
    local trimmed = strtrim(text)
    local tooShort = trimmed ~= "" and #trimmed < SEARCH_MIN
    if tooShort and #results == 0 and resultsNote == "" then
        findText = text -- nothing to clear, so no redraw
        return
    end
    local cursor = box.editbox:GetCursorPosition()
    liveTooShort = tooShort
    box:Fire("OnEnterPressed", text)
    liveTooShort = false
    local now = liveBox
    if now then
        now.editbox:SetFocus()
        now.editbox:SetCursorPosition(cursor)
    end
end

local function RegisterSearchBox()
    if searchBoxReady then return true end
    local AceGUI = GetAceLib("AceGUI-3.0")
    if not AceGUI or not AceGUI.RegisterWidgetType or not AceGUI.Create then return false end
    AceGUI:RegisterWidgetType(SEARCH_BOX, function()
        local box = AceGUI:Create("EditBox")
        local baseAcquire, baseRelease = box.OnAcquire, box.OnRelease
        box.type = SEARCH_BOX
        box.typed = 0
        box.OnAcquire = function(self)
            baseAcquire(self)
            self:DisableButton(true) -- no OK button: the list follows the typing
            self.typed = self.typed + 1
            liveBox = self
        end
        box.OnRelease = function(self)
            self.typed = self.typed + 1
            if liveBox == self then liveBox = nil end
            baseRelease(self)
        end
        box.editbox:HookScript("OnTextChanged", function(_, userInput)
            if not userInput or liveBox ~= box then return end
            box.typed = box.typed + 1
            local typed = box.typed
            C_Timer.After(SEARCH_PAUSE, function() LiveSearch(box, typed) end)
        end)
        return box
    end, 1)
    searchBoxReady = true
    return true
end

local function ResultLabel(fileID)
    local entry = soundInfo[fileID]
    if entry then return entry[3] end
    return NameOf(fileID) or (L["Sound %d"]:format(fileID))
end

function FillResultArgs(args)
    for key in pairs(args) do
        if key:match("^f[p]?%d") then args[key] = nil end
    end
    for i, result in ipairs(results) do
        local fileID = result.id
        local name = result.label
        if result.folder then name = name .. "  |cff808080" .. result.folder .. "|r" end
        local desc = L["Sound file %d"]:format(fileID) .. ".\n\n" .. L["Tick to add it with the button below."]
        if IsCovered(fileID) then
            name = name .. "  |cff40c040" .. L["already quieted"] .. "|r"
            desc = L["Sound file %d"]:format(fileID) .. ".\n\n" .. L["JustQuiet already quiets this sound."]
        elseif NotPlayedHere(fileID) then
            name = name .. "  |cff808080" .. L["not played on this game client"] .. "|r"
            desc = L["Sound file %d"]:format(fileID) .. ".\n\n" .. L["This game client never plays this sound, so there is nothing to quiet."]
        end
        args["f" .. fileID] = {
            type = "toggle", order = 10 + i * 2, width = "double",
            name = name, desc = desc,
            disabled = function() return IsDisabled() or IsCovered(fileID) or NotPlayedHere(fileID) end,
            get = function() return result.pick == true and not IsCovered(fileID) and not NotPlayedHere(fileID) end,
            set = function(_, value) result.pick = value end,
        }
        args["fp" .. fileID] = PlayButton(fileID, 11 + i * 2)
    end
end

local function ShowResults(args, list, note)
    results = list
    resultsNote = note or ""
    FillResultArgs(args)
end

-- The find box takes file IDs or, on a client with a name index, part of a name.
local function Find(args, text)
    findText = text or ""
    text = strtrim(findText)
    if text == "" or liveTooShort then return ShowResults(args, {}, "") end
    local ids = ParseIDs(text)
    if ids then
        local list, fresh = {}, 0
        for i = 1, #ids do
            if i > MAX_RESULTS then break end
            local pick = not IsCovered(ids[i]) and not NotPlayedHere(ids[i])
            if pick then fresh = fresh + 1 end
            list[i] = { id = ids[i], label = ResultLabel(ids[i]), pick = pick }
        end
        if fresh == 0 then return ShowResults(args, list, L["There is nothing to add here."]) end
        return ShowResults(args, list, L["Play each one to check it, then add the ticked sounds."])
    end
    if not Names() then
        return ShowResults(args, {}, L["Names cannot be searched: the JustQuiet sound names addon is missing or switched off."] .. " " .. L["Give sound file IDs instead, for example 567525."])
    end
    local list, total = FindByName(text)
    if total == 0 then
        return ShowResults(args, {}, L["No sound has \"%s\" in its name."]:format(text))
    elseif total > #list then
        return ShowResults(args, list, L["Showing %d of %d matches. Add a word to narrow it down."]:format(#list, total))
    end
    ShowResults(args, list, L["%d found. Play to check, tick the ones you want, then add them."]:format(total))
end

-- Add the ticked results. One sound is often several files the game picks between, so the
-- rest of each added sound's family is offered next.
local function AddPicked(args)
    local added, offered, family = 0, {}, {}
    Names() -- a sound added by file ID gets its file name and family too
    for _, result in ipairs(results) do
        if result.pick and (IsCovered(result.id) or NotPlayedHere(result.id)) then result.pick = false end
        if result.pick then
            AddSound(result.id)
            added = added + 1
        end
    end
    if added == 0 then
        resultsNote = L["Tick at least one sound first."]
        return
    end
    for _, result in ipairs(results) do
        if result.pick then
            for _, other in ipairs(FamilyOf(result.id)) do
                if not offered[other] and not IsCovered(other) and #family < MAX_RESULTS then
                    offered[other] = true
                    family[#family + 1] = { id = other, label = ResultLabel(other), pick = true }
                end
            end
        end
    end
    local note = L["Added %d sounds."]:format(added)
    if added == 1 then note = L["Added 1 sound."] end
    if #family > 0 then
        note = note .. " " .. L["The game can play these in their place. Add them too?"]
    end
    findText = ""
    ShowResults(args, family, note)
    FillCustomArgs(args)
    RequestApply()
end

local function BuildCustomGroup(order)
    local s = GetSettings()
    local args
    local findControl
    if RegisterSearchBox() then findControl = SEARCH_BOX end
    local function NoCustom()
        return next(s.custom) == nil
    end
    args = {
        off = OffNote(),
        intro = {
            type = "description", order = 1, fontSize = "medium",
            name = L["Quiet any other sound: find it, play it to check, then add it."] .. "\n",
        },
        find = {
            type = "input", order = 2, width = "double", name = L["Find a sound"],
            desc = L["Type part of a name, such as tiger stand, or one or more file IDs."],
            dialogControl = findControl,
            disabled = IsDisabled,
            get = function() return findText end,
            set = function(_, value) Find(args, value) end,
        },
        note = {
            type = "description", order = 3, fontSize = "medium",
            name = function() return resultsNote end,
            hidden = function() return resultsNote == "" end,
        },
        addPicked = {
            type = "execute", order = 100, name = L["Add ticked sounds"],
            disabled = IsDisabled,
            hidden = function() return #results == 0 end,
            func = function() AddPicked(args) end,
        },
        clear = {
            type = "execute", order = 101, width = "half", name = L["Clear"],
            hidden = function() return #results == 0 end,
            func = function()
                findText = ""
                ShowResults(args, {}, "")
            end,
        },
        yours = { type = "header", order = 150, name = L["Your sounds"] },
        none = {
            type = "description", order = 150.5, fontSize = "medium",
            name = L["You have not added any sounds yet."],
            hidden = function() return not NoCustom() end,
        },
    }
    ns.AddRecorderOptions(args, 110)
    local group = { type = "group", order = order, name = L["Your sounds"], args = args }
    FillCustomArgs(args)
    return group
end

-- What the sound recorder (Recorder.lua) needs from here.
ns.core = {
    IsReplaying = function() return replaying end,
    IsDisabled = IsDisabled, IsCovered = IsCovered, NotPlayedHere = NotPlayedHere,
    ResultLabel = ResultLabel, Names = Names, SpellName = SpellName, Preview = Preview,
    Saved = function() return db.global end,
    AddSounds = function(ids)
        -- Asked for first: looking up many names in combat can hit the game's time limit, and
        -- what was added by then should still go quiet.
        RequestApply()
        for _, fileID in ipairs(ids) do AddSound(fileID) end
        if optionsTable and optionsTable.args.custom then FillCustomArgs(optionsTable.args.custom.args) end
        RefreshControls()
    end,
}

-- The standard Ace3 profile controls, with sharing added below them.
local MAX_PROFILE_NAME = 50
local importText, importNote = "", ""
local function ImportProfile(text)
    local profile, name = ns.ImportProfile(text)
    if not profile then
        importText = text
        importNote = name == "newer" and L["This profile needs a newer version of JustQuiet."]
            or L["This is not a complete JustQuiet profile. Copy all of the text and try again."]
        return
    end
    -- Always a new profile: importing never replaces one the player has. AceDB raises an error
    -- for a name that is empty or longer than MAX_PROFILE_NAME characters.
    name = ns.ShortName(name, MAX_PROFILE_NAME)
    if name == "" then name = "JustQuiet" end
    local free, n = name, 1
    while db.profiles[free] do
        n = n + 1
        local suffix = " " .. n
        free = ns.ShortName(name, MAX_PROFILE_NAME - #suffix) .. suffix
    end
    db.profiles[free] = profile
    db:SetProfile(free)
    importNote = L["Imported as %s, which this character now uses."]:format(free)
end

local function BuildProfilesGroup(order)
    local AceDBOptions = GetAceLib("AceDBOptions-3.0")
    if not AceDBOptions then return end
    local standard = AceDBOptions:GetOptionsTable(db)
    -- The library hands every addon the same args table, so ours go in a copy.
    local args = {}
    for key, option in pairs(standard.args) do args[key] = option end
    args.shareHeader = { type = "header", order = 100, name = L["Share profiles"] }
    args.export = {
        type = "input", order = 101, width = "full", multiline = 5, name = L["Export this profile"],
        desc = L["Click in the box, press Ctrl+A and Ctrl+C, then send the text to someone. It includes your own sounds and their names."],
        get = function() return ns.ExportProfile(GetSettings(), db:GetCurrentProfile()) end,
        set = function() end,
    }
    args.import = {
        type = "input", order = 102, width = "full", multiline = 5, name = L["Import a profile"],
        desc = L["Paste a profile's text and click Accept. It is added as a new profile, so yours are kept."],
        get = function() return importText end,
        set = function(_, value) ImportProfile(value) end,
    }
    args.importNote = {
        type = "description", order = 103, fontSize = "medium",
        name = function() return importNote end,
        hidden = function() return importNote == "" end,
    }
    return { type = "group", order = order, name = standard.name, handler = standard.handler, args = args }
end

local function BuildAboutGroup(order)
    -- The space after the line break keeps it: a break that ends a text adds no height.
    local function Text(position, text)
        return { type = "description", order = position, fontSize = "medium", name = text .. "\n " }
    end
    local function Gap(position)
        return { type = "description", order = position, name = " " }
    end
    return {
        type = "group", order = order, name = L["About misophonia"],
        args = {
            what = Text(1, L["People with misophonia react strongly to certain everyday sounds, most often eating, sniffing and breathing. The reaction is usually irritation, anger or disgust, and it can be hard to control. Even a quiet sound can set it off."]),
            triggers = Text(2, L["Triggers vary from person to person, so every sound in JustQuiet has its own checkbox."]),
            settingsHeader = { type = "header", order = 10, name = L["Finding your settings"] },
            settingsGap = Gap(10.5),
            settings = Text(11, L["Start on Medium. If a sound still bothers you, add it under Your sounds. If you miss one, untick it."]),
            friendsHeader = { type = "header", order = 20, name = L["Playing with someone who has misophonia"] },
            friendsGap = Gap(20.5),
            friends = Text(21, L["Ask which sounds bother them. On voice chat, use push-to-talk and mute yourself while you eat. JustQuiet can't change voice chat."]),
            helpHeader = { type = "header", order = 30, name = L["Getting help"] },
            helpGap = Gap(30.5),
            help = Text(31, L["JustQuiet is not a treatment. If misophonia is affecting your daily life, talk to a doctor or an audiologist."]),
        },
    }
end

local function BuildOptionsTable()
    local s = GetSettings()
    local args = {
        intro = {
            type = "description", order = 1, fontSize = "medium",
            name = L["Turns down game sounds that commonly bother players with misophonia."] .. "\n",
        },
        enabled = {
            type = "toggle", order = 2, width = "full", name = L["Enable JustQuiet"],
            desc = L["Turn off to hear every sound normally again."],
            get = function() return s.enabled end,
            set = function(_, value) s.enabled = value; RequestApply() end,
        },
        volume = {
            type = "range", order = 3, width = "full", name = L["Volume"],
            desc = L["How loud the chosen sounds play. 0% silences them."] .. "\n\n" .. L["Sounds marked %s play at your Volume setting. The rest are silent below 100%%."]:format(QUIETER_WORD),
            disabled = IsDisabled,
            min = 0, max = 1, step = 0.05, isPercent = true,
            get = function() return s.volume / 100 end,
            set = function(_, value) s.volume = math.floor(value * 100 + 0.5); RequestApply() end,
        },
        volumeNote = {
            type = "description", order = 3.5,
            name = function()
                if not s.enabled then return L["JustQuiet is off: every sound plays normally."] .. "\n" end
                if s.volume >= 100 then return L["At 100% every sound plays normally."] .. "\n" end
                if s.volume <= 0 then return L["Every chosen sound is silent."] .. "\n" end
                return L["Interface sounds and a few of your own actions play at %d%%. Every other chosen sound is silent."]:format(s.volume) .. "\n"
            end,
        },
        coverage = {
            type = "select", style = "radio", order = 4, width = "full", name = L["Coverage"],
            desc = L["Which categories are on. Ticking or unticking one below switches this to Custom."],
            values = COVERAGE_CHOICES, sorting = { 1, 2, 3, "custom" },
            disabled = IsDisabled,
            get = function() return s.coverage end,
            set = function(_, value) SetCoverage(value) end,
        },
        categoriesHeader = { type = "header", order = 10, name = L["Categories"] },
        reset = {
            type = "execute", order = 100, name = L["Reset all"],
            desc = L["Restore the default settings and clear every choice you made. Your own sounds stay."],
            confirm = true, confirmText = L["Reset JustQuiet to its defaults? Your own sounds stay."],
            func = function()
                s.enabled = true
                s.volume = DEFAULT_VOLUME
                s.coverage = DEFAULT_COVERAGE
                for k in pairs(s.categories) do s.categories[k] = nil end
                for k in pairs(s.sounds) do s.sounds[k] = nil end
                for k in pairs(s.fishing) do s.fishing[k] = nil end
                s.fishing.level = 0
                RequestApply()
            end,
        },
    }
    local size, counted = {}, {}
    for _, entry in ipairs(ns.SOUNDS) do
        local row = categoryByKey[entry[2]].merged and entry[3] or entry[1]
        if OnThisClient(entry[1]) and not OWN_CHECKBOX[entry[1]] and not counted[row] then
            counted[row] = true
            size[entry[2]] = (size[entry[2]] or 0) + 1
        end
    end
    for i, cat in ipairs(ns.CATEGORIES) do
        local key = cat.key
        local name, desc = cat.label, cat.tooltip
        if size[key] then
            name = name .. "  |cff808080" .. size[key] .. "|r"
            desc = desc .. "\n\n" .. L["%d sounds. Choose single sounds on the %s page."]:format(size[key], cat.label)
        end
        if key == "fishing" then
            -- Fishing is a helper, not a kind of sound: a gap sets it apart from the categories.
            args.fishingGap = { type = "description", order = 10 + i - 0.5, name = " " }
        end
        args["cat_" .. key] = {
            type = "toggle", order = 10 + i, width = "full",
            name = name,
            desc = desc,
            disabled = IsDisabled,
            get = function() return IsCategoryOn(key) end,
            set = function(_, value) SetCategory(cat, value) end,
        }
    end
    -- The root holds only groups, as in JustAC: AceConfigDialog does not scroll controls placed
    -- beside a tree, which would leave the tree almost no room.
    local root = {
        general = { type = "group", order = 1, name = L["General"], args = args },
        sounds = {
            type = "group", order = 100, name = L["Categories"],
            args = {
                intro = {
                    type = "description", order = 1, fontSize = "medium",
                    name = L["Open a category in the list on the left to choose single sounds."] .. "\n\n"
                        .. L["To turn a whole category on or off, use the checkboxes on the General page."],
                },
            },
        },
        custom = BuildCustomGroup(300),
        profiles = BuildProfilesGroup(400),
        about = BuildAboutGroup(500),
    }
    for i, cat in ipairs(ns.CATEGORIES) do
        -- Fishing stands apart: Coverage leaves it alone, and its page holds more than sounds.
        local helper = cat.tier == HELPER_TIER
        local home = helper and root or root.sounds.args
        home["sounds_" .. cat.key] = BuildCategoryGroup(cat, helper and 50 or 200 + i)
    end
    return { type = "group", name = OPTIONS_NAME, childGroups = "tree", args = root }
end

local function BuildOptionsPanel()
    if optionsTable then return end
    local registry = GetAceLib("AceConfigRegistry-3.0")
    local dialog = GetAceLib("AceConfigDialog-3.0")
    if not registry or not dialog then return end
    optionsTable = BuildOptionsTable()
    registry:RegisterOptionsTable(OPTIONS_NAME, optionsTable)
    -- The page list starts wide enough for the category names, with the categories unfolded.
    local status = dialog:GetStatusTable(OPTIONS_NAME)
    status.groups = { treewidth = 230, groups = { sounds = true } }
    dialog:AddToBlizOptions(OPTIONS_NAME, OPTIONS_NAME)
end

local function OpenOptions()
    local dialog = GetAceLib("AceConfigDialog-3.0")
    if not dialog or not optionsTable then return false end
    if dialog.OpenFrames and dialog.OpenFrames[OPTIONS_NAME] then
        dialog:Close(OPTIONS_NAME)
    else
        dialog:Open(OPTIONS_NAME)
    end
    return true
end

-- After /jquiet add or remove, rebuild the Your sounds rows so an open page shows them.
local function RefreshCustomRows()
    if optionsTable and optionsTable.args.custom then FillCustomArgs(optionsTable.args.custom.args) end
end

-- The AddOns menu on the minimap (named in the TOC).
function JustQuiet_OnAddonCompartmentClick()
    OpenOptions()
end

-- A sound the player added that has since joined the list becomes a per-sound choice.
local function AdoptListedSounds()
    local s = GetSettings()
    for fileID, on in pairs(s.custom) do
        if soundInfo[fileID] and OnThisClient(fileID) then
            s.sounds[fileID] = on
            s.custom[fileID] = nil
            s.labels[fileID] = nil
            s.names[fileID] = nil
        end
    end
end

-- Another profile, or new contents in this one. The option pages hold on to the settings they
-- were built from, so they are built again.
ProfileChanged = function()
    AdoptListedSounds()
    ClearSearch()
    importText, importNote = "", "" -- the note names the profile in use
    if optionsTable then optionsTable.args = BuildOptionsTable().args end
    RequestApply()
    RefreshControls()
end

-- The level each category joined Coverage at up to 1.10.0; the rest joined at 3.
local OLD_TIER = { eating = 1, mouth = 1, nose = 2, breath = 2, tradeskill = 2, flesh = 2 }

-- Up to 1.10.0 all characters shared one settings table, JustQuietSettings. It becomes the
-- Default profile. The old table is left in place, so an older version still finds it.
local function MoveOldSettings(old)
    local s = db.profile
    if old.enabled ~= nil then s.enabled = old.enabled end
    if type(old.volume) == "number" then s.volume = old.volume end
    for _, key in ipairs({ "sounds", "custom", "labels", "names" }) do
        if type(old[key]) == "table" then
            for k, v in pairs(old[key]) do s[key][k] = v end
        end
    end
    -- Test builds had no Coverage and stored plain on/off per category: those start from the default.
    if type(old.coverage) == "number" then
        s.coverage = old.coverage
        -- Players who had changed a category keep exactly the ones they had on, as Custom.
        local chosen = type(old.categories) == "table" and old.categories or {}
        for _, cat in ipairs(ns.CATEGORIES) do
            if cat.tier ~= HELPER_TIER and chosen[cat.key] ~= nil then s.coverage = "custom" end
        end
        for _, cat in ipairs(ns.CATEGORIES) do
            local on = chosen[cat.key]
            if cat.tier == HELPER_TIER then
                s.categories[cat.key] = on or nil
            elseif s.coverage == "custom" then
                if on == nil then on = (OLD_TIER[cat.key] or 3) <= old.coverage end
                s.categories[cat.key] = on or nil
            end
        end
    end
    if type(old.fishing) == "table" then
        for key, value in pairs(old.fishing) do
            if key ~= "saved" then s.fishing[key] = value end
        end
        if type(s.fishing.level) ~= "number" then s.fishing.level = 0 end
        if type(old.fishing.saved) == "table" then
            for key, value in pairs(old.fishing.saved) do db.global.fishingSaved[key] = value end
        end
        old.fishing.saved = nil -- put back once, by this version
    end
    if type(old.muted) == "table" then
        for fileID in pairs(old.muted) do db.global.muted[fileID] = true end
    end
end

-- Events --------------------------------------------------------------------------------

local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("LOOT_CLOSED")
frame:RegisterEvent("PLAYER_LOGOUT")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
frame:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
frame:RegisterEvent("UNIT_SPELLCAST_START")
frame:RegisterEvent("UNIT_SPELLCAST_CHANNEL_START")
frame:RegisterEvent("UNIT_SPELLCAST_CHANNEL_STOP")
frame:SetScript("OnEvent", function(_, event, unit, _, spellID)
    if event == "PLAYER_LOGIN" then
        local AceDB = LibStub("AceDB-3.0")
        local old = JustQuietDB == nil and JustQuietSettings
        db = AceDB:New("JustQuietDB", DB_DEFAULTS, true)
        if type(old) == "table" then MoveOldSettings(old) end
        fishingSaved = db.global.fishingSaved
        mutedByUs = db.global.muted
        AdoptListedSounds()
        for _, change in ipairs({ "OnProfileChanged", "OnProfileCopied", "OnProfileReset" }) do
            db.RegisterCallback(ns, change, ProfileChanged)
        end
        BuildActionCues()
        holdingPole = HoldsFishingPole()
        fishing = holdingPole
        ApplyMutes()
        BuildOptionsPanel()
        WatchForHelperBar()
    elseif event == "PLAYER_ENTERING_WORLD" then
        -- A loading screen ends any channel, and its stop event may never arrive: the line is in.
        SetFishing(false)
        UpdateFishingPole()
    elseif event == "PLAYER_EQUIPMENT_CHANGED" then
        if unit == (INVSLOT_MAINHAND or 16) then UpdateFishingPole() end
    elseif event == "PLAYER_LOGOUT" then
        -- Leave the game's volumes as the player set them, not as fishing left them.
        fishing = false
        ApplyFishingVolumes(GetSettings())
    elseif event == "LOOT_CLOSED" then
        -- Auto-loot addons mute pickup sounds while looting and lift them afterwards with
        -- their own copy of UnmuteSoundFile, which the hook above cannot see.
        C_Timer.After(0, ReassertMutes)
        C_Timer.After(0.5, ReassertMutes)
    else
        OnPlayerSpell(event, unit, spellID)
    end
end)

-- Slash command -------------------------------------------------------------------------

local function ParseID(arg)
    local ids = ParseIDs(arg)
    if ids and #ids == 1 then return ids[1] end
    print(PREFIX .. " " .. L["Give a sound file ID, for example /jquiet play 567525"])
end

SLASH_JUSTQUIET1 = "/justquiet"
SLASH_JUSTQUIET2 = "/jquiet"
SlashCmdList["JUSTQUIET"] = function(msg)
    local cmd, arg = strlower(strtrim(msg or "")):match("^(%S*)%s*(.-)$")
    local s = GetSettings()
    if not s then return end
    if cmd == "" or cmd == "config" or cmd == "options" then
        if OpenOptions() then return end
    elseif cmd == "toggle" then
        s.enabled = not s.enabled
        RequestApply()
        RefreshControls()
        print(PREFIX .. " " .. OnOff(s.enabled))
        return
    elseif cmd == "add" or cmd == "remove" then
        local ids = ParseIDs(arg)
        if not ids then
            print(PREFIX .. " " .. L["Give sound file IDs, for example /jquiet %s 567525"]:format(cmd))
            return
        end
        for _, id in ipairs(ids) do
            local message
            if cmd == "add" then message = AddSound(id) else message = RemoveSound(id) end
            print(PREFIX .. " " .. message)
        end
        RequestApply()
        RefreshCustomRows()
        RefreshControls()
        return
    elseif cmd == "play" then
        local id = ParseID(arg)
        if id and not Preview(id) then
            print(PREFIX .. " " .. L["Could not play %d. Check the ID, and that sound effects are on."]:format(id))
        end
        return
    elseif cmd == "find" then
        if not Names() then
            print(PREFIX .. " " .. L["Names cannot be searched: the JustQuiet sound names addon is missing or switched off."])
            return
        end
        local list, total = FindByName(arg)
        for _, result in ipairs(list) do
            print("  " .. tostring(result.id) .. "  " .. result.label .. "  |cff808080" .. result.folder .. "|r")
        end
        print(PREFIX .. " " .. L["%d sound(s) match. Add one with /jquiet add <id>."]:format(total))
        return
    elseif cmd == "list" then
        local count = 0
        for id, on in pairs(s.custom) do
            local name = CustomName(id)
            if name then name = "  " .. name else name = "" end
            print("  " .. tostring(id) .. ": " .. OnOff(on) .. name)
            count = count + 1
        end
        print(PREFIX .. " " .. L["%d sound(s) of your own."]:format(count))
        return
    elseif cmd == "record" then
        ns.ToggleRecording()
        return
    elseif cmd == "log" then
        db.global.log = not db.global.log
        print(PREFIX .. " " .. L["Sound log:"] .. " " .. OnOff(db.global.log))
        return
    elseif cmd == "status" then
        print(PREFIX .. " v" .. ADDON_VERSION .. " (sound data " .. tostring(ns.KIT_BUILD) .. ")")
        print("  " .. L["Enabled: %s, volume %d%%, coverage: %s"]:format(OnOff(s.enabled), s.volume,
            tostring(COVERAGE_NAMES[s.coverage] or s.coverage)))
        for _, cat in ipairs(ns.CATEGORIES) do
            print("  " .. cat.label .. ": " .. OnOff(IsCategoryOn(cat.key)))
        end
        return
    end
    print(PREFIX .. " v" .. ADDON_VERSION)
    print("|cffFFD700/jquiet|r - " .. L["Open the options"])
    print("|cffFFD700/jquiet toggle|r - " .. L["Turn JustQuiet on or off"])
    print("|cffFFD700/jquiet add <id>|r, |cffFFD700/jquiet remove <id>|r - " .. L["Add or remove sounds by file ID"])
    print("|cffFFD700/jquiet find <name>|r - " .. L["Look up a sound's file ID by name"])
    print("|cffFFD700/jquiet record|r - " .. L["Record what plays, to find a sound"])
    print("|cffFFD700/jquiet play <id>|r - " .. L["Hear a sound"])
    print("|cffFFD700/jquiet list|r - " .. L["Show the sounds you added"])
    print("|cffFFD700/jquiet status|r - " .. L["Show settings"])
    print("|cffFFD700/jquiet log|r - " .. L["Print each quieted sound as it plays"])
end
