"""Options panel test (pip install lupa).

The options are an AceConfig table. This test checks that JustQuiet never touches Blizzard's
Settings API (its entries taint action button clicks), that checkboxes store a choice only when
it differs from what Coverage or the category gives, that Reset all clears choices, that the
Your sounds page adds and removes rows, and that a sound the player added that later joined
the list moves to a per-sound choice. It also checks that Play plays the file itself, and
that a kit is replayed quieter only while every listed file in it is muted.
Run: python tests/test_panel.py
"""
import os
import sys

import lupa.lua51 as lua51

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FILES = ["Categories.lua", "Sounds.lua", "KitMap_Retail.lua", "KitMap_Forever.lua", "Core.lua"]

STUBS = r"""
WOW_PROJECT_MAINLINE, WOW_PROJECT_CAMELOT = 1, 18
WOW_PROJECT_ID = PROJECT
SOUNDKIT = { IG_SPELLBOOK_OPEN = 829 }
muted = {}
function MuteSoundFile(id) muted[id] = true end
function UnmuteSoundFile(id) muted[id] = nil end
hooks = {}
function hooksecurefunc(name, fn) hooks[name] = fn end
played = {}
C_Sound = { PlaySoundWithOptions = function(o) played[#played + 1] = { kit = o.soundKitID, volume = o.volumeOverride } end }
function PlaySoundFile(id) played[#played + 1] = { file = id } end
C_Timer = { After = function(_, fn) fn() end }
frames = {}
function CreateFrame()
    local f = { events = {} }
    function f:RegisterEvent(e) self.events[e] = true end
    function f:SetScript(_, fn) self.onEvent = fn end
    frames[#frames + 1] = f
    return f
end
SlashCmdList = {}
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
    AddToBlizOptions = function() end,
    Open = function() end, Close = function() end,
}
function LibStub(name)
    if name == "AceConfigRegistry-3.0" then return registry end
    if name == "AceConfigDialog-3.0" then return dialog end
end
function fire(e) for _, f in ipairs(frames) do if f.events[e] then f.onEvent(f, e) end end end
function count(t) local n = 0 for _ in pairs(t) do n = n + 1 end return n end
"""


def load(preset=None, project=1):
    lua = lua51.LuaRuntime(unpack_returned_tuples=True)
    lua.execute("PROJECT = " + str(project) + " " + STUBS)
    ns = lua.table()
    run = lua.eval("function(p, ...) return assert(loadfile(p))(...) end")
    for f in FILES:
        run(os.path.join(ROOT, f), "JustQuiet", ns)
    if preset:
        lua.execute(preset)
    lua.globals().fire("PLAYER_LOGIN")
    return lua, ns


def opt(node, *path):
    for key in path:
        node = node.args[key] if node is not None else None
    return node


def main():
    fails = []
    lua, ns = load()
    g = lua.globals()
    s = g.JustQuietSettings
    o = g.options
    if o is None:
        print("FAIL no options table registered")
        sys.exit(1)
    baseline = g.count(g.muted)

    # AceConfigDialog does not scroll controls placed beside a tree: the root holds only groups
    loose = [k for k, v in o.args.items() if v.type != "group"]
    if loose:
        fails.append(f"root options beside the tree: {loose}")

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
    for key, page in o.args.items():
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

    # a category above Coverage ticked, then unticked back
    hiss = opt(o, "general", "cat_hiss")
    hiss.set(None, True)
    if s.categories["hiss"] is not True or not hiss.get(None):
        fails.append("ticking a category above Coverage was not stored")
    hiss.set(None, False)
    if s.categories["hiss"] is not None:
        fails.append("a category matching Coverage was stored as an override")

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
    custom.args.add.set(None, "999999")
    if not g.muted[999999] or opt(custom, "c999999") is None:
        fails.append("adding a sound on the Your sounds page did not mute it or show a row")
    else:
        opt(custom, "r999999").func(None)
        if g.muted[999999] or opt(custom, "c999999") is not None:
            fails.append("Remove on the Your sounds page did not unmute it or drop the row")
    g.SlashCmdList.JUSTQUIET("add 888888")
    if opt(custom, "c888888") is None:
        fails.append("/jq add did not show the sound on the Your sounds page")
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

    # a sound the player added that is now on the list
    listed = ns.SOUNDS[1][1]
    try:
        lua2, _ = load(f"JustQuietSettings = {{ custom = {{ [{listed}] = true }} }}")
        s2 = lua2.globals().JustQuietSettings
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
