"""Behavior test for Core.lua under stubbed WoW APIs (pip install lupa).

Logs in on each client and checks which files get muted for the default Coverage, then
exercises /jquiet toggle, add, remove and the PlaySound replay.
Run: python tests/test_core.py
"""
import csv
import os
import sys

import lupa.lua51 as lua51

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ace_db  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FILES = ["Categories.lua", "Sounds.lua", "KitMap_Retail.lua", "KitMap_Forever.lua", "Share.lua", "Core.lua", "Recorder.lua"]

STUBS = r"""
local client = ...
WOW_PROJECT_MAINLINE, WOW_PROJECT_CAMELOT = 1, 18
WOW_PROJECT_ID = (client == "forever") and 18 or 1
muted, calls, played = {}, {}, {}
function MuteSoundFile(id) muted[id] = true end
function UnmuteSoundFile(id) muted[id] = nil end
function PlaySoundFile(id) played[#played + 1] = { file = id, muted = muted[id] } end
hooks = {}
function hooksecurefunc(name, fn) hooks[name] = fn end
function PlaySound(kit) if hooks.PlaySound then hooks.PlaySound(kit) end end
C_Sound = { PlaySoundWithOptions = function(p) played[#played + 1] = { kit = p.soundKitID, volume = p.volumeOverride } end }
C_Timer = { After = function(_, fn) fn() end }
C_AddOns = { GetAddOnMetadata = function() return "test" end }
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
Settings = nil -- the options panel is skipped without AceConfig
function fire(event) for _, f in ipairs(frames) do if f.onEvent and f.events[event] then f.onEvent(f, event) end end end
"""


def expected(client, coverage):
    tiers = {"eating": 1, "mouth": 1, "nose": 1, "breath": 1, "hands": 2, "paper": 2, "rustle": 2, "flesh": 2, "drip": 3, "hiss": 3,
             "tradeskill": 3, "fishing": 4}
    own_checkbox = ("mining", "blacksmith", "alchemy", "engineering")  # muted only when ticked
    out = set()
    with open(os.path.join(ROOT, "Data", "sounds.csv"), encoding="utf-8") as fh:
        for row in csv.DictReader(fh):
            if client in row["clients"].split("+") and tiers[row["category"]] <= coverage \
                    and not any(w in row["path"] for w in own_checkbox):
                out.add(int(row["file_id"]))
    return out


def run(client):
    lua = lua51.LuaRuntime(unpack_returned_tuples=True)
    lua.execute(STUBS, client)
    ace_db.install(lua)
    ns = lua.table()
    for f in FILES:
        lua.eval("function(p, ...) return assert(loadfile(p))(...) end")(os.path.join(ROOT, f), "JustQuiet", ns)
    g = lua.globals()
    g.fire("PLAYER_LOGIN")
    muted = lambda: {int(k) for k in g.muted.keys()}  # noqa: E731
    slash = g.SlashCmdList["JUSTQUIET"]
    fails = []

    # /jq belongs to another addon in the same family; a shared alias leaves one unreachable
    aliases = []
    i = 1
    while g[f"SLASH_JUSTQUIET{i}"] is not None:
        aliases.append(g[f"SLASH_JUSTQUIET{i}"])
        i += 1
    if aliases != ["/justquiet", "/jquiet"]:
        fails.append(f"slash commands are {aliases}, expected /justquiet and /jquiet")

    want = expected(client, 2)
    if muted() != want:
        fails.append(f"coverage 2 muted {len(muted())}, expected {len(want)}")

    ace_db.settings(g).coverage = 3
    slash("toggle"); slash("toggle")  # re-applies with the new coverage
    want3 = expected(client, 3)
    if muted() != want3:
        fails.append(f"coverage 3 muted {len(muted())}, expected {len(want3)}")

    slash("toggle")
    if muted():
        fails.append(f"disabled but {len(muted())} files still muted")
    slash("toggle")

    slash("add 123456789")
    if 123456789 not in muted():
        fails.append("custom sound not muted after /jquiet add")
    slash("remove 123456789")
    if 123456789 in muted():
        fails.append("custom sound still muted after /jquiet remove")

    some = sorted(want3)[0]
    slash(f"remove {some}")
    if some in muted():
        fails.append("listed sound still muted after /jquiet remove")

    # replay: pick a kit that plays a muted file; the replay must happen with the file unmuted
    kit = next(iter(k for k, files in ns.KIT_FILES.items() if any(int(f) in muted() for f in files.values())), None)
    if kit is None:
        fails.append("no kit plays a muted file")
    else:
        g.played = lua.table()
        g.PlaySound(kit)
        if len(g.played) != 1 or g.played[1].kit != kit or abs(g.played[1].volume - 0.25) > 1e-9:
            fails.append("PlaySound hook did not replay the kit at 25%")
        files = [int(f) for f in ns.KIT_FILES[kit].values()]
        if not all(f in muted() for f in files if f != some):
            fails.append("files not muted again after replay")
    return fails


def main():
    failures = 0
    for client in ("retail", "forever"):
        fails = run(client)
        for f in fails:
            print(f"FAIL [{client}] {f}")
        if not fails:
            print(f"PASS [{client}] core behavior")
        failures += len(fails)
    sys.exit(1 if failures else 0)


if __name__ == "__main__":
    main()
