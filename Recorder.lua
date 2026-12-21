-- SPDX-License-Identifier: GPL-3.0-or-later
-- Copyright (C) 2026 wealdly
-- The sound recorder: a small window that records for a moment, then lists what it caught.
--
-- Addons are told of sounds the interface plays, never of a sound the game engine plays. So for
-- spells, loot and creatures nearby only the ID is kept; which sounds they can make is looked up
-- afterwards in the companion name index. Nothing here listens unless a recording is running.
local _, ns = ...
local L = ns.L or setmetatable({}, { __index = function(_, key) return key end })
local core = ns.core

local MAX_SECONDS = 60
local MAX_LOOKUPS = 300 -- different sounds, spells and items looked up, newest first
local MAX_CREATURES = 40
local MAX_MERGED = 40   -- a kind of noise with more files than this gets a row for each sound kit
local LOOT_KIT, COIN_KIT = 1279, 120
local BINDING = "JUSTQUIET_RECORD"

BINDING_HEADER_JUSTQUIET = "JustQuiet"
BINDING_NAME_JUSTQUIET_RECORD = L["Start or stop recording sounds"]

local recording     -- { events, byKey, casts, loot, creatures, clock, level, started } while recording, else nil
local waitingEvents -- a recording that ended in combat, read when combat ends
local heard         -- rows found by the last recording, newest first; nil before the first
local unmatched     -- names of what was caught but has no sound in the index
local listProblem   -- why there is no list, if something went wrong
local filter = "all"
local window
local Refresh       -- redraws the window; set below

local function IsSecret(value)
    return issecretvalue ~= nil and issecretvalue(value)
end

local function InCombat()
    return InCombatLockdown ~= nil and InCombatLockdown()
end

-- Recording -----------------------------------------------------------------------------

local function Record(kind, id, source)
    if IsSecret(id) or type(id) ~= "number" then return end
    local key = kind .. id .. source
    local event = recording.byKey[key]
    if not event then
        event = { kind = kind, id = id, source = source, count = 0 }
        recording.byKey[key] = event
        recording.events[#recording.events + 1] = event
    end
    recording.clock = recording.clock + 1
    event.count, event.last = event.count + 1, recording.clock
    recording.level = recording.level + 5 -- kicks the meter
    return event
end

local function RecordInterface(kind, id)
    if recording and not core.IsReplaying() then Record(kind, id, "interface") end
end

-- One cast is reported when it starts and when it lands, and once for each unit frame showing
-- the caster, so casts are told apart by their GUID.
local function RecordCast(unit, castGUID, spellID)
    if IsSecret(unit) or IsSecret(spellID) then return end
    local source = "others"
    if unit == "player" or unit == "pet" or unit == "vehicle" then source = "mine" end
    if IsSecret(castGUID) or castGUID == nil then
        Record("spell", spellID, source)
        return
    end
    local seen = recording.casts[castGUID]
    if seen then
        if seen.source == source or source == "others" then return end
        seen.count = seen.count - 1 -- first reported by another frame: it is the player's own
    end
    recording.casts[castGUID] = Record("spell", spellID, source)
end

-- Links are gone once a slot is emptied, so they are noted when the loot appears.
local function NoteLoot()
    recording.loot = {}
    for slot = 1, GetNumLootItems() do
        local link = GetLootSlotLink(slot)
        if not IsSecret(link) then recording.loot[slot] = link or "" end
    end
end

local function RecordLoot(slot)
    if IsSecret(slot) then return end
    local link = recording.loot[slot]
    if not link then return end
    recording.loot[slot] = nil
    Record("loot", link == "" and COIN_KIT or LOOT_KIT, "mine") -- coins have no link
    local itemID = tonumber(string.match(link, "item:(%d+)"))
    if itemID then
        Record("item", itemID, "mine").name = string.gsub(string.match(link, "%[(.-)%]") or "", "%s*|A.-|a", "")
    end
end

-- What a creature looks like decides its sounds, and only a model frame tells what that is.
-- Each name is looked at once a recording, since every look loads a model.
local model
local function RecordCreature(unit)
    if IsSecret(unit) then return end
    local exists, isPlayer, name = UnitExists(unit), UnitIsPlayer(unit), UnitName(unit)
    if IsSecret(exists) or IsSecret(isPlayer) or IsSecret(name) then return end
    if not exists or isPlayer or not name or recording.creatures[name] or recording.nearby >= MAX_CREATURES then return end
    recording.creatures[name] = true
    recording.nearby = recording.nearby + 1
    model = model or CreateFrame("PlayerModel")
    -- The game refuses this for units it keeps secret.
    local ok, display = pcall(function()
        model:SetUnit(unit)
        return model:GetDisplayInfo()
    end)
    model:ClearModel()
    if not ok or IsSecret(display) then display = 0 end -- named later as having no known sound
    local event = Record("creature", display, "nearby")
    event.names = event.names or {}
    event.names[#event.names + 1] = name
end

-- A hook cannot be taken off again, so these wait until the player first records.
local hooked = false
local function HookSounds()
    if hooked then return end
    hooked = true
    hooksecurefunc("PlaySound", function(kit) RecordInterface("kit", kit) end)
    hooksecurefunc("PlaySoundFile", function(file) RecordInterface("file", file) end)
    if not C_Sound then return end
    if C_Sound.PlaySound then
        hooksecurefunc(C_Sound, "PlaySound", function(kit) RecordInterface("kit", kit) end)
    end
    if C_Sound.PlaySoundWithOptions then
        hooksecurefunc(C_Sound, "PlaySoundWithOptions", function(options)
            if not IsSecret(options) and type(options) == "table" then RecordInterface("kit", options.soundKitID) end
        end)
    end
end

-- Reading a recording -------------------------------------------------------------------

-- The files in a sound kit, from the index's "kit:file,step,step" line.
local function KitFiles(data, kit)
    -- The lines are in order of kit, so halve the text until the line turns up.
    local low, high, steps = 1, #data.kits, nil
    while low <= high and not steps do
        local mid = math.floor((low + high) / 2)
        local at, _, found, rest = string.find(data.kits, "\n(%d+):([^\n]*)", mid)
        found = tonumber(found)
        if found == kit then
            steps = rest
        elseif not found or found > kit then
            high = mid - 1
        else
            low = at + 1
        end
    end
    if not steps then return ns.KIT_FILES[kit] end
    local files, id = {}, 0
    for step in string.gmatch(steps, "%d+") do
        id = id + tonumber(step)
        files[#files + 1] = id
    end
    return files
end

-- The kits in text such as "12 34".
local function ToKits(text)
    local kits = {}
    for kit in string.gmatch(text, "%d+") do kits[#kits + 1] = tonumber(kit) end
    return kits
end

-- What follows an ID in one of the index's ",id,id,;kit kit" lists, or "".
local function KitsOf(lines, id)
    local at = string.find(lines, "," .. id .. ",", 1, true)
    return at and string.match(lines, ";([^\n]*)", at) or ""
end

-- Kinds of creature noise in the index, in the order they are listed.
local NOISES = { "f", "a", "h", "o" }
local NOISE_LABELS = { f = L["footsteps"], a = L["attacks"], h = L["injury and death"], o = L["other noises"] }

-- The files of a row that JustQuiet does not quiet yet.
local function FreshFiles(row)
    local fresh = {}
    for _, fileID in ipairs(row.files) do
        if not core.IsCovered(fileID) and not core.NotPlayedHere(fileID) then fresh[#fresh + 1] = fileID end
    end
    return fresh
end

-- Turn what was recorded into rows. Kits with the same files are one sound to the player.
local function ReadRecording(events)
    waitingEvents, listProblem, heard, unmatched = nil, nil, {}, {}
    if #events == 0 then return end
    local data = core.Names()
    if not (data and data.kits and data.spells and data.items and data.creatures) then
        listProblem = L["Recorded sounds cannot be looked up: the JustQuiet sound names addon is missing, out of date or switched off."]
        return
    end
    table.sort(events, function(a, b) return a.last > b.last end)
    local byFiles = {}
    local function Add(event, files, name, what)
        if not files or #files == 0 then return end
        local key = table.concat(files, ",")
        local row = byFiles[key]
        if not row then
            row = { files = files, sources = {}, names = {}, what = what, count = 0, last = 0, nextPlay = 1 }
            byFiles[key] = row
            heard[#heard + 1] = row
        end
        -- Being nearby is not being heard. One cast can bring the same files in several kits.
        if event.kind ~= "creature" and row.counted ~= event then
            row.count, row.heard, row.counted = row.count + event.count, true, event
        end
        row.sources[event.source] = true
        if event.last > row.last then row.last = event.last end
        if name and not row.names[name] then
            row.names[name] = true
            row.names[#row.names + 1] = name
        end
    end
    local function NotMatched(name)
        if not unmatched[name] then
            unmatched[name] = true
            unmatched[#unmatched + 1] = name
        end
    end
    -- One row for each kind of noise a creature makes, whatever the ground or the mood.
    local function AddCreature(event)
        local noises = {}
        for kind, kits in string.gmatch(KitsOf(data.creatures, event.id), "(%a)([%d ]+)") do noises[kind] = ToKits(kits) end
        for _, kind in ipairs(NOISES) do
            local all, seen, each = {}, {}, {}
            for _, kit in ipairs(noises[kind] or {}) do
                local files = KitFiles(data, kit) or {}
                each[#each + 1] = files
                for _, fileID in ipairs(files) do
                    if not seen[fileID] then
                        seen[fileID] = true
                        all[#all + 1] = fileID
                    end
                end
            end
            table.sort(all)
            if #all <= MAX_MERGED then each = { all } end
            for _, files in ipairs(each) do
                for _, name in ipairs(event.names) do Add(event, files, name, NOISE_LABELS[kind]) end
            end
        end
        if next(noises) == nil then
            for _, name in ipairs(event.names) do NotMatched(name) end
        end
    end
    local lookups = 0
    for _, event in ipairs(events) do
        if event.kind == "creature" then
            AddCreature(event)
        elseif event.count > 0 and lookups < MAX_LOOKUPS then
            lookups = lookups + 1
            if event.kind == "file" then
                Add(event, { event.id })
            elseif event.kind == "kit" then
                local files = KitFiles(data, event.id)
                if files then Add(event, files) else NotMatched(L["Sound kit %d"]:format(event.id)) end
            elseif event.kind == "loot" then
                Add(event, KitFiles(data, event.id), L["Loot"])
            elseif event.kind == "item" then
                for _, kit in ipairs(ToKits(KitsOf(data.items, event.id))) do
                    Add(event, KitFiles(data, kit), event.name, L["looted"])
                end
            else
                local spell = core.SpellName(event.id) or L["Spell %d"]:format(event.id)
                local kits = ToKits(KitsOf(data.spells, event.id))
                for _, kit in ipairs(kits) do Add(event, KitFiles(data, kit), spell) end
                if #kits == 0 then NotMatched(spell) end
            end
        end
    end
    -- What was heard comes before what was only near.
    table.sort(heard, function(a, b)
        if a.heard ~= b.heard then return a.heard == true end
        if a.last ~= b.last then return a.last > b.last end
        return a.files[1] < b.files[1]
    end)
end

local listener = CreateFrame("Frame")
listener:SetScript("OnEvent", function(self, event, unit, castGUID, spellID)
    if event == "PLAYER_REGEN_ENABLED" then
        self:UnregisterEvent(event)
        if waitingEvents then
            ReadRecording(waitingEvents)
            Refresh()
        end
    elseif not recording then
        return
    elseif event == "LOOT_READY" or event == "LOOT_OPENED" then
        NoteLoot()
    elseif event == "LOOT_SLOT_CLEARED" then
        RecordLoot(unit)
    elseif event == "NAME_PLATE_UNIT_ADDED" then
        RecordCreature(unit)
    elseif event == "PLAYER_TARGET_CHANGED" then
        RecordCreature("target")
    elseif event == "UPDATE_MOUSEOVER_UNIT" then
        RecordCreature("mouseover")
    else
        RecordCast(unit, castGUID, spellID)
    end
end)

local LISTEN_TO = {
    "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_SUCCEEDED", "LOOT_READY", "LOOT_OPENED", "LOOT_SLOT_CLEARED",
    "NAME_PLATE_UNIT_ADDED", "PLAYER_TARGET_CHANGED", "UPDATE_MOUSEOVER_UNIT",
}

local function StopListening()
    recording = nil
    for _, event in ipairs(LISTEN_TO) do listener:UnregisterEvent(event) end
end

-- Loading the index and searching it takes a moment. In combat that would cost frames, and the
-- game stops scripts that run too long there, so it waits until the fight is over.
local function StopRecording()
    local events = recording.events
    StopListening()
    if InCombat() then
        waitingEvents = events
        listener:RegisterEvent("PLAYER_REGEN_ENABLED")
    else
        ReadRecording(events)
    end
    Refresh()
end

local function StartRecording()
    HookSounds()
    heard, listProblem, waitingEvents, filter = nil, nil, nil, "all"
    local this = { events = {}, byKey = {}, casts = {}, loot = {}, creatures = {}, nearby = 0, clock = 0, level = 0, started = GetTime() }
    recording = this
    if window then
        PanelTemplates_SetTab(window, 1)
        window.scroll:SetScrollPercentage(0, true)
    end
    for _, event in ipairs(LISTEN_TO) do listener:RegisterEvent(event) end
    NoteLoot()
    for i = 1, MAX_CREATURES do RecordCreature("nameplate" .. i) end
    RecordCreature("target")
    C_Timer.After(MAX_SECONDS, function()
        if recording == this then StopRecording() end
    end)
    Refresh()
end

-- The window ----------------------------------------------------------------------------
-- A standard game window holding a tinkerer's gadget: a brass cog that turns while recording,
-- with a red lamp for a button and a meter that jumps when something is caught.

local MEDIA = "Interface\\AddOns\\JustQuiet\\Media\\" -- drawn by tools/gen_media.py
local BOOM_BOX, GIZMO = "Interface\\Icons\\INV_Gizmo_GoblinBoomBox_01", "Interface\\Icons\\INV_Gizmo_03"
local WHITE = "Interface\\Buttons\\WHITE8X8"
local WIDTH, SMALL_HEIGHT = 384, 142
local ROWS, ROW_HEIGHT, ROW_WIDTH = 7, 32, 344
local ROW_TEXT = ROW_WIDTH - 62
local LIST_HEIGHT = ROWS * ROW_HEIGHT + 8
local SEGMENTS = 16
local FILTERS = {
    { key = "all", label = L["All"] },
    { key = "interface", label = L["Interface"] },
    { key = "mine", label = L["Mine"] },
    { key = "others", label = L["Others"] },
    { key = "nearby", label = L["Nearby"] },
}
local shownRows = {} -- the rows the filter lets through that are not quieted yet

local function Label(row)
    if not row.label then row.label = core.ResultLabel(row.fresh[1]) end
    return row.label
end

local function Detail(row)
    local parts = {}
    if #row.names > 0 then
        parts[1] = table.concat(row.names, ", ", 1, math.min(#row.names, 2))
        parts[#parts + 1] = row.what
        parts[#parts + 1] = L["likely"]
    else
        parts[1] = L["Interface"]
    end
    if row.count > 1 then parts[#parts + 1] = "x" .. row.count end
    return table.concat(parts, "  -  ")
end

local function Text(parent, font, justify)
    local text = parent:CreateFontString(nil, "OVERLAY", font)
    text:SetJustifyH(justify or "LEFT")
    text:SetWordWrap(false)
    return text
end

local function Fill(parent, layer, r, g, b, a)
    local texture = parent:CreateTexture(nil, layer)
    texture:SetTexture(WHITE)
    texture:SetVertexColor(r, g, b, a)
    return texture
end

local function ShowRowTooltip(line)
    local row = line.row
    if not row then return end
    GameTooltip:SetOwner(line, "ANCHOR_RIGHT")
    GameTooltip:SetText(Label(row), 1, 1, 1)
    if #row.names > 0 then
        GameTooltip:AddLine(L["The game does not say which sounds it played. Play this one to check."], 0.8, 0.8, 0.8, true)
    else
        GameTooltip:AddLine(L["Heard %d times."]:format(row.count))
    end
    if row.sources.nearby then GameTooltip:AddLine(L["Other creatures can share this sound."], 0.8, 0.8, 0.8, true) end
    if #row.fresh > 1 then
        GameTooltip:AddLine(L["This sound has %d variants. Each click on Play plays the next one, and adding it adds them all."]:format(#row.fresh),
            0.8, 0.8, 0.8, true)
    end
    GameTooltip:Show()
end

local function PlayRow(row)
    if row.nextPlay > #row.fresh then row.nextPlay = 1 end
    core.Preview(row.fresh[row.nextPlay])
    row.nextPlay = row.nextPlay + 1
end

local function CreateRow(parent, index)
    local line = CreateFrame("Button", nil, parent)
    line:SetSize(ROW_WIDTH, ROW_HEIGHT)
    line:SetPoint("TOPLEFT", 4, -4 - (index - 1) * ROW_HEIGHT)
    line:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    line.check = CreateFrame("CheckButton", nil, line, "UICheckButtonTemplate")
    line.check:SetSize(24, 24)
    line.check:SetPoint("LEFT", 2, 0)
    line.play = CreateFrame("Button", nil, line)
    line.play:SetSize(24, 24)
    line.play:SetPoint("RIGHT", -4, 0)
    line.play:SetNormalTexture(MEDIA .. "Play")
    line.play:SetHighlightTexture(MEDIA .. "Play", "ADD")
    line.play:SetPushedTexture(MEDIA .. "Play")
    line.play:GetPushedTexture():SetVertexColor(0.6, 0.6, 0.6)
    line.name = Text(line, "GameFontHighlightSmall")
    line.name:SetPoint("TOPLEFT", 28, -4)
    line.name:SetWidth(ROW_TEXT)
    line.detail = Text(line, "GameFontDisableSmall")
    line.detail:SetPoint("BOTTOMLEFT", 28, 4)
    line.detail:SetWidth(ROW_TEXT)
    local function Tick()
        line.row.pick = not line.row.pick
        Refresh()
    end
    line:SetScript("OnClick", Tick)
    line.check:SetScript("OnClick", Tick)
    line.play:SetScript("OnClick", function() PlayRow(line.row) end)
    line:SetScript("OnEnter", ShowRowTooltip)
    line:SetScript("OnLeave", function() GameTooltip:Hide() end)
    line.play:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(L["Play"], 1, 1, 1)
        GameTooltip:Show()
    end)
    line.play:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return line
end

local function AddTicked()
    local ids = {}
    for _, row in ipairs(shownRows) do
        if row.pick then
            for _, fileID in ipairs(row.fresh) do ids[#ids + 1] = fileID end
            row.pick = false
        end
    end
    if #ids == 0 then return end
    core.AddSounds(ids)
    Refresh()
end

local function CreateRecordButton(parent)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(62, 62)
    button.cog = button:CreateTexture(nil, "BORDER")
    button.cog:SetTexture(MEDIA .. "Cog")
    button.cog:SetAllPoints()
    button.lamp = button:CreateTexture(nil, "ARTWORK")
    button.lamp:SetTexture(MEDIA .. "Lamp")
    button.lamp:SetSize(28, 28)
    button.lamp:SetPoint("CENTER")
    button.stop = Fill(button, "OVERLAY", 1, 0.95, 0.85, 0.95)
    button.stop:SetSize(9, 9)
    button.stop:SetPoint("CENTER")
    button:SetHighlightTexture(MEDIA .. "Cog", "ADD")
    button:GetHighlightTexture():SetAlpha(0.25)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(recording and L["Stop"] or L["Start recording"], 1, 1, 1)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return button
end

local function ShowTime()
    local seconds = math.floor(GetTime() - recording.started)
    window.status:SetText(L["Recording"] .. "  " .. ("%d:%02d"):format(math.floor(seconds / 60), seconds % 60))
    local caught = 0
    for _, event in ipairs(recording.events) do
        if event.kind ~= "creature" and event.count > 0 then caught = caught + 1 end
    end
    local hint = L["%d caught so far"]:format(caught)
    if recording.nearby > 0 then hint = hint .. "\n" .. L["%d creatures nearby"]:format(recording.nearby) end
    window.hint:SetText(hint)
end

-- Light the meter up to a level, green to red.
local function ShowLevel(level)
    for i, segment in ipairs(window.meter) do
        local on = i <= level and 1 or 0.18
        local heat = (i - 1) / (SEGMENTS - 1)
        segment:SetVertexColor(math.min(1, 0.3 + heat * 1.2) * on, math.min(1, 1.7 - heat * 1.5) * 0.8 * on, 0.1 * on)
    end
end

-- The moving parts. Runs only while recording.
local angle, sinceTime = 0, 0
local function Animate(_, elapsed)
    angle = (angle - elapsed * 1.5) % (2 * math.pi)
    window.record.cog:SetRotation(angle)
    local glow = 0.8 + 0.2 * math.sin(GetTime() * 5)
    window.record.lamp:SetVertexColor(glow, glow, glow)
    recording.level = math.max(0, math.min(SEGMENTS, recording.level) - elapsed * 12)
    ShowLevel(recording.level)
    sinceTime = sinceTime + elapsed
    if sinceTime >= 0.2 then
        sinceTime = 0
        ShowTime()
    end
end

local function CreateWindow()
    window = CreateFrame("Frame", "JustQuietRecorder", UIParent, "PortraitFrameTemplate")
    window:Hide()
    window:SetFrameStrata("FULLSCREEN_DIALOG") -- where the options window is, so it opens above it
    window:SetToplevel(true)
    window:SetClampedToScreen(true)
    window:SetMovable(true)
    window:EnableMouse(true)
    window:SetWidth(WIDTH)
    window:SetTitle(L["Sound recorder"])
    window:SetPortraitToAsset((GetFileIDFromPath(BOOM_BOX) or 0) > 0 and BOOM_BOX or GIZMO)
    window:RegisterForDrag("LeftButton")
    window:SetScript("OnDragStart", function(self) self:StartMoving() end)
    window:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        -- Kept by its top left corner, so the window grows downwards when the list opens.
        core.Saved().recorder = { x = self:GetLeft(), y = self:GetTop() }
        self:PlaceWindow()
    end)
    function window:PlaceWindow()
        local at = core.Saved().recorder
        self:ClearAllPoints()
        if at then
            self:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", at.x, at.y)
        else
            self:SetPoint("TOP", 0, -140)
        end
    end
    -- Not on hide: the game also hides the window with the rest of the interface.
    window.CloseButton:SetScript("OnClick", function()
        if recording then StopListening() end
        window:Hide()
    end)

    window.hint = Text(window, "GameFontHighlightSmall")
    window.hint:SetPoint("TOPLEFT", 64, -27)
    window.hint:SetSize(WIDTH - 76, 36)
    window.hint:SetJustifyV("MIDDLE")
    window.hint:SetWordWrap(true)
    window.hint:SetMaxLines(3)

    window.record = CreateRecordButton(window)
    window.record:SetPoint("TOPLEFT", 12, -70)
    window.record:SetScript("OnClick", function() ns.ToggleRecording() end)
    local display = CreateFrame("Frame", nil, window, "InsetFrameTemplate")
    display:SetPoint("TOPLEFT", 82, -76)
    display:SetSize(WIDTH - 94, 50)
    display.Bg:SetVertexColor(0.25, 0.22, 0.2)
    window.status = Text(display, "GameFontNormal")
    window.status:SetPoint("TOPLEFT", 10, -9)
    window.status:SetWidth(WIDTH - 114)
    window.status:SetTextColor(1, 0.7, 0.2)
    window.meter = {}
    local step = (WIDTH - 114) / SEGMENTS
    for i = 1, SEGMENTS do
        local segment = Fill(display, "ARTWORK", 0, 0, 0, 1)
        segment:SetSize(step - 2, 9)
        segment:SetPoint("BOTTOMLEFT", 10 + (i - 1) * step, 9)
        window.meter[i] = segment
    end

    -- The list, hidden until there is one.
    local list = CreateFrame("Frame", nil, window, "InsetFrameTemplate")
    window.list = list
    list:SetPoint("TOPLEFT", 10, -SMALL_HEIGHT + 4)
    list:SetSize(WIDTH - 16, LIST_HEIGHT)
    window.lines = {}
    for i = 1, ROWS do window.lines[i] = CreateRow(list, i) end
    local scroll = CreateFrame("EventFrame", nil, list, "MinimalScrollBar")
    window.scroll = scroll
    scroll:SetPoint("TOPRIGHT", -7, -5)
    scroll:SetPoint("BOTTOMRIGHT", -7, 5)
    scroll:RegisterCallback("OnScroll", function() window:DrawRows() end, window)
    list:EnableMouseWheel(true)
    list:SetScript("OnMouseWheel", function(_, delta) scroll:ScrollStepInDirection(-delta) end)
    window.empty = Text(list, "GameFontDisable", "CENTER")
    window.empty:SetPoint("LEFT", 16, 0)
    window.empty:SetPoint("RIGHT", -16, 0)

    window.add = CreateFrame("Button", nil, window, "UIPanelButtonTemplate")
    window.add:SetSize(WIDTH - 20, 24)
    window.add:SetPoint("BOTTOM", 2, 9)
    window.add:SetScript("OnClick", AddTicked)

    window.minTabWidth, window.maxTabWidth = 56, 70
    for i, entry in ipairs(FILTERS) do
        local tab = CreateFrame("Button", "JustQuietRecorderTab" .. i, window, "PanelTabButtonTemplate", i)
        tab:SetText(entry.label)
        if i == 1 then tab:SetPoint("TOPLEFT", window, "BOTTOMLEFT", 11, 2) end
        tab:SetScript("OnClick", function()
            filter = entry.key
            PanelTemplates_SetTab(window, i)
            Refresh()
            scroll:SetScrollPercentage(0, true)
        end)
    end
    PanelTemplates_SetNumTabs(window, #FILTERS)
    PanelTemplates_SetTab(window, 1)

    function window:DrawRows()
        local offset = math.floor((scroll:GetScrollPercentage() or 0) * math.max(0, #shownRows - ROWS) + 0.5)
        for i, each in ipairs(self.lines) do
            local row = shownRows[offset + i]
            each.row = row
            each:SetShown(row ~= nil)
            if row then
                each.name:SetText(Label(row))
                each.detail:SetText(Detail(row))
                each.check:SetChecked(row.pick == true)
            end
        end
    end
    window:PlaceWindow()
end

-- What the window says, by state. Returns the status, the hint and whether the list shows.
local function Describe(hiddenCount)
    if waitingEvents then
        return L["Recording finished"], L["The list appears when you leave combat."], false
    elseif listProblem then
        return L["No list"], listProblem, false
    elseif not heard then
        return L["Ready to record"], L["Click the button, let the sound play, then click it again."], false
    end
    local notes = {}
    if hiddenCount > 0 then notes[1] = L["%d more are already quieted."]:format(hiddenCount) end
    if #unmatched > 0 then
        notes[#notes + 1] = L["No sound is known for: %s."]:format(table.concat(unmatched, ", "))
    end
    if #heard == 0 then
        if #notes == 0 then notes[1] = L["Ambience and plain weapon swings cannot be recorded."] end
        return L["No sounds were found."], table.concat(notes, " "), false
    end
    table.insert(notes, 1, L["Play to check, then tick the ones to quiet."])
    return L["Sounds found: %d"]:format(#shownRows), table.concat(notes, " "), true
end

Refresh = function()
    if not window then return end
    local hidden, picked = 0, 0
    for i = #shownRows, 1, -1 do shownRows[i] = nil end
    for _, row in ipairs(heard or {}) do
        if filter == "all" or row.sources[filter] then
            row.fresh = FreshFiles(row)
            if #row.fresh == 0 then
                hidden = hidden + 1
                row.pick = false
            else
                shownRows[#shownRows + 1] = row
                if row.pick then picked = picked + 1 end
            end
        end
    end
    window.record.stop:SetShown(recording ~= nil)
    window:SetScript("OnUpdate", recording and Animate or nil)
    local status, hint, showList
    if not recording then status, hint, showList = Describe(hidden) end
    window.list:SetShown(showList == true)
    window.add:SetShown(showList == true)
    for _, tab in ipairs(window.Tabs) do tab:SetShown(showList == true) end
    window:SetHeight(showList and SMALL_HEIGHT + LIST_HEIGHT + 34 or SMALL_HEIGHT)
    if recording then
        ShowTime()
        return
    end
    window.record.lamp:SetVertexColor(0.75, 0.75, 0.75)
    ShowLevel(0)
    window.status:SetText(status)
    window.hint:SetText(hint)
    if not showList then return end
    local extra = math.max(0, #shownRows - ROWS)
    window.scroll:SetVisibleExtentPercentage(extra > 0 and ROWS / #shownRows or 1)
    window.scroll:SetPanExtentPercentage(extra > 0 and math.min(1, 2 / extra) or 1)
    window.scroll:SetShown(extra > 0)
    window.empty:SetText(#shownRows == 0 and L["Nothing here"] or "")
    window:DrawRows()
    if core.IsDisabled() then
        window.add:SetText(L["JustQuiet is off."])
    elseif picked > 0 then
        window.add:SetText(L["Quiet ticked sounds (%d)"]:format(picked))
    else
        window.add:SetText(L["Quiet ticked sounds"])
    end
    window.add:SetEnabled(picked > 0 and not core.IsDisabled())
end

ns.RefreshRecorder = Refresh

local function OpenRecorder()
    if not window then CreateWindow() end
    window:Show()
    window:Raise()
    Refresh()
end

function ns.ToggleRecording()
    OpenRecorder()
    if recording then StopRecording() else StartRecording() end
end

-- Called by the key binding (Bindings.xml).
function JustQuiet_ToggleRecording()
    ns.ToggleRecording()
end

-- Options -------------------------------------------------------------------------------

-- What another key press already does, for the question before taking it over.
local function KeyInUse(key)
    if key == "" then return nil end
    local action = GetBindingAction(key)
    if not action or action == "" or action == BINDING then return nil end
    return _G["BINDING_NAME_" .. action] or action
end

local function SetKey(key)
    if InCombat() then return end -- the game does not let addons change keys in combat
    local old = { GetBindingKey(BINDING) }
    for _, each in ipairs(old) do SetBinding(each) end
    if key ~= "" then SetBinding(key, BINDING) end
    SaveBindings(GetCurrentBindingSet())
end

-- The recorder's part of the Your sounds page. The page lists what it adds.
function ns.AddRecorderOptions(args, order)
    args.recorder = { type = "header", order = order, name = L["Sound recorder"] }
    args.recorderIntro = {
        type = "description", order = order + 1, fontSize = "medium",
        name = L["Can't name the sound that bothers you? Record while it plays, then pick it from the list."],
    }
    args.recorderOpen = {
        type = "execute", order = order + 2, name = L["Open recorder"],
        desc = L["You can also type /jquiet record."] .. "\n\n" .. L["The game does not tell addons which sounds it plays. For spells, loot and creatures near you, the recorder lists the sounds they can make. To include a creature with no nameplate, point at it while recording. Ambience and plain weapon swings are never listed."],
        func = OpenRecorder,
    }
    args.recorderKey = {
        type = "keybinding", order = order + 3, name = L["Hotkey"],
        desc = L["Starts recording from anywhere. Press it again to stop and see the list."],
        disabled = InCombat,
        get = function() return (GetBindingKey(BINDING)) end,
        set = function(_, key) SetKey(key) end,
        confirm = function(_, key)
            local use = KeyInUse(key)
            return use and L["%s is already used for: %s. Use it for the recorder instead?"]:format(key, use) or false
        end,
    }
end
