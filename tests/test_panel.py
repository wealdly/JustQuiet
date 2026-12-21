"""Options panel test (pip install lupa).

The options are an AceConfig table. This test checks that JustQuiet never touches Blizzard's
Settings API (its entries taint action button clicks), that checkboxes store a choice only when
it differs from what Coverage or the category gives, that Reset all clears choices, that the
Your sounds page adds and removes rows, and that a sound the player added that later joined
the list moves to a per-sound choice. It also checks that Play plays the file itself, and
that a kit is replayed quieter only while every listed file in it is muted, and that the
the player's own eating, drinking, skinning and fishing replay their sound at the Volume level,
and the bobber splash is muted unless the player's line is out. On the Your sounds page it
checks that file IDs and names are listed to try before anything is added, that the name index
loads only on a name search and only for this client, that a sound's kit family is offered
after it is added, and that a sound can be renamed. The name search is compared with a
plain line-by-line search, and the find box is checked to search a moment after typing stops
and to keep the cursor.
Run: python tests/test_panel.py
"""
import os
import re
import sys

import lupa.lua51 as lua51

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ace_db  # noqa: E402
from ace_db import fishing_saved, settings  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FILES = ["Categories.lua", "Sounds.lua", "KitMap_Retail.lua", "KitMap_Forever.lua", "Share.lua", "Core.lua", "Recorder.lua"]

STUBS = r"""
WOW_PROJECT_MAINLINE, WOW_PROJECT_CAMELOT = 1, 18
WOW_PROJECT_ID = PROJECT
SOUNDKIT = { IG_SPELLBOOK_OPEN = 829 }
muted = {}
function MuteSoundFile(id) muted[id] = true end
function UnmuteSoundFile(id) muted[id] = nil end
hooks = {}
function hooksecurefunc(a, b, c)
    if type(a) ~= "table" then hooks[a] = b; return end
    local orig = a[b]
    a[b] = function(...) local r = orig(...); c(...); return r end
end
played = {}
C_Sound = { PlaySoundWithOptions = function(o) played[#played + 1] = { kit = o.soundKitID, volume = o.volumeOverride } end }
function PlaySoundFile(id) played[#played + 1] = { file = id } end
C_Timer = { After = function(_, fn) fn() end }
frames = {}
function CreateFrame()
    local f = { events = {} }
    function f:RegisterEvent(e) self.events[e] = true end
    function f:UnregisterEvent(e) self.events[e] = nil end
    function f:SetScript(_, fn) self.onEvent = fn end
    frames[#frames + 1] = f
    return f
end
SlashCmdList = {}
now = 0
function GetTime() return now end
-- Key bindings, as the game keeps them: key -> action.
bindings, bindingsSaved = {}, 0
function GetBindingKey(action) for key, a in pairs(bindings) do if a == action then return key end end end
function GetBindingAction(key) return bindings[key] or "" end
function SetBinding(key, action) bindings[key] = action end
function SaveBindings() bindingsSaved = bindingsSaved + 1 end
function GetCurrentBindingSet() return 1 end
function strlower(s) return string.lower(s) end
function strtrim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
print = function() end
-- Any use of Blizzard's Settings API is a failure: its entries taint action button clicks.
settingsTouched = false
Settings = setmetatable({}, { __index = function() settingsTouched = true; return function() end end })
notified = 0
options = nil
local registry = {
    RegisterOptionsTable = function(_, name, t) options = t end,
    NotifyChange = function() notified = notified + 1 end,
}
local dialog = {
    OpenFrames = {},
    status = {},
    GetStatusTable = function(self) return self.status end,
    AddToBlizOptions = function() end,
    Open = function() end, Close = function() end,
}
function LibStub(name)
    if name == "AceConfigRegistry-3.0" then return registry end
    if name == "AceConfigDialog-3.0" then return dialog end
    if name == "AceGUI-3.0" then return aceGUI end
end
spellNames = { [433] = "Food", [5004] = "Food", [430] = "Drink", [8613] = "Skinning", [7620] = "Fishing", [100] = "Charge" }
C_Spell = { GetSpellName = function(id) return spellNames[id] end }
-- The name index is a load-on-demand addon: loading it runs its file, if the test gave one.
loadedAddons = {}
namesFile = {}
C_AddOns = {
    GetAddOnMetadata = function() return "test" end,
    LoadAddOn = function(name)
        loadedAddons[#loadedAddons + 1] = name
        if namesFile[name] then assert(loadfile(namesFile[name]))() end
    end,
}
cvars = { Sound_AmbienceVolume = "0.6", Sound_MusicVolume = "0.4" }
cvarWrites = 0
C_CVar = {
    GetCVar = function(name) return cvars[name] end,
    SetCVar = function(name, value) cvars[name] = value; cvarWrites = cvarWrites + 1 end,
}
function fireSpell(e, unit, spellID)
    for _, f in ipairs(frames) do if f.events[e] then f.onEvent(f, e, unit, "cast", spellID) end end
end
function fire(e) for _, f in ipairs(frames) do if f.events[e] then f.onEvent(f, e) end end end
function count(t) local n = 0 for _ in pairs(t) do n = n + 1 end return n end
"""


def load(preset=None, project=1):
    lua = lua51.LuaRuntime(unpack_returned_tuples=True)
    lua.execute("PROJECT = " + str(project) + " " + STUBS)
    ace_db.install(lua)
    ns = lua.table()
    run = lua.eval("function(p, ...) return assert(loadfile(p))(...) end")
    for f in FILES:
        run(os.path.join(ROOT, f), "JustQuiet", ns)
    if preset:
        lua.execute(preset)
    lua.globals().fire("PLAYER_LOGIN")
    return lua, ns


# A stand-in for AceGUI and its edit box. Fire does what AceConfigDialog does on Enter: it
# hands the text to the option, then rebuilds the page, which releases and reacquires the box.
ACE_GUI = r"""
aceGUI = { types = {} }
function aceGUI:RegisterWidgetType(name, constructor) self.types[name] = constructor end
function aceGUI:Create(kind)
    if kind ~= "EditBox" then
        local w = self.types[kind]()
        w:OnAcquire()
        return w
    end
    local w = { type = "EditBox", fired = {}, focus = false, cursor = 0, text = "" }
    w.editbox = {
        HookScript = function(_, _, fn) w.onChanged = fn end,
        GetText = function() return w.text end,
        GetCursorPosition = function() return w.cursor end,
        SetCursorPosition = function(_, n) w.cursor = n end,
        SetFocus = function() w.focus = true end,
    }
    function w:OnAcquire() end
    function w:OnRelease() self.focus = false end
    function w:DisableButton(v) self.noButton = v end
    function w:Fire(_, value)
        self.fired[#self.fired + 1] = value
        local find = options.args.custom.args.find
        find.set(nil, value)
        self:OnRelease()
        self:OnAcquire()
        self.text = find.get()
        self.cursor = 0
    end
    return w
end
function typeInto(w, text)
    w.text, w.cursor = text, #text
    w.onChanged(w.editbox, true)
end
timers = {}
function holdTimers() C_Timer.After = function(_, fn) timers[#timers + 1] = fn end end
function runTimers()
    local due = timers
    timers = {}
    for _, fn in ipairs(due) do fn() end
end
-- The plain search the fast one must agree with: every line, file name and own folder.
function plainCount(query)
    local words, total, own = {}, 0, ""
    for w in string.gmatch(string.lower(query), "%S+") do words[#words + 1] = w end
    for line in string.gmatch(JustQuietNames.names, "[^\n]+") do
        if string.byte(line) == 64 then
            own = string.match(line, "([^/@]*)$")
        else
            local key = own .. "/" .. string.match(line, "^(.*);%d+$")
            local hit = true
            for i = 1, #words do
                if not string.find(key, words[i], 1, true) then hit = false break end
            end
            if hit then total = total + 1 end
        end
    end
    return total
end
"""


def pages(options):
    """Every page by key, the category pages under Categories included."""
    found = dict(options.args.items())
    found.update((k, v) for k, v in found.pop("sounds").args.items() if v.type == "group")
    return found


def opt(node, *path):
    if path and path[0].startswith("sounds_") and path[0] != "sounds_fishing":
        path = ("sounds",) + path
    for key in path:
        node = node.args[key] if node is not None else None
    return node


def cue(g, event, unit, spell):
    before = len(g.played)
    g.fireSpell(event, unit, spell)
    return [(g.played[i].kit, g.played[i].volume) for i in range(before + 1, len(g.played) + 1)]


# Enough of a frame to build the recorder window: it remembers what it was told and does nothing.
WIDGETS = r"""
local function Widget(kind, name, parent)
    local w = { kind = kind, parent = parent, shown = true, scripts = {}, events = {}, value = 0, enabled = true }
    local methods = {
        Show = function(self) self.shown = true end,
        Hide = function(self) self.shown = false; if self.scripts.OnHide then self.scripts.OnHide(self) end end,
        SetShown = function(self, on) self.shown = on and true or false end,
        IsShown = function(self) return self.shown end,
        SetScript = function(self, k, fn) self.scripts[k] = fn end,
        SetText = function(self, text) self.text_ = text end,
        SetHeight = function(self, h) self.height = h end,
        SetChecked = function(self, on) self.checked = on end,
        SetEnabled = function(self, on) self.enabled = on and true or false end,
        GetScrollPercentage = function(self) return self.value end,
        SetScrollPercentage = function(self, v) self.value = v; self.onScroll() end,
        RegisterCallback = function(self, event, fn) if event == "OnScroll" then self.onScroll = fn end end,
        SetVisibleExtentPercentage = function(self, v) self.visible = v end,
        GetPushedTexture = function(self) return Widget("Texture", nil, self) end,
        GetHighlightTexture = function(self) return Widget("Texture", nil, self) end,
        SetTexture = function(self, path) self.texture = path end,
        GetLeft = function() return 10 end, GetTop = function() return 500 end,
        SetPoint = function(self, ...) self.point = { ... } end,
        CreateTexture = function(self) return Widget("Texture", nil, self) end,
        CreateFontString = function(self) return Widget("FontString", nil, self) end,
    }
    if name then _G[name] = w end
    -- Any other widget method is accepted; anything else read before it is set stays nil.
    return setmetatable(w, { __index = function(_, key)
        if methods[key] then return methods[key] end
        if type(key) == "string" and key:match("^[A-Z]") then return function() end end
    end })
end
WidgetFor = Widget
UIParent = Widget("Frame")
GameTooltip = Widget("GameTooltip")
CreateFrame = function(kind, name, parent, template)
    local w = WidgetFor(kind, name, parent)
    if template == "PortraitFrameTemplate" then w.CloseButton, w.Tabs = WidgetFor("Button", nil, w), {} end
    if template == "InsetFrameTemplate" then w.Bg = WidgetFor("Texture", nil, w) end
    if template == "PanelTabButtonTemplate" then parent.Tabs[#parent.Tabs + 1] = w end
    return w
end
function PanelTemplates_SetNumTabs() end
function PanelTemplates_SetTab(frame, id) frame.selectedTab = id end
"""


def recorder(fails):
    """The sound recorder: what it records and ignores, its window in each state, and its key."""
    setup = WIDGETS.replace("local function Widget", "local Widget\nfunction Widget") + r"""
        secrets = {}
        issecretvalue = function(v) return secrets[v] == true end
        timers = {}
        soon = {}
        C_Timer.After = function(s, fn) local list = s == 0 and soon or timers; list[#list + 1] = fn end
        function nextFrame() local due = soon; soon = {}; for _, fn in ipairs(due) do fn() end end
        function runTimers() local due = timers; timers = {}; for _, fn in ipairs(due) do fn() end end
        spellNames[772] = "Rend"; spellNames[116] = "Frostbolt"
        function cast(event, unit, guid, spell)
            for _, f in ipairs(frames) do if f.events[event] then f.onEvent(f, event, unit, guid, spell) end end
        end
        -- The recorder adds a second hook to PlaySound: run both, as the game does.
        hooksecurefunc = function(a, b, c)
            if type(a) ~= "table" then
                local before = hooks[a]
                hooks[a] = function(...) if before then before(...) end b(...) end
                return
            end
            local orig = a[b]
            a[b] = function(...) local r = orig(...); c(...); return r end
        end
        -- Units by token: { name, display, player }. loot is the open loot window's links.
        units, loot = {}, {}
        function UnitExists(u) return units[u] ~= nil end
        function UnitIsPlayer(u) return units[u] ~= nil and units[u].player == true end
        function UnitName(u) return units[u] and units[u].name end
        function GetNumLootItems() return #loot end
        function GetFileIDFromPath() return 1 end
        function GetLootSlotLink(i) return loot[i] or nil end
        local before = CreateFrame
        CreateFrame = function(kind, ...)
            local w = before(kind, ...)
            if kind == "PlayerModel" then
                w.SetUnit = function(self, u)
                    if units[u].refused then error("refused") end
                    self.display = units[u].display; looks = (looks or 0) + 1
                end
                w.GetDisplayInfo = function(self) return self.display or 0 end
                w.ClearModel = function(self) self.display = nil end
            end
            return w
        end
        inCombat = false
        InCombatLockdown = function() return inCombat end
        """
    lua, _ = load(setup, project=18)
    g = lua.globals()
    # The companion addon's two files, in TOC order.
    folder = os.path.join(ROOT, "JustQuiet_Names_Forever", "").replace("\\", "/")
    lua.execute("""local load = C_AddOns.LoadAddOn
        C_AddOns.LoadAddOn = function(name)
            load(name)
            for _, file in ipairs({ "Names.lua", "Spells.lua" }) do assert(loadfile("%s" .. file))() end
        end""" % folder)
    s = settings(g)
    page = opt(g.options, "custom")
    done, sent = "UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_START"

    def click(widget):
        widget.scripts.OnClick(widget)
        g.nextFrame()

    def lines():
        return [w for w in g.JustQuietRecorder.lines.values() if w.shown]

    def texts():
        """Every row of the list, scrolled through: (name, detail)."""
        win, out = g.JustQuietRecorder, []
        extra = round(7 / win.scroll.visible) - 7
        for at in range(0, extra + 1):
            win.scroll.SetScrollPercentage(win.scroll, at / max(1, extra))
            seen = [(w.name.text_, w.detail.text_) for w in lines()]
            out += seen if at == 0 else seen[-1:]
        win.scroll.SetScrollPercentage(win.scroll, 0)
        if len(out) != int(win.status.text_.split()[-1]):
            fails.append(f"the list shows {len(out)} rows but says {win.status.text_}")
        return out

    if g.hooks.PlaySoundFile or any(f.events[done] and not f.events.PLAYER_LOGIN for f in g.frames.values()):
        fails.append("the recorder hooks or listens before anything is recorded")
    page.args.recorderOpen.func()
    win = g.JustQuietRecorder
    if not win.shown or win.list.shown or "Ready" not in win.status.text_ or win.record.stop.shown or win.scripts.OnUpdate:
        fails.append("the recorder does not open small and ready")
    click(win.record)
    g.now = 65
    win.scripts.OnUpdate(win, 1)
    if not win.record.stop.shown or "1:05" not in win.status.text_ or win.list.shown:
        fails.append(f"the window does not show the running time: {win.status.text_}")
    if len(g.loadedAddons):
        fails.append("recording loaded the name index before it was needed")
    # One cast: started and landed, seen on two frames, and only then as the player's.
    g.cast(sent, "target", "a", 772)
    g.cast(done, "nameplate1", "a", 772)
    g.cast(done, "player", "a", 772)
    g.cast(done, "player", "b", 772)
    g.cast(done, "nameplate2", "c", 116)
    # Values the game keeps secret are skipped without being compared or used as a key.
    lua.execute("secrets[666] = true; secrets.hidden = true; secrets.boss1 = true")
    g.cast(done, "nameplate3", "d", 666)
    g.cast(done, "boss1", "e", 116)
    g.hooks.PlaySound(666)
    g.cast(done, "nameplate4", "hidden", 116)
    g.hooks.PlaySound(3)          # a kit JustQuiet does not list
    g.hooks.PlaySoundFile(569738)
    g.hooks.PlaySoundFile("Interface/AddOns/Some/file.ogg")
    lua.execute("C_Sound.PlaySoundWithOptions({ soundKitID = 852 })")
    g.SlashCmdList["JUSTQUIET"]("play 567440")  # trying a sound out is not recorded
    click(win.record)
    if win.record.stop.shown or not win.list.shown or not len(g.loadedAddons):
        fails.append("stopping does not show the list")
    if any(f.events[done] and not f.events.PLAYER_LOGIN for f in g.frames.values()):
        fails.append("the recorder still listens for casts after stopping")
    found = texts()
    rend = [d for n, d in found if "Rend" in d]
    frost = [d for n, d in found if "Frostbolt" in d]
    if not rend or any("x2" not in d or "likely" not in d for d in rend):
        fails.append(f"Rend cast twice is not listed as x2 and likely: {found}")
    if not frost or any("x2" not in d for d in frost):
        fails.append(f"casts with a secret unit were counted, or one with a secret GUID was lost: {frost}")

    def tab(key):
        click(win.Tabs[("all", "interface", "mine", "others", "nearby").index(key) + 1])
        return texts()

    if len(tab("interface")) != 3 or any("likely" in d for _, d in texts()):
        fails.append(f"the Interface tab shows {texts()}")
    if not tab("others") or any("Rend" in d for _, d in texts()):
        fails.append("the player's own cast is listed under Others")
    if not tab("mine") or not all("Rend" in d for _, d in texts()):
        fails.append("the My spells tab shows something else")
    # Nothing ticked: nothing to add. Then play through a sound's variants, tick it and add it.
    if win.add.enabled:
        fails.append("the button to quiet sounds is live with nothing ticked")
    line = next(w for w in lines() if len(w.row.fresh) > 1)
    row = line.row
    before = len(g.played)
    click(line.play)
    click(line.play)
    first, second = g.played[before + 1].file, g.played[before + 2].file
    if first == second:
        fails.append("Play does not go through the variants")
    click(line)
    if not win.add.enabled or "(1)" not in win.add.text_ or not line.check.checked:
        fails.append("ticking a row does not count it")
    # Only the rows on show are added; ticks on other tabs wait. The open window follows the
    # on/off switch.
    tab("interface")
    if win.add.enabled:
        fails.append("a row ticked on another tab can be added from this one")
    tab("mine")
    g.SlashCmdList["JUSTQUIET"]("toggle")
    g.nextFrame()
    if win.add.enabled or "off" not in win.add.text_:
        fails.append("the open window does not notice JustQuiet being switched off")
    g.SlashCmdList["JUSTQUIET"]("toggle")
    g.nextFrame()
    if not win.add.enabled or "(1)" not in win.add.text_:
        fails.append("the open window does not notice JustQuiet being switched on")
    click(win.add)
    if s.custom[first] is not True or s.custom[second] is not True or not g.muted[first]:
        fails.append("the ticked sound's variants were not added and muted")
    if any(w.row == row for w in lines()) or "already quieted" not in win.hint.text_:
        fails.append("an added sound is still offered, or the window does not say it is quieted")
    if opt(g.options, "custom", "c%d" % first) is None:
        fails.append("the Your sounds page does not show the added sound")
    # The first recording's time limit must not end the second one; its own must.
    click(win.record)
    lua.execute("older = timers[1]; newer = timers[2]")
    g.older()
    if not win.record.stop.shown:
        fails.append("an old recording's time limit stopped a new one")
    g.newer()
    if win.record.stop.shown or "No sounds" not in win.status.text_ or win.list.shown:
        fails.append("a recording does not stop by itself, or an empty one is not explained")
    # A spell with several kits of the same files counts once a cast.
    click(win.record)
    g.cast(done, "player", "kits", 16350)
    click(win.record)
    if any("x" in d.split("likely")[-1] for _, d in texts()):
        fails.append(f"one cast is counted several times: {texts()}")
    # Loot and creatures: the sounds they can make, from the item and creature lists.
    lua.execute("""
        units.nameplate1 = { name = "Crab", display = 342 }
        units.nameplate6 = { name = "Second Crab", display = 342 }
        units.nameplate2 = { name = "Crab", display = 342 }
        units.nameplate3 = { name = "Someone", display = 49, player = true }
        units.nameplate4 = { name = "Shade", refused = true }
        units.nameplate5 = { name = "Hidden", display = 342 }; secrets.Hidden = true
        loot = { "|cffffffff|Hitem:2770::::|h[Copper Ore]|h|r", false }""")
    click(win.record)
    # A cast seen on someone's nameplate before it proves to be the player's is one catch.
    g.cast(sent, "nameplate1", "once", 772)
    g.cast(sent, "player", "once", 772)
    g.now = g.now + 1
    win.scripts.OnUpdate(win, 1)
    if "1 caught" not in win.hint.text_ or "3 creatures" not in win.hint.text_ or g.looks != 2:
        fails.append(f"creatures are not counted apart, once each: {win.hint.text_} {g.looks}")
    # This loot was open before the recording began.
    g.cast("LOOT_SLOT_CLEARED", 1)
    g.cast("LOOT_SLOT_CLEARED", 1)
    g.cast("LOOT_SLOT_CLEARED", 2)
    g.units.mouseover = lua.table_from({"name": "Blob", "display": 0})
    g.cast("UPDATE_MOUSEOVER_UNIT")
    click(win.record)
    mine = tab("mine")
    if sum("Copper Ore" in d and "looted" in d and "x" not in d for _, d in mine) != 2 or sum(d.startswith("Loot") for _, d in mine) != 2:
        fails.append(f"looting ore and coins lists {mine}")
    near = tab("nearby")
    if not near or any("Crab" not in d or "likely" not in d for _, d in near) or not any("footsteps" in d for _, d in near):
        fails.append(f"a creature nearby lists {near}")
    if tab("all")[-len(near):] != near:
        fails.append("creatures nearby are not at the end of the full list")
    if not any("Second Crab" in d for _, d in near):
        fails.append("two creatures that look the same are listed under one name only")
    if "Blob" not in win.hint.text_ or "Shade" not in win.hint.text_:
        fails.append("a creature that could not be looked up is not named")
    lua.execute("units, loot = {}, {}")
    # Something caught that has no known sound is named, not dropped.
    click(win.record)
    g.spellNames[999999] = "Tinkering"
    g.cast(done, "player", "t", 999999)
    if "1 caught" not in win.hint.text_:
        g.now = g.now + 1
        win.scripts.OnUpdate(win, 1)
    if "1 caught" not in win.hint.text_:
        fails.append("the window does not count what it catches")
    click(win.record)
    if "Tinkering" not in win.hint.text_ or win.list.shown or win.scripts.OnUpdate:
        fails.append(f"a spell with no known sound is not named: {win.hint.text_}")
    # The textures it names are in the package.
    for name in set(re.findall(r'MEDIA \.\. "(\w+)"', open(os.path.join(ROOT, "Recorder.lua"), encoding="utf-8").read())):
        if not os.path.exists(os.path.join(ROOT, "Media", name + ".tga")):
            fails.append(f"Media/{name}.tga is missing")
    # Closing the window ends the recording.
    click(win.record)
    click(win.CloseButton)
    if any(f.events[done] and not f.events.PLAYER_LOGIN for f in g.frames.values()):
        fails.append("closing the window left the recorder listening")
    # In combat: opens and records by key, and the list waits until combat is over.
    g.inCombat = True
    g.JustQuiet_ToggleRecording()
    g.cast(done, "nameplate1", "z", 116)
    g.JustQuiet_ToggleRecording()
    if win.list.shown or "leave combat" not in win.hint.text_:
        fails.append("a recording was read during combat, or the wait is not explained")
    # Keys cannot be changed in combat; out of it one key is kept and a taken one is asked about.
    key = page.args.recorderKey
    key.set(None, "F9")
    if len(g.bindings) or not key.disabled():
        fails.append("a key was changed in combat")
    g.inCombat = False
    g.fire("PLAYER_REGEN_ENABLED")
    if not win.list.shown:
        fails.append("the list did not appear after combat")
    g.bindings["F10"] = "JUMP"
    g.BINDING_NAME_JUMP = "Jump"
    if key.confirm(None, "F9") is not False or "Jump" not in str(key.confirm(None, "F10")):
        fails.append("a free key asks first, or a taken one does not")
    key.set(None, "F9")
    key.set(None, "F8")
    if dict(g.bindings.items()) != {"F10": "JUMP", "F8": "JUSTQUIET_RECORD"} or key.get() != "F8" or g.bindingsSaved != 2:
        fails.append(f"changing the key left {dict(g.bindings.items())}")
    key.set(None, "")
    if key.get() is not None or g.bindings.F10 != "JUMP":
        fails.append("the key was not cleared, or another was")
    # Dragging keeps the place for next time.
    win.scripts.OnDragStop(win)
    if g.JustQuietDB["global"].recorder.x != 10 or win.point[4] != 10:
        fails.append("the window's place is not kept")
    # Without the companion addon, say so.
    lua2, _ = load(setup, project=18)
    g2 = lua2.globals()
    g2.SlashCmdList["JUSTQUIET"]("record")
    g2.cast(done, "player", "a", 433)
    g2.SlashCmdList["JUSTQUIET"]("record")
    if "missing, out of date" not in g2.JustQuietRecorder.hint.text_:
        fails.append("a missing name index is not explained after recording")


def profiles(fails):
    """Old settings move into the Default profile; profiles switch cleanly; text round-trips."""
    old = """JustQuietSettings = { enabled = true, volume = 40, coverage = 1, categories = { drip = true, eating = false },
        sounds = { [567440] = true }, custom = { [999999] = true, [999998] = false }, labels = { [999999] = "Mine; |cffff0000a:b,\\195\\169%" },
        names = { [999999] = "file_a" }, muted = { [555] = true }, fishing = { level = 20, music = true, saved = {} } }
        muted[555] = true"""
    lua, _ = load(old, project=18)
    g = lua.globals()
    s, o = settings(g), g.options
    cat = lambda key: opt(g.options, "general", "cat_" + key).get()  # noqa: E731
    if s.volume != 40 or s.coverage != "custom" or not cat("drip") or cat("eating") or not cat("mouth") or cat("nose") \
            or s.sounds[567440] is not True or s.custom[999998] is not False or s.fishing.level != 20 or not s.fishing.music:
        fails.append("old settings did not move into the Default profile unchanged")
    if g.muted[555] or not g.muted[999999]:
        fails.append("mutes left by the old version were not cleaned up after the move")
    if g.JustQuietSettings.volume != 40:
        fails.append("the old settings were not left for an older version")
    # The levels were regrouped after 1.10.0: choices made on top of the old ones keep their sounds.
    lua_old2, _ = load("JustQuietSettings = { coverage = 2, categories = { hiss = true } }")
    kept = set(settings(lua_old2.globals()).categories.keys())
    if kept != {"eating", "mouth", "nose", "breath", "tradeskill", "flesh", "hiss"}:
        fails.append(f"changed categories did not keep the old level's sounds: {sorted(kept)}")
    lua_fish, _ = load("JustQuietSettings = { coverage = 2, categories = { fishing = true } }")
    if settings(lua_fish.globals()).coverage != 2 or not settings(lua_fish.globals()).categories.fishing:
        fails.append("an old Fishing tick was lost or turned Coverage into Custom")
    lua_level, _ = load("JustQuietSettings = { coverage = 3 }")
    if settings(lua_level.globals()).coverage != 3:
        fails.append("old settings with a plain Coverage level became Custom")

    # A second profile starts from the defaults, and the pages then edit it and not the first.
    page = opt(o, "profiles")
    handler = page.handler
    first = {int(k) for k in g.muted.keys()}
    handler.SetProfile(handler, None, "Raid")
    raid = settings(g, "Raid")
    if raid is None or opt(g.options, "general", "volume").get() != 0.25 or g.muted[999999] \
            or opt(g.options, "custom", "c999999") is not None:
        fails.append("a new profile did not start from the defaults with its mutes applied")
    opt(g.options, "general", "volume").set(None, 0.5)
    opt(g.options, "sounds_fishing", "level").set(None, 0.6)
    if raid.volume != 50 or s.volume != 40 or raid.fishing.level != 60 or s.fishing.level != 20:
        fails.append("the option pages still edit the old profile after a switch")
    # Switching mid-cast puts back what fishing changed under the other profile.
    handler.SetProfile(handler, None, "Default")
    if {int(k) for k in g.muted.keys()} != first:
        fails.append("switching back did not restore the first profile's mutes")
    cue(g, "UNIT_SPELLCAST_CHANNEL_START", "player", 7620)
    if abs(float(g.cvars.Sound_MusicVolume) - 0.2) > 1e-9:
        fails.append("the moved fishing options did not turn music down")
    handler.SetProfile(handler, None, "Raid")
    if float(g.cvars.Sound_MusicVolume) != 0.4:
        fails.append("switching profile mid-cast left the music turned down")
    cue(g, "UNIT_SPELLCAST_CHANNEL_STOP", "player", 7620)
    handler.CopyProfile(handler, None, "Default")
    if settings(g, "Raid").volume != 40 or not g.muted[999999] or opt(g.options, "general", "volume").get() != 0.4:
        fails.append("copying from another profile did not apply it")
    handler.Reset(handler)
    if settings(g, "Raid").volume != 25 or g.muted[999999]:
        fails.append("resetting a profile did not apply the defaults")

    # The text carries every choice to another player, always as a new profile.
    handler.SetProfile(handler, None, "Default")
    text = opt(g.options, "profiles", "export").get()
    if any(ch in text for ch in " \n|") or not text.startswith("JustQuiet1;") or not text.endswith(";end"):
        fails.append(f"the exported text would not survive a chat window: {text[:80]}")
    lua2, _ = load(project=18)
    g2 = lua2.globals()
    box = opt(g2.options, "profiles", "import")
    box.set(None, "here you go:\n" + text[:60] + "\n  " + text[60:] + "\nenjoy")
    got = settings(g2, "Default 2")
    if got is None:
        fails.append("importing did not add a new profile")
    else:
        if {int(k) for k in g2.muted.keys()} != first or got.volume != 40 or got.coverage != "custom" \
                or got.custom[999998] is not False or got.fishing.music is not True or got.fishing.level != 20:
            fails.append("the imported profile is not in use, or differs from the exported one")
        if got.labels[999999] != "Mine; cffff0000a:b,\u00e9%" or got.names[999999] != "file_a":
            fails.append(f"names did not survive the trip, or kept chat codes: {got.labels[999999]}")
        if settings(g2).volume not in (None, 25):  # AceDB strips defaults from a profile not in use
            fails.append("importing changed the player's own profile")
        if "Default 2" not in opt(g2.options, "profiles", "importNote").name():
            fails.append("importing does not say where the profile went")
        box = opt(g2.options, "profiles", "import")
        box.set(None, text)
        if settings(g2, "Default 3") is None:
            fails.append("a second import replaced the first or was dropped")
        handler2 = opt(g2.options, "profiles").handler
        handler2.SetProfile(handler2, None, "Default")
        if opt(g2.options, "profiles", "importNote").name():
            fails.append("the import note still names a profile that is no longer in use")
        handler2.SetProfile(handler2, None, "Default 2")
    before = g2.count(g2.JustQuietDB.profiles)
    for bad in ("", "hello", text[:-10], text.replace("volume=40", "volume=9999"), text.replace("coverage=custom", "coverage=7"),
                text.replace("JustQuiet1;", "JustQuiet2;")):
        box = opt(g2.options, "profiles", "import")
        box.set(None, bad)
        note = opt(g2.options, "profiles", "importNote").name()
        if g2.count(g2.JustQuietDB.profiles) != before or not note or note.startswith("Imported"):
            fails.append(f"bad text was imported or not reported: {bad[:40]!r}")
    if "newer version" not in note:
        fails.append("text from a newer version is not reported as such")
    # Unknown keys, sounds and options in the text are dropped, not stored.
    box.set(None, "JustQuiet1;name=x%7CTfoo%7Ct;volume=10;coverage=2;categories=eating,bogus;fishing=enabled:1,crabs:0;"
                  "level=abc;on=1,99999999999;off=567440;added=77,0;labels=78:a,77:%41%0A;end")
    odd = settings(g2, "xTfoot")
    if odd is None or odd.categories.bogus or odd.fishing.enabled is not None or odd.fishing.crabs is not False \
            or odd.fishing.level != 0 or odd.sounds[1] is not None or odd.sounds[567440] is not False \
            or g2.count(odd.custom) != 1 or odd.labels[78] is not None or odd.labels[77] != "A":
        fails.append("unknown or malformed values in the text were stored")
    # The library refuses names over 50 characters, the number added to a taken name included.
    for name, want in (("n" * 60, "n" * 50), ("n" * 60, "n" * 48 + " 2"), ("%C3%A9" * 50, "\u00e9" * 50),
                       ("%C3%A9" * 50, "\u00e9" * 48 + " 2"), ("%A9%C3%A9", "\u00e9")):
        opt(g2.options, "profiles", "import").set(None, f"JustQuiet1;name={name};volume=10;coverage=2;end")
        if settings(g2, want) is None or f"Imported as {want}," not in opt(g2.options, "profiles", "importNote").name():
            fails.append(f"a long profile name was not shortened to {want!r}")
    # Logging out strips defaults from the saved table; the next login has them again.
    g2.fire("PLAYER_LOGOUT")
    if settings(g2, "Default") is not None and settings(g2, "Default").volume is not None:
        fails.append("defaults were written to the saved settings")


def main():
    fails = []
    lua, ns = load()
    g = lua.globals()
    s = settings(g)
    o = g.options
    if o is None:
        print("FAIL no options table registered")
        sys.exit(1)
    baseline = g.count(g.muted)

    # AceConfigDialog does not scroll controls placed beside a tree: the root holds only groups
    loose = [k for k, v in o.args.items() if v.type != "group"]
    if loose:
        fails.append(f"root options beside the tree: {loose}")

    # Show Advanced Settings (1.8.0, first published in 1.8.1) is gone: its saved value is dropped
    # at login, and every page, Reset all and the category tooltips show whatever it was.
    lua_old, _ = load("JustQuietSettings = { showAdvanced = true }")
    if settings(lua_old.globals()).showAdvanced is not None:
        fails.append("saved Show Advanced Settings value carried into the profile")
    if opt(o, "general", "showAdvanced") is not None:
        fails.append("Show Advanced Settings switch still on the General page")
    hidden_pages = [k for k, v in pages(o).items() if v.hidden is not None]
    if hidden_pages:
        fails.append(f"pages with a hidden rule: {hidden_pages}")
    if opt(o, "general", "reset") is None or opt(o, "general", "reset").hidden is not None:
        fails.append("Reset all is missing or has a hidden rule")
    eating = opt(o, "general", "cat_eating")
    if eating is None or not isinstance(eating.desc, str) or "Choose single sounds" not in eating.desc:
        fails.append("category tooltip does not always point at its page")

    # rows read as what is heard, mark the sounds that can play quieter, and sit under group
    # headers; everything but Enable, Play and Reset all greys out while JustQuiet is off
    paper = opt(o, "sounds_paper")
    spellbook = opt(paper, "s567440")
    if not spellbook.name.startswith("Spellbook: open") or "(quieter)" not in spellbook.name \
            or not opt(paper, "s567445").name.startswith("Quest text writing out 1"):
        fails.append(f"spellbook row is not labelled and marked quieter: {spellbook.name}")
    crinkle = opt(paper, "s567615")
    if "(quieter)" in crinkle.name or "567615 (usecrinklingpaper)" not in crinkle.desc:
        fails.append(f"an engine-played row is marked quieter or lacks its file name: {crinkle.name} / {crinkle.desc}")
    if opt(paper, "g1") is None or opt(paper, "g1").type != "header":
        fails.append("the paper page has no Interface and items header")
    s.enabled = False
    greyed = [opt(o, "general", "volume"), opt(o, "general", "coverage"), opt(o, "general", "cat_paper"), spellbook]
    if not all(x.disabled(None) for x in greyed) or opt(o, "general", "enabled").disabled is not None:
        fails.append("controls do not grey out while JustQuiet is off")
    s.enabled = True
    if any(x.disabled(None) for x in greyed):
        fails.append("controls stay greyed while JustQuiet is on")
    # AceConfigDialog sorts equal orders by name, which would put a header between a sound and
    # its Play button: every option on a page has its own order, and no two rows share a name
    for key, page in pages(o).items():
        orders = [v.order for v in page.args.values()]
        if len(orders) != len(set(orders)):
            fails.append(f"page {key} has options sharing an order")
        rows = [v.name for k, v in page.args.items() if k[0] == "s" and v.type == "toggle"]
        if len(rows) != len(set(rows)):
            fails.append(f"page {key} has sounds sharing a name")
    if opt(o, "sounds_hands") is None:
        fails.append("no page for the whistling, clapping and ticking category")

    # an on-category sound unticked, then ticked back to match its category
    first = next(ns.SOUNDS[i] for i in range(1, len(ns.SOUNDS) + 1) if ns.SOUNDS[i][2] == "eating")
    row = opt(o, "sounds_eating", "s" + str(first[1]))
    row.set(None, False)
    if s.sounds[first[1]] is not False or g.muted[first[1]]:
        fails.append("unticking a sound did not store the choice and unmute it")
    row.set(None, True)
    if s.sounds[first[1]] is not None:
        fails.append("a choice matching the category was stored as an override")

    # Squishy hits: the variants of a sound share one row, which switches and plays them all
    flesh = opt(o, "sounds_flesh")
    hits = [e[1] for e in ns.SOUNDS.values() if e[2] == "flesh" and e[3] == "Sword: hit" and g.muted[e[1]]]
    swords = [v for v in flesh.args.values() if v.type == "toggle" and (v.name if isinstance(v.name, str) else v.name()) == "Sword: hit"]
    if len(hits) < 10 or len(swords) != 1:
        fails.append(f"{len(hits)} sword hits are muted by default, on {len(swords)} rows; want many on one row")
    else:
        sword = swords[0]
        sword.set(None, False)
        if sword.get() or any(g.muted[i] or s.sounds[i] is not False for i in hits):
            fails.append("unticking a shared row did not unmute every variant")
        s.sounds[hits[0]] = None
        if sword.get() or f"1/{len(hits)}" not in sword.name():
            fails.append("a shared row with one variant on does not say so")
        sword.set(None, True)
        if not sword.get() or not all(g.muted[i] and s.sounds[i] is None for i in hits):
            fails.append("ticking a shared row did not bring every variant back")
        sword.set(None, False)
        flesh.args.reset.func()
        if not sword.get() or not all(g.muted[i] and s.sounds[i] is None for i in hits):
            fails.append("Reset this list did not bring a shared row back")
        play = next(v for v in flesh.args.values() if v.order == sword.order + 1)
        before = len(g.played)
        for _ in range(len(hits) + 1):
            play.func(None)
        heard = [g.played[i].file for i in range(before + 1, len(g.played) + 1)]
        if sorted(heard[:-1]) != sorted(hits) or heard[-1] != heard[0]:
            fails.append("Play on a shared row did not step through every variant and start over")
        if f"{len(hits)} sound files" not in sword.desc:
            fails.append("a shared row does not say how many sound files it covers")

    # a category above Coverage ticked, then unticked back
    hiss = opt(o, "general", "cat_hiss")
    hiss.set(None, True)
    if s.categories["hiss"] is not True or not hiss.get(None):
        fails.append("ticking a category above Coverage was not stored")
    # Ticking a category moves Coverage to Custom and leaves the others as they were; picking a
    # level sets the categories back to it. Fishing is a helper and stays out of both.
    coverage = opt(o, "general", "coverage")
    if coverage.get() != "custom" or not opt(o, "general", "cat_eating").get() or opt(o, "general", "cat_drip").get():
        fails.append("ticking a category did not switch to Custom with the other categories unchanged")
    opt(o, "general", "cat_fishing").set(None, True)
    coverage.set(None, 2)
    if hiss.get() or not opt(o, "general", "cat_fishing").get() or g.count(g.muted) != baseline:
        fails.append("picking a level again did not set the categories back, or it touched Fishing")
    opt(o, "general", "cat_fishing").set(None, False)
    if coverage.get() != 2:
        fails.append("ticking Fishing switched Coverage to Custom")
    coverage.set(None, "custom")
    if g.count(g.muted) != baseline or not opt(o, "general", "cat_flesh").get():
        fails.append("picking Custom changed which sounds are muted")
    coverage.set(None, 2)

    # Volume is shown as a fraction and stored as a percentage
    opt(o, "general", "volume").set(None, 1.0)
    if s.volume != 100 or g.count(g.muted) != 0:
        fails.append(f"Volume 100% stored {s.volume} and left {g.count(g.muted)} muted")

    # Coverage 3 mutes more; Reset all brings back the defaults and clears choices
    opt(o, "general", "coverage").set(None, 3)
    row.set(None, False)
    opt(o, "general", "cat_eating").set(None, False)
    opt(o, "general", "reset").func(None)
    if g.count(s.sounds) or g.count(s.categories) or s.coverage != 2 or s.volume != 25 \
            or g.count(g.muted) != baseline:
        fails.append(f"Reset all left {g.count(s.sounds)} sound and {g.count(s.categories)} category "
                     f"choices, coverage {s.coverage}, volume {s.volume}, {g.count(g.muted)} muted (want {baseline})")

    # Your sounds: add through the page, then remove with its button
    custom = opt(o, "custom")
    custom.args.find.set(None, "999999, 999998")
    if g.muted[999999] or opt(custom, "f999999") is None or opt(custom, "fp999998") is None:
        fails.append("typing file IDs did not list them to try first, or added them at once")
    if g.count(g.loadedAddons):
        fails.append("typing file IDs loaded the name index")
    opt(custom, "f999998").set(None, False)
    custom.args.addPicked.func(None)
    if opt(custom, "f999999") is not None or s.custom[999998] is not None:
        fails.append("Add ticked sounds left its rows, or added an unticked sound")
    if not g.muted[999999] or opt(custom, "c999999") is None:
        fails.append("adding a sound on the Your sounds page did not mute it or show a row")
    else:
        opt(custom, "r999999").func(None)
        if g.muted[999999] or opt(custom, "c999999") is not None:
            fails.append("Remove on the Your sounds page did not unmute it or drop the row")
    g.SlashCmdList.JUSTQUIET("add 888888")
    if opt(custom, "c888888") is None:
        fails.append("/jquiet add did not show the sound on the Your sounds page")
    if g.settingsTouched:
        fails.append("JustQuiet used Blizzard's Settings API")

    # Play on Forever plays the file itself, unmuted for the instant: through its kit the game
    # could pick another file. 567457 shares kit 836 with other listed sounds.
    lua3, _ = load(project=18)
    g3 = lua3.globals()
    opt(g3.options, "general", "coverage").set(None, 3)
    base3 = g3.count(g3.muted)
    lua3.execute("function PlaySoundFile(id) played[#played + 1] = { file = id, muted = muted[id] } return true, 1 end")
    g3.SlashCmdList.JUSTQUIET("play 567457")
    p = g3.played[1]
    if p is None or p.file != 567457 or p.muted:
        fails.append(f"Play for 567457 did not play that file unmuted: {p and (p.kit, p.file, p.muted)}")
    if g3.count(g3.muted) != base3 or not g3.muted[567457]:
        fails.append("Play left mutes changed")

    # Kit 836 holds 567457, 567472 and 567502. All muted: the kit replays quieter. With one
    # left on, the game may pick it at full volume, so no replay may stack a second sound.
    before = len(g3.played)
    g3.hooks.PlaySound(836)
    if len(g3.played) != before + 1:
        fails.append("a kit with every listed file muted was not replayed quieter")
    opt(g3.options, "sounds_paper", "s567457").set(None, False)
    before = len(g3.played)
    g3.hooks.PlaySound(836)
    if len(g3.played) != before:
        fails.append("a kit with a file left on was replayed on top of the game's own sound")

    # Action cues: the engine's sound is muted, so the player's own cast replays its kit at the
    # Volume level. Another unit's cast, another spell, or a sound left on replays nothing.

    want = [("UNIT_SPELLCAST_SUCCEEDED", 5004, 3374), ("UNIT_SPELLCAST_SUCCEEDED", 430, 3373),
            ("UNIT_SPELLCAST_START", 8613, 3780), ("UNIT_SPELLCAST_CHANNEL_START", 7620, 3354)]
    splash = [568970, 569044, 569285, 569816]
    # The splash is how the player hears a bite: Coverage and its category never mute it.
    fishing3 = opt(g3.options, "sounds_fishing")
    fishing3.args.whole.set(None, True)
    fishing_sounds = splash + [569807, 569808]
    if any(g3.muted[f] for f in fishing_sounds) or any(opt(fishing3, "s" + str(f)).get() for f in fishing_sounds):
        fails.append("Coverage or the Fishing category muted a fishing sound")
    for key in ("splashes", "waves", "creaks", "crabs", "frogs", "turtles", "fish", "birds", "ambience", "music", "background"):
        if not fishing3.args[key].get() or settings(g3).fishing[key] is not None:
            fails.append(f"turning on all of Fishing did not turn on {key}")
    cast = opt(fishing3, "s569807")
    # The fishing sounds sit folded below the options, the bobber splash last.
    bobber_row = opt(fishing3, "s568970")
    if not cast.hidden() or cast.order <= fishing3.args.fishingSounds.order or bobber_row.order <= cast.order:
        fails.append("the fishing sounds are not folded below the options with the splash last")
    a3 = fishing3.args
    if not (a3.whole.order < a3.background.order < a3.muteHeader.order < a3.splashes.order < a3.crabs.order < a3.volumeHeader.order
            < a3.ambience.order < a3.music.order < a3.level.order) or not a3.reset.hidden():
        fails.append("the Fishing page is not background sound, silence, then game volumes, with the reset folded")
    root3, tree = g3.options.args, g3.options.args.sounds.args
    order = [root3[k].order for k in ("general", "sounds_fishing", "sounds", "custom", "profiles", "about")]
    if not (tree.sounds_eating.order < tree.sounds_hands.order < tree.sounds_paper.order < tree.sounds_tradeskill.order) \
            or order != sorted(order) or len(list(root3.keys())) != 6 or tree.sounds_fishing is not None:
        fails.append("the category pages are not under Categories, or the main pages are out of order")
    fishing3.args.fishingSounds.func()
    if cast.hidden() or "Minus" not in fishing3.args.fishingSounds.name():
        fails.append("opening the fishing sounds did not show them")
    fishing3.args.fishingSounds.func()
    if "(warning)" not in cast.name or "what your line is doing" not in cast.desc:
        fails.append("the fishing cast row carries no warning")
    fishing3.args.whole.set(None, False)
    for f in splash + [569807, 569808]:
        if opt(fishing3, "s" + str(f)) is not None:
            opt(fishing3, "s" + str(f)).set(None, True)
    if not all(g3.muted[f] for f in splash):
        fails.append("the bobber splash is not muted while the player is not fishing")
    if not all(settings(g3).sounds[f] is True for f in splash):
        fails.append("ticking the bobber splash did not store the player's own choice")
    for event, spell, kit in want:
        got = cue(g3, event, "player", spell)
        if got != [(kit, 0.25)]:
            fails.append(f"own {event} of spell {spell} played {got}, want kit {kit} at 0.25")
    # The player's line is out: the splash plays, everything else stays muted.
    if any(g3.muted[f] for f in splash) or not g3.muted[569807] or not g3.muted[567525]:
        fails.append("casting a line did not lift the bobber splash alone")
    cue(g3, "UNIT_SPELLCAST_CHANNEL_STOP", "party1", 7620)
    if any(g3.muted[f] for f in splash):
        fails.append("another player's channel ending muted the splash while the player fishes")
    cue(g3, "UNIT_SPELLCAST_CHANNEL_STOP", "player", 7620)
    if not all(g3.muted[f] for f in splash):
        fails.append("the bobber splash was not muted again when the line came in")
    cue(g3, "UNIT_SPELLCAST_CHANNEL_START", "player", 7620)
    cue(g3, "UNIT_SPELLCAST_CHANNEL_START", "player", 100)
    if not all(g3.muted[f] for f in splash):
        fails.append("channeling another spell left the bobber splash playing")
    bobber = opt(g3.options, "sounds_fishing", "s568970")
    if "(quieter)" in bobber.name or "Silent unless you are fishing" not in bobber.desc:
        fails.append(f"the bobber splash row does not explain when it plays: {bobber.desc}")
    if "(warning)" not in bobber.name or "how you hear a bite" not in bobber.desc:
        fails.append("the bobber splash row carries no warning")
    # Tradeskills: cooking follows the category; mining is muted only by its own checkbox.
    trade = opt(g3.options, "sounds_tradeskill")
    trade.args.whole.set(None, True)
    if not g3.muted[569806] or g3.muted[569801] or opt(trade, "s569801").get():
        fails.append("the Tradeskills category did not mute cooking alone")
    mining = opt(trade, "s569801")
    if "(warning)" in mining.name or "Only this checkbox mutes it" not in mining.desc:
        fails.append(f"the mining row is labelled wrong: {mining.name} / {mining.desc}")
    mining.set(None, True)
    if not g3.muted[569801]:
        fails.append("ticking the mining row did not mute it")
    mining.set(None, False)
    others = [("UNIT_SPELLCAST_SUCCEEDED", "party1", 433), ("UNIT_SPELLCAST_SUCCEEDED", "target", 430),
              ("UNIT_SPELLCAST_START", "nameplate2", 8613), ("UNIT_SPELLCAST_CHANNEL_START", "raid7", 7620)]
    for event, unit, spell in others:
        if cue(g3, event, unit, spell):
            fails.append(f"another unit's cast replayed a sound: {unit} {spell}")
    if any(not g3.muted[f] for f in splash):
        fails.append("another player's fishing cast lifted the bobber splash")
    if (cue(g3, "UNIT_SPELLCAST_SUCCEEDED", "player", 100) or cue(g3, "UNIT_SPELLCAST_SUCCEEDED", "player", 7620)
            or cue(g3, "UNIT_SPELLCAST_START", "player", 433)):
        fails.append("a cast that is not a cue replayed a sound")
    # Secret values may not be compared: a secret unit or spell must be dropped untouched.
    # The stub name lookup raises on a secret, standing in for the client's refusal, and
    # fireSpell lets the error through. A secret spell on the player's own channel stop must
    # still mute the splash again: the stop does not need the spell.
    lua3.execute("""
        local secret = {}
        function issecretvalue(v) return rawequal(v, secret) end
        secretValue = secret
        local plain = C_Spell.GetSpellName
        C_Spell.GetSpellName = function(id)
            if rawequal(id, secret) then error("used a secret spell") end
            return plain(id)
        end
    """)
    try:
        if cue(g3, "UNIT_SPELLCAST_SUCCEEDED", g3.secretValue, 433) or cue(g3, "UNIT_SPELLCAST_SUCCEEDED", "player", g3.secretValue):
            fails.append("a secret unit or spell replayed a sound")
        cue(g3, "UNIT_SPELLCAST_CHANNEL_START", "player", 7620)
        cue(g3, "UNIT_SPELLCAST_CHANNEL_STOP", g3.secretValue, 7620)
        if any(g3.muted[f] for f in splash):
            fails.append("a secret unit's channel stop ended the player's fishing")
        cue(g3, "UNIT_SPELLCAST_CHANNEL_STOP", "player", g3.secretValue)
        if not all(g3.muted[f] for f in splash):
            fails.append("a channel stop with a secret spell left the bobber splash playing")
    except Exception as e:
        fails.append(f"a secret unit or spell raised an error: {e}")
    lua3.execute("issecretvalue = nil")
    eating = opt(g3.options, "sounds_eating", "s567525")
    if "(quieter)" not in eating.name or "Your own plays" not in eating.desc:
        fails.append(f"the eating row is not marked as quieter for your own action: {eating.name}")
    eating.set(None, False)
    if cue(g3, "UNIT_SPELLCAST_SUCCEEDED", "player", 433):
        fails.append("eating left on was replayed on top of the game's own sound")
    opt(g3.options, "general", "volume").set(None, 1.0)
    if cue(g3, "UNIT_SPELLCAST_SUCCEEDED", "player", 430):
        fails.append("a cue replayed at Volume 100%")

    # Find by name (Forever): the index loads on the first name search, for this client only.
    s3 = settings(g3)
    custom3 = opt(g3.options, "custom")
    g3.namesFile["JustQuiet_Names_Forever"] = os.path.join(ROOT, "JustQuiet_Names_Forever", "Names.lua")
    if g3.count(g3.loadedAddons):
        fails.append("the name index loaded before any name search")
    custom3.args.find.set(None, "Tiger  ATTACKA")
    if list(g3.loadedAddons.values()) != ["JustQuiet_Names_Forever"]:
        fails.append(f"a name search loaded {list(g3.loadedAddons.values())}")
    row = opt(custom3, "f562394")
    if row is None or "mtigerattacka" not in row.name or row.get() or s3.custom[562394] is not None:
        fails.append("a name search did not list the match unticked and unadded")
    else:
        row.set(None, True)
        custom3.args.addPicked.func(None)
        if s3.custom[562394] is not True or s3.names[562394] != "mtigerattacka":
            fails.append("a ticked search result was not added with its file name")
        mine = opt(custom3, "c562394")
        if mine is None or "mtigerattacka" not in mine.name:
            fails.append("an added sound is not shown by its file name")
        family = [opt(custom3, "f" + str(i)) for i in (562385, 562386, 562393)]
        if any(f is None or not f.get() for f in family) or opt(custom3, "f562394") is not None:
            fails.append("the added sound's kit family was not offered, ticked")
        custom3.args.addPicked.func(None)
        if not all(s3.custom[i] for i in (562385, 562386, 562393)) or custom3.args.addPicked.hidden() is not True:
            fails.append("adding the family did not add all of it and clear the results")
        if not opt(custom3, "t562394").hidden() or not opt(custom3, "t562385").hidden():
            fails.append("a name box is open before Edit is pressed")
        opt(custom3, "n562394").func(None)
        if opt(custom3, "t562394").hidden() or not opt(custom3, "t562385").hidden():
            fails.append("Edit did not open the name box under its own row only")
        opt(custom3, "t562394").set(None, "  Tiger bite ")
        if "Tiger bite" not in opt(custom3, "c562394").name or not opt(custom3, "t562394").hidden():
            fails.append("renaming a sound did not change its row and close the name box")
        if opt(custom3, "t562394").get() != "Tiger bite":
            fails.append("the name box does not start from the sound's current name")
        opt(custom3, "n562394").func(None)
        opt(custom3, "t562394").set(None, "")
        if "mtigerattacka" not in opt(custom3, "c562394").name:
            fails.append("clearing a sound's name did not bring back its file name")
        # the options window fits 2.5 widths: a row, and the edit line under it, must not wrap
        def width(*keys):
            return sum({"half": 0.5, "double": 2, None: 1}.get(w, w) for w in (opt(custom3, k + "562394").width for k in keys))
        if width("c", "p", "n") > 2.5 or width("t", "r") > 2.5:
            fails.append("a row on the Your sounds page is too wide and wraps")
        if not opt(custom3, "r562394").hidden():
            fails.append("Remove shows before Edit is pressed")
        opt(custom3, "r562394").func(None)
        if s3.custom[562394] is not None or s3.names[562394] is not None or s3.labels[562394] is not None:
            fails.append("Remove left the sound's names behind")
    custom3.args.find.set(None, "nosuchsoundname")
    if "No sound" not in custom3.args.note.name() or not custom3.args.addPicked.hidden():
        fails.append("a search with no match did not say so")
    custom3.args.find.set(None, "tiger")
    if g3.count(g3.loadedAddons) != 1 or "Showing 25 of" not in custom3.args.note.name():
        fails.append(f"a broad search reloaded the index or did not cap its results: {custom3.args.note.name()}")
    g3.SlashCmdList.JUSTQUIET("add 111111 222222")
    if not (s3.custom[111111] and s3.custom[222222]):
        fails.append("/jquiet add did not take several IDs")
    # Retail casts with the newer fishing sound; the countdown tick is a named interface kit
    lua4, _ = load(project=1)
    g4 = lua4.globals()
    opt(g4.options, "general", "coverage").set(None, 3)
    if g4.muted[3610663] or g4.muted[3610665]:
        fails.append("Coverage muted the Retail fishing cast")
    if cue(g4, "UNIT_SPELLCAST_CHANNEL_START", "player", 7620):
        fails.append("the Retail fishing cast replayed while it was not ticked")
    cue(g4, "UNIT_SPELLCAST_CHANNEL_STOP", "player", 7620)
    for f in (3610663, 3610665):
        opt(g4.options, "sounds_fishing", "s" + str(f)).set(None, True)
    got = cue(g4, "UNIT_SPELLCAST_CHANNEL_START", "player", 7620)
    if got != [(194894, 0.25)]:
        fails.append(f"Retail fishing cast played {got}, want kit 194894 at 0.25")
    before = len(g4.played)
    g4.hooks.PlaySound(25477)
    if len(g4.played) != before + 1 or opt(g4.options, "sounds_hands", "s567474") is None:
        fails.append("the countdown tick is not listed or not replayed quieter")
    # Retail asks for its own index; when the folder is missing the page says so.
    custom4 = opt(g4.options, "custom")
    custom4.args.find.set(None, "tiger")
    if list(g4.loadedAddons.values()) != ["JustQuiet_Names_Retail"] or "missing or switched off" not in custom4.args.note.name():
        fails.append("Retail did not ask for its own name index, or did not report it missing")

    # The fast name search agrees with a plain one, and higher folders do not count as matches.
    lua5, ns5 = load(ACE_GUI, project=18)
    g5 = lua5.globals()
    g5.namesFile["JustQuiet_Names_Forever"] = os.path.join(ROOT, "JustQuiet_Names_Forever", "Names.lua")
    custom5 = opt(g5.options, "custom")
    find5 = custom5.args.find

    def found(query):
        find5.set(None, query)
        note = custom5.args.note.name()
        if note.startswith("Showing"):
            return int(note.split()[3])
        if note.startswith("No sound"):
            return 0
        return int(note.split()[0])

    for query in ("tiger", "eat", "creature", "sound", "tiger stand", "ambience ghoststate",
                  "gluescreen wrath", "a", "e 1", "zzzqqq", "wrath_login_4", "2a"):
        got = found(query)  # the first search loads the index
        want = g5.plainCount(query)
        if got != want:
            fails.append(f"name search for {query!r} found {got}, a plain search {want}")
    if found("gluescreen wrath") != 4 or found("ambience ghoststate") != 1:
        fails.append("a word in the sound's own folder did not count")
    if found("creature") > 2000:
        fails.append(f"a higher folder counted as a match: creature found {found('creature')}")
    find5.set(None, "")

    # The find box: searches a moment after typing stops, and keeps the cursor.
    if find5.dialogControl != "JustQuietSearchBox":
        fails.append("the find box is not the live search box")
    else:
        g5.holdTimers()
        box = g5.aceGUI.Create(g5.aceGUI, find5.dialogControl)
        if box.noButton is not True:
            fails.append("the live search box still shows its OK button")
        g5.typeInto(box, "t")
        g5.runTimers()
        if g5.count(box.fired):
            fails.append("the find box searched on a single letter")
        g5.typeInto(box, "ti")
        g5.typeInto(box, "tiger ")
        g5.runTimers()
        if list(box.fired.values()) != ["tiger "]:
            fails.append(f"the find box searched {list(box.fired.values())}, not once after typing stopped")
        if box.text != "tiger " or box.cursor != 6 or not box.focus or opt(custom5, "f562394") is None:
            fails.append("after a live search the box lost its text, cursor or focus, or shows no results")
        box.text = "x"
        box.onChanged(box.editbox, False)
        g5.runTimers()
        if g5.count(box.fired) != 1:
            fails.append("a change the player did not type started a search")
        box.text = "tiger "
        g5.typeInto(box, "")
        g5.runTimers()
        if g5.count(box.fired) != 2 or not custom5.args.addPicked.hidden():
            fails.append("emptying the find box did not clear the results")
        g5.typeInto(box, "tiger")
        g5.runTimers()
        g5.typeInto(box, "t")
        g5.runTimers()
        if not custom5.args.addPicked.hidden() or box.text != "t":
            fails.append("results stayed under a find box cut back to one letter")
        fired = g5.count(box.fired)
        g5.typeInto(box, "tiger")
        box.OnRelease(box)
        g5.runTimers()
        if g5.count(box.fired) != fired:
            fails.append("a find box that left the page still searched")
        # A listed sound this client never plays cannot be added.
        other = 644225  # listed, Retail only
        if g5.muted[other]:
            fails.append("644225 is no longer Retail only: pick another sound for this test")
        else:
            find5.set(None, str(other))
            row = opt(custom5, "f" + str(other))
            if not row.disabled() or row.get() or "not played" not in row.name:
                fails.append("a sound this client never plays is offered for adding")
            custom5.args.addPicked.func(None)
            if "Tick at least one" not in custom5.args.note.name():
                fails.append("Add claimed to add a sound this client never plays")
        # A file ID added before any name search still gets its name and family.
        lua7, _ = load(project=18)
        g7 = lua7.globals()
        g7.namesFile["JustQuiet_Names_Forever"] = os.path.join(ROOT, "JustQuiet_Names_Forever", "Names.lua")
        custom7 = opt(g7.options, "custom")
        custom7.args.find.set(None, "562394")
        if g7.count(g7.loadedAddons):
            fails.append("typing a file ID loaded the name index")
        custom7.args.addPicked.func(None)
        if settings(g7).names[562394] != "mtigerattacka" or opt(custom7, "f562385") is None:
            fails.append("a sound added by file ID got no file name or no family offer")

    # UX: each category page has the category's own checkbox, Reset this list is live only
    # when there is a choice to clear, the General page says what Volume does, and search
    # results JustQuiet already quiets are marked and cannot be added again.
    lua6, _ = load()
    g6 = lua6.globals()
    s6 = settings(g6)
    paper6 = opt(g6.options, "sounds_paper")
    general6 = opt(g6.options, "general")
    opt(general6, "coverage").set(None, 1)  # Low leaves paper off
    whole = opt(paper6, "whole")
    if whole.get() is not False or not paper6.args.reset.disabled():
        fails.append("the paper page's category box is on at Low, or Reset this list is live with nothing to clear")
    whole.set(None, True)
    if s6.categories.paper is not True or not opt(general6, "cat_paper").get():
        fails.append("the category box on a page did not turn the category on")
    whole.set(None, False)
    if s6.categories.paper is not None:
        fails.append("an unticked category stayed on")
    opt(paper6, "s567440").set(None, True)
    if paper6.args.reset.disabled():
        fails.append("Reset this list stays greyed with a per-sound choice")
    note6 = general6.args.volumeNote.name
    if "25%" not in note6():
        fails.append(f"the volume note does not give the level: {note6()}")
    s6.volume = 100
    if "plays normally" not in note6():
        fails.append("the volume note does not say 100% changes nothing")
    s6.volume = 25
    if not opt(general6, "cat_paper").name.startswith("Paper, pages and writing") \
            or not any(c.isdigit() for c in opt(general6, "cat_paper").name):
        fails.append("the category checkbox does not show its size")
    custom6 = opt(g6.options, "custom")
    if not custom6.args.off.hidden() or not paper6.args.off.hidden():
        fails.append("the JustQuiet is off note shows while JustQuiet is on")
    s6.enabled = False
    if custom6.args.off.hidden() or paper6.args.off.hidden() or not custom6.args.find.disabled():
        fails.append("pages do not say JustQuiet is off while their controls are greyed")
    s6.enabled = True
    if custom6.args.none.hidden():
        fails.append("an empty Your sounds page does not say so")
    custom6.args.find.set(None, "567440 999997")
    on, new = opt(custom6, "f567440"), opt(custom6, "f999997")
    if "already quieted" not in on.name or not on.disabled() or on.get() or not new.get() or new.disabled():
        fails.append("a result JustQuiet already quiets is not marked, or a new one is not ticked")
    custom6.args.addPicked.func(None)
    if s6.custom[999997] is not True or s6.custom[567440] is not None or not custom6.args.none.hidden():
        fails.append("Add ticked sounds added a covered sound, missed the new one, or left the empty note")
    custom6.args.find.set(None, "999997")
    if "nothing to add" not in custom6.args.note.name():
        fails.append("searching only for covered sounds does not say so")
    opt(custom6, "r999997").func(None)
    again = opt(custom6, "f999997")
    if "already quieted" in again.name or again.disabled():
        fails.append("a result stays marked already quieted after its sound is removed")
    again.set(None, True)
    custom6.args.addPicked.func(None)
    opt(custom6, "c999997").set(None, False)
    custom6.args.find.set(None, "999997")
    if "already quieted" in opt(custom6, "f999997").name:
        fails.append("a sound the player unticked is marked already quieted")
    custom6.args.find.set(None, "1e3")
    if opt(custom6, "f1000") is not None:
        fails.append("1e3 was read as file ID 1000")
    custom6.args.find.set(None, "")

    # Holding a fishing pole counts as fishing, between casts too; putting it away ends it.
    pole = r"""
JustQuietSettings = { coverage = 2, fishing = { splashes = true } }
mainHand = 6256
function GetInventoryItemID(_, slot) if slot == 16 then return mainHand end end
C_Item = { GetItemInfoInstant = function(id)
    if id == 6256 then return id, "Weapon", "Fishing Poles", "INVTYPE_2HWEAPON", 0, 2, 20 end
    return id, "Weapon", "Swords", "INVTYPE_WEAPON", 0, 2, 7
end }
function equip(id)
    mainHand = id
    for _, f in ipairs(frames) do
        if f.onEvent and f.events.PLAYER_EQUIPMENT_CHANGED then f.onEvent(f, "PLAYER_EQUIPMENT_CHANGED", 16) end
    end
end
"""
    lua11, _ = load(pole, project=18)
    g11 = lua11.globals()
    if not g11.muted[540252]:
        fails.append("holding a fishing pole at login did not count as fishing")
    cue(g11, "UNIT_SPELLCAST_CHANNEL_START", "player", 7620)
    cue(g11, "UNIT_SPELLCAST_CHANNEL_STOP", "player", 7620)
    if not g11.muted[540252]:
        fails.append("reeling in with the pole still in hand ended fishing")
    g11.equip(1234)
    if g11.muted[540252]:
        fails.append("putting the fishing pole away did not end fishing")
    cue(g11, "UNIT_SPELLCAST_CHANNEL_START", "player", 7620)
    if not g11.muted[540252]:
        fails.append("a line out without a pole in hand did not count as fishing")
    cue(g11, "UNIT_SPELLCAST_CHANNEL_STOP", "player", 7620)
    g11.equip(6256)
    if not g11.muted[540252]:
        fails.append("equipping a fishing pole did not start fishing")
    # Sound in background goes on while fishing and back to the player's own setting afterwards.
    g11.cvars.Sound_EnableSoundWhenGameIsInBG = "0"
    opt(g11.options, "sounds_fishing", "background").set(None, True)
    if g11.cvars.Sound_EnableSoundWhenGameIsInBG != "1":
        fails.append(f"Sound in background was not turned on while fishing: {g11.cvars.Sound_EnableSoundWhenGameIsInBG}")
    # With it on, only the effects channel plays while the line is out. Between casts the pole
    # alone keeps the background sound, and the other channels are the player's own again.
    own = {"Sound_AmbienceVolume": "0.6", "Sound_MusicVolume": "0.4", "Sound_DialogVolume": "0.8",
           "Sound_EnableEmoteSounds": "1", "Sound_EnablePetSounds": "0", "Sound_EnableErrorSpeech": "1"}
    for cvar, value in own.items():
        g11.cvars[cvar] = value
    for cast in (1, 2):
        cue(g11, "UNIT_SPELLCAST_CHANNEL_START", "player", 7620)
        loud = [c for c in own if float(g11.cvars[c]) != 0]
        if loud or g11.cvars.Sound_EnableSoundWhenGameIsInBG != "1":
            fails.append(f"cast {cast}: channels left playing while the line is out: {loud}")
        cue(g11, "UNIT_SPELLCAST_CHANNEL_STOP", "player", 7620)
        changed = [c for c, v in own.items() if float(g11.cvars[c]) != float(v)]
        if changed or g11.cvars.Sound_EnableSoundWhenGameIsInBG != "1":
            fails.append(f"cast {cast}: not put back when the line came in: {changed}")
    # A loading screen ends the cast without a stop event.
    cue(g11, "UNIT_SPELLCAST_CHANNEL_START", "player", 7620)
    g11.fireSpell("PLAYER_ENTERING_WORLD")
    if any(float(g11.cvars[c]) != float(v) for c, v in own.items()):
        fails.append("a loading screen during a cast left the game's channels silent")
    # Turned down for the whole of fishing, ambience goes silent for the cast, then back to its level.
    opt(g11.options, "sounds_fishing", "level").set(None, 0.2)
    opt(g11.options, "sounds_fishing", "ambience").set(None, True)
    levels = [float(g11.cvars.Sound_AmbienceVolume)]
    cue(g11, "UNIT_SPELLCAST_CHANNEL_START", "player", 7620)
    levels.append(float(g11.cvars.Sound_AmbienceVolume))
    cue(g11, "UNIT_SPELLCAST_CHANNEL_STOP", "player", 7620)
    levels.append(float(g11.cvars.Sound_AmbienceVolume))
    if levels != [0.2, 0, 0.2]:
        fails.append(f"ambience did not go to its level, silent, its level: {levels}")
    # A change the player makes during the cast stands.
    cue(g11, "UNIT_SPELLCAST_CHANNEL_START", "player", 7620)
    g11.cvars.Sound_DialogVolume = "0.5"
    cue(g11, "UNIT_SPELLCAST_CHANNEL_STOP", "player", 7620)
    if g11.cvars.Sound_DialogVolume != "0.5":
        fails.append("the player's own dialog volume was overwritten when the line came in")
    # Switched off, the cast changes none of them.
    opt(g11.options, "sounds_fishing", "background").set(None, False)
    cue(g11, "UNIT_SPELLCAST_CHANNEL_START", "player", 7620)
    if g11.cvars.Sound_EnableEmoteSounds != "1" or float(g11.cvars.Sound_MusicVolume) != 0.4:
        fails.append("the cast silenced channels with background sound off")
    cue(g11, "UNIT_SPELLCAST_CHANNEL_STOP", "player", 7620)
    opt(g11.options, "sounds_fishing", "background").set(None, True)
    g11.equip(1234)
    if float(g11.cvars.Sound_AmbienceVolume) != 0.6:
        fails.append("ambience was not put back after fishing")
    if g11.cvars.Sound_EnableSoundWhenGameIsInBG != "0":
        fails.append(f"Sound in background was not put back after fishing: {g11.cvars.Sound_EnableSoundWhenGameIsInBG}")
    # Every other way a cast can end puts the silenced channels back too.
    def silenced():
        return [c for c in own if float(g11.cvars[c]) == 0 and float(own[c]) != 0]
    for cvar, value in own.items():
        g11.cvars[cvar] = value
    for name, stop, undo in (
        ("the option off", lambda: opt(g11.options, "sounds_fishing", "background").set(None, False),
         lambda: opt(g11.options, "sounds_fishing", "background").set(None, True)),
        ("JustQuiet off", lambda: opt(g11.options, "general", "enabled").set(None, False),
         lambda: opt(g11.options, "general", "enabled").set(None, True)),
        ("logging out", lambda: g11.fire("PLAYER_LOGOUT"), lambda: None),
    ):
        cue(g11, "UNIT_SPELLCAST_CHANNEL_START", "player", 7620)
        if not silenced():
            fails.append(f"nothing was silenced before {name}")
        stop()
        left = [c for c in silenced() if c != "Sound_AmbienceVolume"]
        if left:
            fails.append(f"{name} during a cast left channels silent: {left}")
        undo()
        cue(g11, "UNIT_SPELLCAST_CHANNEL_STOP", "player", 7620)
    # A game that closed mid-cast is repaired at the next login.
    lua12, _ = load("cvars.Sound_DialogVolume = '0' cvars.Sound_EnableEmoteSounds = '0' "
                    "JustQuietSettings = { fishing = { saved = { dialog = 0.8, emotes = 1 } } }", project=18)
    g12 = lua12.globals()
    if float(g12.cvars.Sound_DialogVolume) != 0.8 or float(g12.cvars.Sound_EnableEmoteSounds) != 1:
        fails.append("channels left silent by a closed game were not put back at login")

    # Gear can be reported before login is done, when nothing is set up yet.
    try:
        lua13, _ = load("""
GetInventoryItemID = function() return 6256 end
C_Item = { GetItemInfoInstant = function(id) return id, "", "", "", 1, 2, 20 end }
JustQuietSettings = { enabled = true, volume = 25, coverage = 2, categories = { fishing = true }, sounds = {}, custom = {},
    labels = {}, names = {}, muted = {}, fishing = { level = 0, saved = {} } }
fireSpell("PLAYER_EQUIPMENT_CHANGED", 16)
""", project=18)
        if not lua13.globals().muted[540252]:
            fails.append("a pole reported before login did not count as fishing after it")
    except lua51.LuaError as err:
        fails.append(f"gear reported before login raised an error: {err}")

    # A fishing helper's loud button turns JustQuiet's Fishing options on and off instead, and
    # its own volume change is turned off through its own click; with JustQuiet off it is left alone.
    helper = r"""
C_AddOns.IsAddOnLoaded = function(name) return name == "Mastercraft" end
MastercraftDB = { settings = { fishSound = true } }
helperClicks = 0
local label, icon = { text = "Loud" }, { gray = false }
function label:SetText(t) self.text = t end
function icon:SetDesaturated(v) self.gray = v end
local sound = { label = label, icon = icon, scripts = {} }
function sound:GetScript(k) return self.scripts[k] end
function sound:SetScript(k, fn) self.scripts[k] = fn end
sound:SetScript("OnClick", function()
    helperClicks = helperClicks + 1
    MastercraftDB.settings.fishSound = not MastercraftDB.settings.fishSound
    MastercraftFishBar:Refresh()
end)
function sound:Tip() GameTooltip:AddLine("Louder splash") end
MastercraftFishBar = { sound = sound }
function MastercraftFishBar:Refresh()
    label:SetText(MastercraftDB.settings.fishSound and "Loud" or "Sound")
    icon:SetDesaturated(not MastercraftDB.settings.fishSound)
end
tipLines = {}
GameTooltip = { AddLine = function(_, t) tipLines[#tipLines + 1] = t end }
"""
    lua10, _ = load(helper, project=18)
    g10 = lua10.globals()
    hb = g10.MastercraftFishBar.sound
    fish10 = opt(g10.options, "sounds_fishing")
    if g10.MastercraftDB.settings.fishSound or g10.helperClicks != 1:
        fails.append("the helper's loud mode was not turned off through its own click")
    if hb.label.text != "Sound" or not hb.icon.gray:
        fails.append(f"the helper button does not show JustQuiet's Fishing as off: {hb.label.text}")
    hb.scripts["OnClick"](hb)
    if not fish10.args.whole.get() or hb.label.text != "Quiet" or hb.icon.gray:
        fails.append(f"the helper button did not turn JustQuiet's Fishing on: {hb.label.text}")
    if g10.MastercraftDB.settings.fishSound or g10.helperClicks != 1:
        fails.append("the helper button turned the helper's loud mode back on")
    hb.Tip(hb)
    if not any("JustQuiet fishing" in str(line) for line in g10.tipLines.values()):
        fails.append("the helper button's tooltip does not describe JustQuiet's Fishing")
    hb.scripts["OnClick"](hb)
    if fish10.args.whole.get() or hb.label.text != "Sound":
        fails.append("a second click on the helper button did not turn JustQuiet's Fishing off")
    opt(g10.options, "general", "enabled").set(None, False)
    hb.scripts["OnClick"](hb)
    if not g10.MastercraftDB.settings.fishSound or hb.label.text != "Loud" or fish10.args.whole.get():
        fails.append("with JustQuiet off the helper button did not work as the helper made it")
    opt(g10.options, "general", "enabled").set(None, True)
    if g10.MastercraftDB.settings.fishSound or hb.label.text != "Sound":
        fails.append("turning JustQuiet back on did not take the helper button over again")
    # With the helper's fishing module off its loud mode is off too: no click, so no click sound.
    g10.MastercraftDB.settings.fishing = False
    g10.MastercraftDB.settings.fishSound = True
    clicks = g10.helperClicks
    opt(g10.options, "general", "enabled").set(None, False)
    opt(g10.options, "general", "enabled").set(None, True)
    cue(g10, "UNIT_SPELLCAST_CHANNEL_START", "player", 7620)
    if g10.helperClicks != clicks:
        fails.append("the helper's loud button was clicked while its fishing module was off")

    # Fishing page: while the player's own line is out, other splashing is muted and the
    # chosen game volumes are turned down; both are undone when the line comes in.
    lua8, _ = load("JustQuietSettings = { coverage = 3, categories = { drip = true } }", project=18)
    g8 = lua8.globals()
    s8 = settings(g8)
    page8 = opt(g8.options, "sounds_fishing")
    if page8.args.whole.get() or page8.args.splashes.get():
        fails.append("High Coverage or Dripping water turned on the Fishing options")
    general8 = opt(g8.options, "general", "cat_fishing")
    if any(c.isdigit() for c in general8.name) or "sounds." in general8.desc:
        fails.append("the Fishing checkbox counts sounds it never mutes")
    wade, crab, wave, buoy = 540252, 546434, 839955, 566209
    cue(g8, "UNIT_SPELLCAST_CHANNEL_START", "player", 7620)
    if g8.muted[wade] or g8.muted[crab] or g8.cvars.Sound_AmbienceVolume != "0.6" or g8.cvarWrites:
        fails.append("fishing changed splashes or volumes with the fishing options off")
    cue(g8, "UNIT_SPELLCAST_CHANNEL_STOP", "player", 7620)
    page8.args.splashes.set(None, True)
    page8.args.crabs.set(None, True)
    page8.args.waves.set(None, True)
    page8.args.ambience.set(None, True)
    if g8.muted[crab]:
        fails.append("crab footsteps were muted while the line was in")
    if g8.muted[wade] or g8.cvarWrites or not page8.args.level.disabled() is False:
        fails.append("the fishing options acted while the line was in")
    cue(g8, "UNIT_SPELLCAST_CHANNEL_START", "player", 7620)
    if not g8.muted[wave] or not g8.muted[buoy] or g8.muted[615573]:
        fails.append("casting did not mute waves and buoys alone (creaks are off)")
    if not g8.muted[crab] or g8.muted[546423]:
        fails.append("casting did not mute crab footsteps alone (the crab's aggro sound must still play)")
    if not g8.muted[wade] or float(g8.cvars.Sound_AmbienceVolume) != 0 or g8.cvars.Sound_MusicVolume != "0.4":
        fails.append("casting did not mute other splashing and turn ambience down, or touched music")
    if g8.muted[568970]:
        fails.append("the bobber splash is muted while the line is out")
    if fishing_saved(g8).ambience != 0.6:
        fails.append("the player's ambience volume was not kept for later")
    page8.args.level.set(None, 0.8)
    if float(g8.cvars.Sound_AmbienceVolume) != 0.6:
        fails.append("fishing made ambience louder than the player's own setting")
    page8.args.level.set(None, 0.2)
    if float(g8.cvars.Sound_AmbienceVolume) != 0.2:
        fails.append("the fishing level slider did not set ambience")
    cue(g8, "UNIT_SPELLCAST_CHANNEL_STOP", "player", 7620)
    if g8.muted[wade] or g8.muted[crab] or float(g8.cvars.Sound_AmbienceVolume) != 0.6 or fishing_saved(g8).ambience is not None:
        fails.append("reeling in did not restore splashes and the ambience volume")
    cue(g8, "UNIT_SPELLCAST_CHANNEL_START", "player", 7620)
    s8.enabled = False
    opt(g8.options, "general", "enabled").set(None, False)
    if g8.muted[wade] or float(g8.cvars.Sound_AmbienceVolume) != 0.6:
        fails.append("turning JustQuiet off mid-cast left fishing changes in place")
    opt(g8.options, "general", "enabled").set(None, True)
    if float(g8.cvars.Sound_AmbienceVolume) != 0.2:
        fails.append("turning JustQuiet back on mid-cast did not reapply the fishing level")
    # The player moves Ambience during a cast: their choice stands and is not put back.
    g8.cvars.Sound_AmbienceVolume = "0.9"
    page8.args.level.set(None, 0.1)
    if g8.cvars.Sound_AmbienceVolume != "0.9":
        fails.append("JustQuiet overwrote a volume the player changed while fishing")
    cue(g8, "UNIT_SPELLCAST_CHANNEL_STOP", "player", 7620)
    if g8.cvars.Sound_AmbienceVolume != "0.9" or fishing_saved(g8).ambience is not None:
        fails.append("reeling in replaced a volume the player changed while fishing")
    cue(g8, "UNIT_SPELLCAST_CHANNEL_START", "player", 7620)
    if float(g8.cvars.Sound_AmbienceVolume) != 0.1 or fishing_saved(g8).ambience != 0.9:
        fails.append("the next cast did not turn ambience down from the player's new level")
    g8.fire("PLAYER_ENTERING_WORLD")
    if float(g8.cvars.Sound_AmbienceVolume) != 0.9:
        fails.append("a loading screen did not end fishing and put the volume back")
    # The player moves the slider and reels in with nothing in between.
    cue(g8, "UNIT_SPELLCAST_CHANNEL_START", "player", 7620)
    g8.cvars.Sound_AmbienceVolume = "0.7"
    cue(g8, "UNIT_SPELLCAST_CHANNEL_STOP", "player", 7620)
    if g8.cvars.Sound_AmbienceVolume != "0.7" or fishing_saved(g8).ambience is not None:
        fails.append("reeling in right after a slider move replaced the player's volume")
    g8.cvars.Sound_AmbienceVolume = "0.9"
    page8.args.level.set(None, 0.2)
    g8.cvars.Sound_AmbienceVolume = "0.6"
    cue(g8, "UNIT_SPELLCAST_CHANNEL_START", "player", 7620)
    g8.fire("PLAYER_LOGOUT")
    if float(g8.cvars.Sound_AmbienceVolume) != 0.6 or fishing_saved(g8).ambience is not None:
        fails.append("logging out mid-cast left the ambience volume turned down")
    # The game closed mid-cast last time: the kept volume is put back at login.
    lua9, _ = load("cvars.Sound_MusicVolume = '0' JustQuietSettings = { fishing = { music = true, level = 0, saved = { music = 0.4 } } }", project=18)
    g9 = lua9.globals()
    if float(g9.cvars.Sound_MusicVolume) != 0.4 or fishing_saved(g9).music is not None:
        fails.append("a volume left turned down by a closed game was not repaired at login")
    opt(g9.options, "general", "reset").func(None)
    if settings(g9).fishing.music is not None:
        fails.append("Reset all left a fishing option on")

    profiles(fails)
    recorder(fails)

    # a sound the player added that is now on the list
    listed = ns.SOUNDS[1][1]
    try:
        lua2, _ = load(f"JustQuietSettings = {{ custom = {{ [{listed}] = true }} }}")
        s2 = settings(lua2.globals())
        if s2.custom[listed] is not None or s2.sounds[listed] is not True:
            fails.append("listed custom sound was not moved to a per-sound choice")
    except Exception as err:  # noqa: BLE001
        fails.append(f"login with a listed custom sound failed: {str(err)[:200]}")

    for f in fails:
        print("FAIL", f)
    if not fails:
        print("PASS options panel")
    sys.exit(1 if fails else 0)


if __name__ == "__main__":
    main()
