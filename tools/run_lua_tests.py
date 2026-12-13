"""Run this addon's offline checks (pip install lupa).

1. Load test: every Lua file a TOC loads is compiled and run at file scope under Lua 5.1,
   once per client that TOC's Interface line lists (Retail 12.x, WoW Forever 1.x). The root TOC
   and each companion addon's TOC (<folder>/<folder>.toc) are loaded separately. Missing WoW
   globals are permissive no-op stubs, so this catches syntax errors and file-scope failures,
   not behavior. XML entries and vendored libraries (Libs/) are skipped.
2. Every existing test: test_*.py in the addon root or tests/, each run in its own process.

Run: python tools/run_lua_tests.py
"""
import glob
import os
import subprocess
import sys

try:
    import lupa.lua51 as lua51
except ImportError:
    sys.exit("needs Lua 5.1 bindings: pip install lupa")

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

# Any global the game would provide resolves to a callable, indexable, writable stub.
STUBS = r"""
local function stub()
    return setmetatable({}, {
        __index = function(t, k) local v = stub(); rawset(t, k, v); return v end,
        __call = function() return stub() end,
    })
end
local client, interface = ...
if client == "forever" then WOW_PROJECT_CAMELOT, WOW_PROJECT_ID = 99, 99
else WOW_PROJECT_MAINLINE, WOW_PROJECT_ID = 1, 1 end
function GetBuildInfo() return "stub", "0", "stub", interface end
SlashCmdList = {}
setmetatable(_G, { __index = function(t, k) local v = stub(); rawset(t, k, v); return v end })
"""


def find_tocs():
    tocs = glob.glob(os.path.join(ROOT, "*.toc")) or glob.glob(os.path.join(ROOT, "*.toc_"))
    if not tocs:
        sys.exit("no TOC found")
    # Companion addons (the per-client name indexes) ship as their own folders beside this one.
    companions = [t for t in glob.glob(os.path.join(ROOT, "*", "*.toc"))
                  if os.path.basename(t)[:-4] == os.path.basename(os.path.dirname(t))]
    return [tocs[0]] + sorted(companions)


def toc_info(toc):
    base = os.path.relpath(os.path.dirname(toc), ROOT)
    files, clients = [], []
    for line in open(toc, encoding="utf-8-sig").read().splitlines():
        line = line.strip()
        if line.startswith("## Interface:"):
            for value in line.split(":", 1)[1].split(","):
                value = int(value.strip())
                clients.append(("forever" if value < 20000 else "retail", value))
        elif line and not line.startswith("#"):
            rel = line.replace("\\", "/")
            files.append(rel if base == "." else f"{base.replace(os.sep, '/')}/{rel}")
    return files, clients


def load_test(name, files, clients):
    failures = 0
    for client, interface in clients:
        lua = lua51.LuaRuntime(unpack_returned_tuples=True)
        lua.execute(STUBS, client, interface)
        run = lua.eval("function(path, ...) return assert(loadfile(path))(...) end")
        ns = lua.table()  # the game passes one shared addon table to every file
        for rel in files:
            if not rel.lower().endswith(".lua") or rel.startswith("Libs/"):
                continue
            try:
                run(os.path.join(ROOT, rel), name, ns)
                print(f"PASS [{client}] load {rel}")
            except Exception as err:  # noqa: BLE001 - report every Lua error
                failures += 1
                print(f"FAIL [{client}] load {rel}: {str(err).splitlines()[0][:400]}")
    return failures


def existing_tests():
    failures = 0
    tests = sorted(glob.glob(os.path.join(ROOT, "test_*.py")) + glob.glob(os.path.join(ROOT, "tests", "test_*.py")))
    for test in tests:
        rel = os.path.relpath(test, ROOT)
        proc = subprocess.run([sys.executable, test], cwd=ROOT, capture_output=True, text=True)
        if proc.returncode == 0:
            print(f"PASS {rel}")
        else:
            failures += 1
            print(f"FAIL {rel}\n{(proc.stdout + proc.stderr).strip()[-2000:]}")
    return failures


def main():
    os.chdir(ROOT)
    failures = 0
    for toc in find_tocs():
        files, clients = toc_info(toc)
        failures += load_test(os.path.splitext(os.path.basename(toc))[0], files, clients)
    failures += existing_tests()
    print(f"{failures} failure(s)")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
