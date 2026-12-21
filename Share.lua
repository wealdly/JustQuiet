-- SPDX-License-Identifier: GPL-3.0-or-later
-- Copyright (C) 2026 wealdly
-- Turns a profile into text a player can send to someone else, and back.
--
-- The text is "JustQuiet<version>;key=value;...;end". The end mark shows that all of it was
-- copied. Names are escaped, so it holds no spaces, line breaks or chat codes and survives chat
-- windows and web pages. Pasted text is never run: every value read from it is checked, and
-- anything unknown is dropped.
local _, ns = ...

local VERSION = 1
local MAX_NAME = 100 -- bytes
local FISHING_KEYS = { "background", "splashes", "waves", "creaks", "crabs", "frogs", "turtles", "fish", "birds",
    "ambience", "music" }

-- Plain character ranges, not %w and %c: those can take in accented letters on some systems.
local function Escape(text)
    return (text:gsub("[^A-Za-z0-9_%.%-/]", function(c) return ("%%%02X"):format(c:byte()) end))
end

-- "|" starts the game's color, link and texture codes, which a shared name must not carry.
local function Unescape(text)
    text = text:gsub("%%(%x%x)", function(hex) return string.char(tonumber(hex, 16)) end)
    text = text:gsub("[%z\1-\31\127|]", "")
    if #text > MAX_NAME then
        -- cut without leaving part of a character behind
        text = text:sub(1, MAX_NAME + 1):gsub("[^\128-\191][\128-\191]*$", "")
    end
    return text:match("^ *(.-) *$")
end

-- The first count characters of a name. Building it from whole characters also drops stray bytes.
function ns.ShortName(name, count)
    local out = {}
    for char in name:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
        if #out == count then break end
        out[#out + 1] = char
    end
    return (table.concat(out):gsub(" +$", ""))
end

-- The IDs whose value in the table is the one asked for.
local function IDList(values, wanted)
    local ids = {}
    for id, value in pairs(values) do
        if value == wanted then ids[#ids + 1] = id end
    end
    table.sort(ids)
    return table.concat(ids, ",")
end

local function NameList(names, custom)
    local out = {}
    for id, name in pairs(names) do
        if custom[id] ~= nil then out[#out + 1] = id .. ":" .. Escape(name) end
    end
    table.sort(out)
    return table.concat(out, ",")
end

function ns.ExportProfile(profile, name)
    local categories, fishing = {}, {}
    for _, cat in ipairs(ns.CATEGORIES) do
        if profile.categories[cat.key] then categories[#categories + 1] = cat.key end
    end
    for _, key in ipairs(FISHING_KEYS) do
        local value = profile.fishing[key]
        if value ~= nil then fishing[#fishing + 1] = key .. ":" .. (value and 1 or 0) end
    end
    local fields = {
        "name=" .. Escape(name),
        "volume=" .. profile.volume,
        "coverage=" .. profile.coverage,
        "categories=" .. table.concat(categories, ","),
        "fishing=" .. table.concat(fishing, ","),
        "level=" .. profile.fishing.level,
        "on=" .. IDList(profile.sounds, true),
        "off=" .. IDList(profile.sounds, false),
        "added=" .. IDList(profile.custom, true),
        "addedoff=" .. IDList(profile.custom, false),
        "labels=" .. NameList(profile.labels, profile.custom),
        "files=" .. NameList(profile.names, profile.custom),
    }
    return "JustQuiet" .. VERSION .. ";" .. table.concat(fields, ";") .. ";end"
end

local function FileID(text)
    local id = tonumber(text)
    if id and id > 0 and id < 2 ^ 31 then return id end
end

local function Percent(text)
    local value = text and text:match("^%d+$") and tonumber(text)
    if value and value <= 100 then return value end
end

-- Returns the profile and its name, or nil and why not: "bad" or "newer".
function ns.ImportProfile(text)
    local version, body = (text or ""):gsub("%s+", ""):match("JustQuiet(%d+);(.-);end")
    if not version then return nil, "bad" end
    if tonumber(version) > VERSION then return nil, "newer" end
    local fields = {}
    for key, value in body:gmatch("(%a+)=([^;]*)") do fields[key] = value end

    local profile = { categories = {}, sounds = {}, custom = {}, labels = {}, names = {}, fishing = {} }
    profile.volume = Percent(fields.volume)
    if fields.coverage == "custom" then
        profile.coverage = "custom"
    elseif fields.coverage and fields.coverage:match("^[123]$") then
        profile.coverage = tonumber(fields.coverage)
    end
    if not profile.volume or not profile.coverage then return nil, "bad" end

    local chosen = "," .. (fields.categories or "") .. ","
    for _, cat in ipairs(ns.CATEGORIES) do
        if chosen:find("," .. cat.key .. ",", 1, true) then profile.categories[cat.key] = true end
    end
    local fishing = "," .. (fields.fishing or "") .. ","
    for _, key in ipairs(FISHING_KEYS) do
        local value = fishing:match("," .. key .. ":([01]),")
        if value then profile.fishing[key] = value == "1" end
    end
    profile.fishing.level = Percent(fields.level) or 0

    local listed = {}
    for _, entry in ipairs(ns.SOUNDS) do listed[entry[1]] = true end
    local function ReadIDs(field, into, value, known)
        for digits in (fields[field] or ""):gmatch("%d+") do
            local id = FileID(digits)
            if id and (not known or known[id]) then into[id] = value end
        end
    end
    ReadIDs("on", profile.sounds, true, listed)
    ReadIDs("off", profile.sounds, false, listed)
    ReadIDs("added", profile.custom, true)
    ReadIDs("addedoff", profile.custom, false)
    local function ReadNames(field, into)
        for digits, escaped in (fields[field] or ""):gmatch("(%d+):([^,]*)") do
            local id, name = FileID(digits), Unescape(escaped)
            if id and profile.custom[id] ~= nil and name ~= "" then into[id] = name end
        end
    end
    ReadNames("labels", profile.labels)
    ReadNames("files", profile.names)
    return profile, Unescape(fields.name or "")
end
