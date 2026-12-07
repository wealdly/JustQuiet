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
local COVERAGE_NAMES = { "Strongest triggers", "Common triggers", "Everything on the list" }

local fileLevel = {} -- fileID -> level (0..1) for files below 100%
local kitLevel = {}  -- soundKitID -> level for kits that play a muted file
local onClient = {}  -- fileID -> true when a sound kit on this client plays it
local soundInfo = {} -- fileID -> entry from ns.SOUNDS
local mutedByUs      -- fileID -> true, saved so a /reload can undo mutes the player removed
local ownCall = false
local replaying = false
local fishing = false -- the player's fishing line is out
-- The bobber splash. The game does not say whose bobber splashed, so these are left to play
-- while the player's own line is out, to keep the bite audible, and are muted otherwise.
local WHILE_FISHING = { [568970] = true, [569044] = true, [569285] = true, [569816] = true }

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
for _, entry in ipairs(ns.SOUNDS) do
    soundInfo[entry[1]] = entry
end
local categoryByKey = {}
for _, cat in ipairs(ns.CATEGORIES) do
    categoryByKey[cat.key] = cat
end

-- A listed sound this client actually plays (kit data decides; without it, assume yes).
local function OnThisClient(fileID)
    return onClient[fileID] ~= nil or next(ns.KIT_FILES) == nil
end

local function GetSettings()
    return JustQuietSettings
end

local function SetFileMuted(fileID, mute)
    ownCall = true
    if mute then MuteSoundFile(fileID) else UnmuteSoundFile(fileID) end
    ownCall = false
end

-- Three layers, each overriding the one before: the Coverage level turns categories on by
-- tier, a category checkbox can override that, and a per-sound choice overrides its category.
local function CoverageIncludes(cat)
    return cat.tier <= GetSettings().coverage
end

local function IsCategoryOn(key)
    local choice = GetSettings().categories[key]
    if choice ~= nil then return choice end
    local cat = categoryByKey[key]
    return cat ~= nil and CoverageIncludes(cat)
end

local function IsSoundOn(fileID)
    local choice = GetSettings().sounds[fileID]
    if choice ~= nil then return choice end
    local entry = soundInfo[fileID]
    return entry ~= nil and IsCategoryOn(entry[2])
end

-- Recompute levels from settings and bring the client's mutes in line with them.
local function ApplyMutes()
    local s = GetSettings()
    if not s then return end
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
    local s = GetSettings()
    if s and s.log then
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
    local s = GetSettings()
    if s and s.log then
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

local function SetFishing(value)
    if fishing == value then return end
    fishing = value
    ApplyMutes()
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

local function OnOff(v)
    if v then return "|cff00ff00on|r" end
    return "|cffff0000off|r"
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
    end)
end

local QUIETER_TAG = "  |cff80c0ff(quieter)|r"

local function SoundLabel(fileID, name)
    local label = name or ("Sound " .. tostring(fileID))
    if playsQuieter[fileID] or ownAction[fileID] then label = label .. QUIETER_TAG end
    return label
end

local function SoundTooltip(fileID, fileName)
    local tooltip = "Sound file " .. tostring(fileID)
    if fileName then tooltip = tooltip .. " (" .. fileName .. ")" end
    if playsQuieter[fileID] then
        return tooltip .. ".\n\nPlays at your Volume setting when the interface plays it."
    elseif WHILE_FISHING[fileID] then
        return tooltip .. ".\n\nSilenced unless your own fishing line is out, so you still hear your bite. While you fish it plays at full volume, from other players too.\n\n|cffffd100In testing.|r"
    elseif ownAction[fileID] then
        return tooltip .. ".\n\nPlays at your Volume setting when you do this yourself. From other players it is silenced.\n\n|cffffd100In testing:|r this may play late, twice or not at all."
    elseif not fileName then
        return tooltip .. ".\n\nSilenced whenever Volume is below 100%."
    end
    return tooltip .. ".\n\nSilenced whenever Volume is below 100%. The game plays this sound directly, so an addon cannot make it quieter."
end

local function IsDisabled()
    return not GetSettings().enabled
end

-- Shown at the top of a page only while JustQuiet is off, to explain its greyed controls.
local function OffNote()
    return {
        type = "description", order = 0.5, fontSize = "medium",
        name = "|cffffd100JustQuiet is off.|r Turn on Enable JustQuiet on the General page to change these.\n ",
        hidden = function() return not IsDisabled() end,
    }
end

-- Name index ----------------------------------------------------------------------------
-- Sound names live in a companion folder the game loads only on demand: an index is several
-- megabytes, and only the search on the Your sounds page needs it. Each client has its own
-- folder and only ever loads that one. It sets the global JustQuietNames. names is one long string: "@folder" lines, each followed by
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

-- Shared by /jq add and the Your sounds page. Returns a message for the player.
local function AddSound(id)
    local s = GetSettings()
    local entry = soundInfo[id]
    if entry and not OnThisClient(id) then
        return tostring(id) .. " is listed but not used on this game client."
    elseif entry then
        s.sounds[id] = true
        return tostring(id) .. " is already listed (" .. entry[3] .. "); it is now on."
    end
    s.custom[id] = true
    local name = NameOf(id)
    if name then
        s.names[id] = name
        return "added " .. tostring(id) .. " (" .. name .. ")."
    end
    return "added " .. tostring(id) .. "."
end

local function RemoveSound(id)
    local s = GetSettings()
    if s.custom[id] ~= nil then
        s.custom[id] = nil
        s.labels[id] = nil
        s.names[id] = nil
        return "removed " .. tostring(id) .. " from your sounds."
    elseif soundInfo[id] then
        s.sounds[id] = false
        return tostring(id) .. " is now left alone."
    end
    return tostring(id) .. " is not on any list."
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

-- Tick or untick a whole category. A choice that matches what Coverage gives is not stored,
-- so the category goes on following Coverage.
local function SetCategory(cat, value)
    local s = GetSettings()
    if value == CoverageIncludes(cat) then
        s.categories[cat.key] = nil
    else
        s.categories[cat.key] = value
    end
    RequestApply()
end

local function PlayButton(fileID, order)
    return {
        type = "execute", order = order, width = "half", name = "Play",
        desc = "Hear this sound at full volume.",
        func = function() Preview(fileID) end,
    }
end

local function BuildCategoryGroup(cat, order)
    local s = GetSettings()
    local args = {
        off = OffNote(),
        intro = {
            type = "description", order = 1, fontSize = "medium",
            name = cat.tooltip .. "\n\nA sound's own checkbox wins over the category."
                .. " Sounds marked" .. QUIETER_TAG .. " play at your Volume setting. The rest are silent below 100%.\n",
        },
        whole = {
            type = "toggle", order = 2, width = "double", name = "All of " .. cat.label,
            desc = "Turns the whole category on or off, the same as its checkbox on the General page. Sounds you ticked or unticked yourself keep your choice.",
            disabled = IsDisabled,
            get = function() return IsCategoryOn(cat.key) end,
            set = function(_, value) SetCategory(cat, value) end,
        },
        reset = {
            type = "execute", order = 3, name = "Reset this list",
            desc = "Clears your per-sound choices in this list, so every sound follows the category again.",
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
    -- Labels that repeat among the sounds this client plays are numbered: "Skinning 1".
    local total, seen = {}, {}
    for _, entry in ipairs(ns.SOUNDS) do
        if entry[2] == cat.key and OnThisClient(entry[1]) then total[entry[3]] = (total[entry[3]] or 0) + 1 end
    end
    -- ns.SOUNDS is sorted by group, then label: a header starts each group. Every option gets
    -- its own order: AceConfigDialog sorts ties by name, which would misplace a header.
    local count, row, group = 0, 10, nil
    for _, entry in ipairs(ns.SOUNDS) do
        local fileID = entry[1]
        if entry[2] == cat.key and OnThisClient(fileID) then
            count = count + 1
            if entry[4] ~= group then
                group = entry[4]
                row = row + 2
                args["g" .. group] = { type = "header", order = row, name = ns.SOUND_GROUPS[group] or "" }
            end
            row = row + 2
            local label = entry[3]
            if total[label] > 1 then
                seen[label] = (seen[label] or 0) + 1
                label = label .. " " .. seen[label]
            end
            args["s" .. fileID] = {
                type = "toggle", order = row, width = "double",
                name = SoundLabel(fileID, label),
                desc = SoundTooltip(fileID, entry[5]),
                disabled = IsDisabled,
                get = function() return IsSoundOn(fileID) end,
                set = function(_, value)
                    if value == IsCategoryOn(cat.key) then
                        s.sounds[fileID] = nil
                    else
                        s.sounds[fileID] = value
                    end
                    RequestApply()
                end,
            }
            args["p" .. fileID] = PlayButton(fileID, row + 1)
        end
    end
    if count == 0 then return nil end
    return { type = "group", order = order, name = cat.label, args = args }
end

-- The Your sounds page changes as sounds are found, added and removed, so its rows are rebuilt.
-- Each row is a checkbox, Play, Rename and Remove. Rename opens a name box under its own row;
-- renameID is the sound whose box is open.
local renameID
local FillResultArgs
local function FillCustomArgs(args)
    local s = GetSettings()
    for key in pairs(args) do
        if key:match("^[cpnrt]%d") then args[key] = nil end
    end
    if renameID and s.custom[renameID] == nil then renameID = nil end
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
            type = "execute", order = row + 2, width = "half", name = "Rename",
            desc = "Give this sound your own name.",
            disabled = IsDisabled,
            func = function()
                if renameID == fileID then renameID = nil else renameID = fileID end
            end,
        }
        args["r" .. fileID] = {
            type = "execute", order = row + 3, width = "half", name = "Remove",
            disabled = IsDisabled,
            func = function()
                RemoveSound(fileID)
                FillCustomArgs(args)
                FillResultArgs(args)
                RequestApply()
            end,
        }
        args["t" .. fileID] = {
            type = "input", order = row + 4, width = "double", name = "New name",
            desc = "Type a name and press Enter. Leave it empty to go back to the file name.",
            disabled = IsDisabled,
            hidden = function() return renameID ~= fileID end,
            get = function() return s.labels[fileID] or "" end,
            set = function(_, value)
                value = strtrim(value or "")
                if value == "" then s.labels[fileID] = nil else s.labels[fileID] = value end
                renameID = nil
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
    return NameOf(fileID) or ("Sound " .. tostring(fileID))
end

function FillResultArgs(args)
    for key in pairs(args) do
        if key:match("^f[p]?%d") then args[key] = nil end
    end
    for i, result in ipairs(results) do
        local fileID = result.id
        local name = result.label
        if result.folder then name = name .. "  |cff808080" .. result.folder .. "|r" end
        local desc = "Sound file " .. tostring(fileID) .. ".\n\nTick to add it with the button below."
        if IsCovered(fileID) then
            name = name .. "  |cff40c040already quieted|r"
            desc = "Sound file " .. tostring(fileID) .. ".\n\nJustQuiet already quiets this sound."
        elseif NotPlayedHere(fileID) then
            name = name .. "  |cff808080not played on this game client|r"
            desc = "Sound file " .. tostring(fileID) .. ".\n\nThis game client never plays this sound, so there is nothing to quiet."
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
        if fresh == 0 then return ShowResults(args, list, "There is nothing to add here.") end
        return ShowResults(args, list, "Play each one to check it, then add the ticked sounds.")
    end
    if not Names() then
        return ShowResults(args, {}, "Names cannot be searched: the JustQuiet sound names addon is missing or switched off. Give sound file IDs instead, for example 567525.")
    end
    local list, total = FindByName(text)
    if total == 0 then
        return ShowResults(args, {}, "No sound has \"" .. text .. "\" in its name.")
    elseif total > #list then
        return ShowResults(args, list, "Showing " .. #list .. " of " .. total .. " matches. Add a word to narrow it down.")
    end
    ShowResults(args, list, total .. " found. Play to check, tick the ones you want, then add them.")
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
        resultsNote = "Tick at least one sound first."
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
    local note = "Added " .. added .. "."
    if added == 1 then note = "Added 1 sound." elseif added > 1 then note = "Added " .. added .. " sounds." end
    if #family > 0 then
        note = note .. " The game can play these in their place. Add them too?"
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
            name = "Quiet a sound that is not on JustQuiet's list. Find it below, play it to check, then add it.\n",
        },
        find = {
            type = "input", order = 2, width = "double", name = "Find a sound",
            desc = "Type part of a sound's name, such as tiger stand, or one or more file IDs. The list follows as you type. Nothing is added until you press Add.",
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
            type = "execute", order = 100, name = "Add ticked sounds",
            desc = "Adds every ticked sound above to your sounds.",
            disabled = IsDisabled,
            hidden = function() return #results == 0 end,
            func = function() AddPicked(args) end,
        },
        clear = {
            type = "execute", order = 101, width = "half", name = "Clear",
            hidden = function() return #results == 0 end,
            func = function()
                findText = ""
                ShowResults(args, {}, "")
            end,
        },
        yours = { type = "header", order = 150, name = "Your sounds" },
        none = {
            type = "description", order = 150.5, fontSize = "medium",
            name = "You have not added any sounds yet.",
            hidden = function() return not NoCustom() end,
        },
    }
    local group = { type = "group", order = order, name = "Your sounds", args = args }
    FillCustomArgs(args)
    return group
end

local function BuildOptionsTable()
    local s = GetSettings()
    local args = {
        intro = {
            type = "description", order = 1, fontSize = "medium",
            name = "Turns down game sounds that commonly bother players with misophonia.\n",
        },
        enabled = {
            type = "toggle", order = 2, width = "full", name = "Enable JustQuiet",
            desc = "Turn off to hear every sound normally again.",
            get = function() return s.enabled end,
            set = function(_, value) s.enabled = value; RequestApply() end,
        },
        volume = {
            type = "range", order = 3, width = "double", name = "Volume",
            desc = "How loud the chosen sounds play. 0% silences them.\n\nOnly sounds the interface plays and a few of your own actions, marked" .. QUIETER_TAG .. " on the category pages, can play quieter. All others are silenced below 100%.",
            disabled = IsDisabled,
            min = 0, max = 1, step = 0.05, isPercent = true,
            get = function() return s.volume / 100 end,
            set = function(_, value) s.volume = math.floor(value * 100 + 0.5); RequestApply() end,
        },
        volumeNote = {
            type = "description", order = 3.5,
            name = function()
                if not s.enabled then return "JustQuiet is off: every sound plays normally.\n" end
                if s.volume >= 100 then return "At 100% every sound plays normally.\n" end
                if s.volume <= 0 then return "Every chosen sound is silent.\n" end
                return "Interface sounds and a few of your own actions play at " .. s.volume .. "%. Every other chosen sound is silent.\n"
            end,
        },
        coverage = {
            type = "select", style = "radio", order = 4, width = "full", name = "Coverage",
            desc = "Which sounds JustQuiet covers. The checkboxes below can add or remove a category on top of this.",
            values = COVERAGE_NAMES, sorting = { 1, 2, 3 },
            disabled = IsDisabled,
            get = function() return s.coverage end,
            set = function(_, value) s.coverage = value; RequestApply() end,
        },
        categoriesHeader = { type = "header", order = 10, name = "Categories" },
        reset = {
            type = "execute", order = 100, name = "Reset all",
            desc = "Restores Enable, Volume and Coverage, and clears every category and per-sound choice. Your own sounds stay.",
            confirm = true, confirmText = "Reset JustQuiet to its defaults? Your own sounds stay.",
            func = function()
                s.enabled = true
                s.volume = DEFAULT_VOLUME
                s.coverage = DEFAULT_COVERAGE
                for k in pairs(s.categories) do s.categories[k] = nil end
                for k in pairs(s.sounds) do s.sounds[k] = nil end
                RequestApply()
            end,
        },
    }
    local size = {}
    for _, entry in ipairs(ns.SOUNDS) do
        if OnThisClient(entry[1]) then size[entry[2]] = (size[entry[2]] or 0) + 1 end
    end
    for i, cat in ipairs(ns.CATEGORIES) do
        local key = cat.key
        args["cat_" .. key] = {
            type = "toggle", order = 10 + i, width = "full",
            name = cat.label .. "  |cff808080" .. (size[key] or 0) .. "|r",
            desc = cat.tooltip .. "\n\n" .. (size[key] or 0) .. " sounds. Choose single sounds on the " .. cat.label .. " page.",
            disabled = IsDisabled,
            get = function() return IsCategoryOn(key) end,
            set = function(_, value) SetCategory(cat, value) end,
        }
    end
    -- The root holds only groups, as in JustAC: AceConfigDialog does not scroll controls placed
    -- beside a tree, which would leave the tree almost no room.
    local root = {
        general = { type = "group", order = 1, name = "General", args = args },
        custom = BuildCustomGroup(300),
    }
    for i, cat in ipairs(ns.CATEGORIES) do
        root["sounds_" .. cat.key] = BuildCategoryGroup(cat, 200 + i)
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

-- After /jq add or remove, rebuild the Your sounds rows so an open page shows them.
local function RefreshCustomRows()
    if optionsTable and optionsTable.args.custom then FillCustomArgs(optionsTable.args.custom.args) end
end

-- The AddOns menu on the minimap (named in the TOC).
function JustQuiet_OnAddonCompartmentClick()
    OpenOptions()
end

-- Events --------------------------------------------------------------------------------

local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("LOOT_CLOSED")
frame:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
frame:RegisterEvent("UNIT_SPELLCAST_START")
frame:RegisterEvent("UNIT_SPELLCAST_CHANNEL_START")
frame:RegisterEvent("UNIT_SPELLCAST_CHANNEL_STOP")
frame:SetScript("OnEvent", function(_, event, unit, _, spellID)
    if event == "PLAYER_LOGIN" then
        if type(JustQuietSettings) ~= "table" then JustQuietSettings = {} end
        local s = JustQuietSettings
        if s.enabled == nil then s.enabled = true end
        if type(s.volume) ~= "number" then s.volume = DEFAULT_VOLUME end
        if type(s.coverage) ~= "number" then
            s.coverage = DEFAULT_COVERAGE
            s.categories = nil -- test builds stored plain on/off per category; start from Coverage
        end
        for _, key in ipairs({ "categories", "sounds", "custom", "labels", "names", "muted" }) do
            if type(s[key]) ~= "table" then s[key] = {} end
        end
        -- A sound the player added that has since joined the list becomes a per-sound choice.
        for fileID, on in pairs(s.custom) do
            if soundInfo[fileID] and OnThisClient(fileID) then
                s.sounds[fileID] = on
                s.custom[fileID] = nil
                s.labels[fileID] = nil
                s.names[fileID] = nil
            end
        end
        mutedByUs = s.muted
        BuildActionCues()
        ApplyMutes()
        BuildOptionsPanel()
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
    print(PREFIX .. " give a sound file ID, for example /jq play 567525")
end

SLASH_JUSTQUIET1 = "/justquiet"
SLASH_JUSTQUIET2 = "/jq"
SlashCmdList["JUSTQUIET"] = function(msg)
    local cmd, arg = strlower(strtrim(msg or "")):match("^(%S*)%s*(.-)$")
    local s = GetSettings()
    if not s then return end
    if cmd == "" or cmd == "config" or cmd == "options" then
        if OpenOptions() then return end
    elseif cmd == "toggle" then
        s.enabled = not s.enabled
        ApplyMutes()
        RefreshControls()
        print(PREFIX .. " " .. OnOff(s.enabled))
        return
    elseif cmd == "add" or cmd == "remove" then
        local ids = ParseIDs(arg)
        if not ids then
            print(PREFIX .. " give sound file IDs, for example /jq " .. cmd .. " 567525")
            return
        end
        for _, id in ipairs(ids) do
            local message
            if cmd == "add" then message = AddSound(id) else message = RemoveSound(id) end
            print(PREFIX .. " " .. message)
        end
        ApplyMutes()
        RefreshCustomRows()
        RefreshControls()
        return
    elseif cmd == "play" then
        local id = ParseID(arg)
        if id and not Preview(id) then
            print(PREFIX .. " could not play " .. tostring(id) .. ". Check the ID, and that sound effects are on.")
        end
        return
    elseif cmd == "find" then
        if not Names() then
            print(PREFIX .. " names cannot be searched: the JustQuiet sound names addon is missing or switched off.")
            return
        end
        local list, total = FindByName(arg)
        for _, result in ipairs(list) do
            print("  " .. tostring(result.id) .. "  " .. result.label .. "  |cff808080" .. result.folder .. "|r")
        end
        print(PREFIX .. " " .. tostring(total) .. " sound(s) match. Add one with /jq add <id>.")
        return
    elseif cmd == "list" then
        local count = 0
        for id, on in pairs(s.custom) do
            local name = CustomName(id)
            if name then name = "  " .. name else name = "" end
            print("  " .. tostring(id) .. ": " .. OnOff(on) .. name)
            count = count + 1
        end
        print(PREFIX .. " " .. tostring(count) .. " sound(s) of your own.")
        return
    elseif cmd == "log" then
        s.log = not s.log
        print(PREFIX .. " sound log: " .. OnOff(s.log))
        return
    elseif cmd == "status" then
        print(PREFIX .. " v" .. ADDON_VERSION .. " (sound data " .. tostring(ns.KIT_BUILD) .. ")")
        print("  Enabled: " .. OnOff(s.enabled) .. ", volume " .. tostring(s.volume) .. "%, coverage: "
            .. tostring(COVERAGE_NAMES[s.coverage] or s.coverage))
        for _, cat in ipairs(ns.CATEGORIES) do
            print("  " .. cat.label .. ": " .. OnOff(IsCategoryOn(cat.key)))
        end
        return
    end
    print(PREFIX .. " v" .. ADDON_VERSION)
    print("|cffFFD700/jq|r - Open the options")
    print("|cffFFD700/jq toggle|r - Turn JustQuiet on or off")
    print("|cffFFD700/jq add <id>|r, |cffFFD700/jq remove <id>|r - Add or remove sounds by file ID")
    print("|cffFFD700/jq find <name>|r - Look up a sound's file ID by name")
    print("|cffFFD700/jq play <id>|r - Hear a sound")
    print("|cffFFD700/jq list|r - Show the sounds you added")
    print("|cffFFD700/jq status|r - Show settings")
    print("|cffFFD700/jq log|r - Print each quieted sound as it plays")
end
