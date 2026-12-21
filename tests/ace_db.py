"""Loads the vendored LibStub, CallbackHandler, AceDB and AceDBOptions into a test's Lua, so
profiles are tested against the real library. Libraries a test stubs itself (a LibStub function
it defined) still win.
"""
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LIBS = ["LibStub/LibStub.lua", "CallbackHandler-1.0/CallbackHandler-1.0.lua", "AceDB-3.0/AceDB-3.0.lua",
        "AceDBOptions-3.0/AceDBOptions-3.0.lua"]
GAME = r"""
testStub, LibStub = LibStub, nil
strmatch = strmatch or string.match
geterrorhandler = geterrorhandler or function() return error end
securecallfunction = securecallfunction or function(fn, ...) return fn(...) end
playerName = playerName or "Tester"
function UnitName() return playerName end
function UnitNameUnmodified() return playerName end
function GetCurrentRegionName() return "US" end
function strlenutf8(text) return select(2, text:gsub("[^\128-\191]", "")) end
function GetRealmName() return "Realm" end
function UnitClass() return "Druid", "DRUID" end
function UnitRace() return "Tauren", "Tauren" end
function UnitFactionGroup() return "Horde" end
function GetCurrentRegion() return 1 end
GetLocale = GetLocale or function() return "enUS" end
NORMAL_FONT_COLOR_CODE, FONT_COLOR_CODE_CLOSE = "", ""
"""
WRAP = r"""
local real = LibStub
LibStub = setmetatable({}, { __index = real, __call = function(_, name)
    return testStub and testStub(name) or real:GetLibrary(name, true)
end })
"""


def install(lua):
    lua.execute(GAME)
    run = lua.eval("function(p) assert(loadfile(p))() end")
    for lib in LIBS:
        run(os.path.join(ROOT, "Libs", lib))
    lua.execute(WRAP)


def settings(g, profile="Default"):
    """The saved settings of a profile."""
    return g.JustQuietDB.profiles[profile]


def fishing_saved(g):
    return g.JustQuietDB["global"].fishingSaved
