-- SPDX-License-Identifier: GPL-3.0-or-later
-- Copyright (C) 2026 wealdly
-- Quiets sounds that commonly trigger misophonia.
--
-- How a sound gets quieter: with the volume below 100%, every file in an enabled category is muted.
-- When the interface asks for a sound kit through PlaySound, the original call is silent
-- (its file is muted), so the hook lifts that kit's muted files, replays the kit with a
-- volume override and mutes them again, all in the same instant. Sounds the game engine
-- plays without PlaySound (item pickup on the cursor, creatures) never reach the hook, so
-- they stay silent instead of quieter.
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

local PREFIX = "|cff00ff00JustQuiet|r"

local fileLevel = {} -- fileID -> level (0..1) for files below 100%
local kitLevel = {}  -- soundKitID -> level for kits that play a muted preset file
local mutedByUs      -- fileID -> true, saved so a /reload can undo mutes the player removed
local ownCall = false
local replaying = false
local settingsCategory

local function GetSettings()
    return JustQuietSettings
end

local function SetFileMuted(fileID, mute)
    ownCall = true
    if mute then MuteSoundFile(fileID) else UnmuteSoundFile(fileID) end
    ownCall = false
end

-- Recompute levels from settings and bring the client's mutes in line with them.
local function ApplyMutes()
    local s = GetSettings()
    if not s then return end
    for k in pairs(fileLevel) do fileLevel[k] = nil end
    for k in pairs(kitLevel) do kitLevel[k] = nil end

    local volume = (s.volume or 100) / 100
    if s.enabled and volume < 1 then
        for _, cat in ipairs(ns.CATEGORIES) do
            if s.categories[cat.key] then
                for fileID in pairs(cat.files) do fileLevel[fileID] = volume end
            end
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

    for kit, files in pairs(ns.KIT_FILES) do
        local level
        for _, fileID in ipairs(files) do
            local l = fileLevel[fileID]
            if l ~= nil and (level == nil or l < level) then level = l end
        end
        kitLevel[kit] = level
    end
end

-- Mute again only what is ours; another addon may lift a shared file it also muted.
local function ReassertMutes()
    for fileID in pairs(fileLevel) do SetFileMuted(fileID, true) end
end

local function Replay(kit, forceNoDuplicates, volumeOverride)
    local level = kitLevel[kit]
    local s = GetSettings()
    if s and s.log then
        print(PREFIX .. " kit " .. tostring(kit) .. " -> " .. (level and (tostring(level * 100) .. "%") or "unchanged"))
    end
    if not level or level <= 0 then return end
    if not (C_Sound and C_Sound.PlaySoundWithOptions) then return end

    local volume = level
    if type(volumeOverride) == "number" then volume = volume * volumeOverride end
    local files = ns.KIT_FILES[kit]

    replaying = true
    for _, fileID in ipairs(files) do
        if fileLevel[fileID] then SetFileMuted(fileID, false) end
    end
    pcall(C_Sound.PlaySoundWithOptions, {
        soundKitID = kit,
        forceNoDuplicates = forceNoDuplicates and true or false,
        volumeOverride = volume,
    })
    for _, fileID in ipairs(files) do
        if fileLevel[fileID] then SetFileMuted(fileID, true) end
    end
    replaying = false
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

-- Options -------------------------------------------------------------------------------

local DEFAULT_VOLUME = 25

local function OnOff(v)
    if v then return "|cff00ff00on|r" end
    return "|cffff0000off|r"
end

local function BuildOptionsPanel()
    if settingsCategory or not Settings or not Settings.RegisterAddOnSetting then return end
    local s = JustQuietSettings
    local category = Settings.RegisterVerticalLayoutCategory("JustQuiet")

    local enabled = Settings.RegisterAddOnSetting(category, "JustQuiet_enabled", "enabled", s,
        Settings.VarType.Boolean, "Enable JustQuiet", true)
    enabled:SetValueChangedCallback(ApplyMutes)
    Settings.CreateCheckbox(category, enabled, "Turn off to hear every sound normally again.")

    local volume = Settings.RegisterAddOnSetting(category, "JustQuiet_volume", "volume", s,
        Settings.VarType.Number, "Volume", DEFAULT_VOLUME)
    volume:SetValueChangedCallback(ApplyMutes)
    local options = Settings.CreateSliderOptions(0, 100, 5)
    if MinimalSliderWithSteppersMixin and options.SetLabelFormatter then
        options:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, function(value)
            if value <= 0 then return "Off" end
            return tostring(value) .. "%"
        end)
    end
    Settings.CreateSlider(category, volume, options,
        "How loud the chosen sounds play. Off silences them.\n\nSome sounds can only be silenced, not made quieter: below 100% those are always off.")

    for _, cat in ipairs(ns.CATEGORIES) do
        local setting = Settings.RegisterAddOnSetting(category, "JustQuiet_" .. cat.key, cat.key,
            s.categories, Settings.VarType.Boolean, cat.label, cat.default)
        setting:SetValueChangedCallback(ApplyMutes)
        Settings.CreateCheckbox(category, setting, cat.tooltip)
    end

    Settings.RegisterAddOnCategory(category)
    settingsCategory = category
end

-- Events --------------------------------------------------------------------------------

local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("LOOT_CLOSED")
frame:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then
        if type(JustQuietSettings) ~= "table" then JustQuietSettings = {} end
        local s = JustQuietSettings
        if s.enabled == nil then s.enabled = true end
        if type(s.volume) ~= "number" then s.volume = DEFAULT_VOLUME end
        if type(s.categories) ~= "table" then s.categories = {} end
        if type(s.muted) ~= "table" then s.muted = {} end
        for _, cat in ipairs(ns.CATEGORIES) do
            if s.categories[cat.key] == nil then s.categories[cat.key] = cat.default end
        end
        mutedByUs = s.muted
        ApplyMutes()
        BuildOptionsPanel()
    elseif event == "LOOT_CLOSED" then
        -- Auto-loot addons mute pickup sounds while looting and lift them afterwards with
        -- their own copy of UnmuteSoundFile, which the hook above cannot see.
        C_Timer.After(0, ReassertMutes)
        C_Timer.After(0.5, ReassertMutes)
    end
end)

-- Slash command -------------------------------------------------------------------------

SLASH_JUSTQUIET1 = "/justquiet"
SLASH_JUSTQUIET2 = "/jq"
SlashCmdList["JUSTQUIET"] = function(msg)
    local cmd = strlower(strtrim(msg or ""))
    local s = GetSettings()
    if not s then return end
    if cmd == "" or cmd == "config" or cmd == "options" then
        if settingsCategory then
            Settings.OpenToCategory(settingsCategory:GetID())
            return
        end
    elseif cmd == "toggle" then
        s.enabled = not s.enabled
        ApplyMutes()
        print(PREFIX .. " " .. OnOff(s.enabled))
        return
    elseif cmd == "log" then
        s.log = not s.log
        print(PREFIX .. " sound log: " .. OnOff(s.log))
        return
    elseif cmd == "status" then
        print(PREFIX .. " v" .. ADDON_VERSION .. " (sound data " .. tostring(ns.KIT_BUILD) .. ")")
        print("  Enabled: " .. OnOff(s.enabled) .. ", volume " .. tostring(s.volume) .. "%")
        for _, cat in ipairs(ns.CATEGORIES) do
            print("  " .. cat.label .. ": " .. OnOff(s.categories[cat.key]))
        end
        return
    end
    print(PREFIX .. " v" .. ADDON_VERSION)
    print("|cffFFD700/jq|r - Open the options panel")
    print("|cffFFD700/jq toggle|r - Turn JustQuiet on or off")
    print("|cffFFD700/jq status|r - Show settings")
    print("|cffFFD700/jq log|r - Print each quieted sound as it plays")
end
