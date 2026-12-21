"""Locale test (pip install lupa).

Every interface text is looked up in ns.L by its English wording. This checks, for each file in
Locales/, that it translates exactly the texts the addon uses (none missing, none left over),
that each translation keeps the English text's format tokens in the same order, that the TOC
loads it, and that the options and chat commands run in that language without a Lua error.
Run: python tests/test_locales.py
"""
import glob
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import test_panel  # noqa: E402

ROOT = test_panel.ROOT
STR = r'"((?:[^"\\]|\\.)*)"'
FILES = ["Locale.lua", None, "Categories.lua", "Sounds.lua", "KitMap_Retail.lua", "KitMap_Forever.lua", "Share.lua", "Core.lua", "Recorder.lua"]
# Texts that may read the same in another language.
SAME_OK = {"Play", "General", "Volume", "on", "off"}


def read(name):
    with open(os.path.join(ROOT, name), encoding="utf-8") as fh:
        return fh.read()


def used_keys():
    keys = set(re.findall(r"(?:label|tooltip) = " + STR, read("Categories.lua")))
    keys.update(re.findall(STR, re.search(r"ns\.SOUND_GROUPS = \{(.*?)\}", read("Sounds.lua")).group(1)))
    keys.update(re.findall(r"L\[" + STR + r"\]", read("Core.lua") + read("Recorder.lua")))
    return keys


def sound_labels():
    return set(re.findall(r'^\s*\{ \d+, "\w+", ' + STR + r", \d, ", read("Sounds.lua"), re.M))


def tokens(text):
    return re.findall(r"%[%ds]", text)


def run_in(locale, path, fails):
    """Load the addon in this language and walk the texts that are built with format()."""
    lua = test_panel.lua51.LuaRuntime(unpack_returned_tuples=True)
    lua.execute("PROJECT = 18 " + test_panel.STUBS + f' function GetLocale() return "{locale}" end')
    test_panel.ace_db.install(lua)
    ns = lua.table()
    run = lua.eval("function(p, ...) return assert(loadfile(p))(...) end")
    for f in FILES:
        run(path if f is None else os.path.join(ROOT, f), "JustQuiet", ns)
    g = lua.globals()
    g.fire("PLAYER_LOGIN")
    g.namesFile["JustQuiet_Names_Forever"] = os.path.join(ROOT, "JustQuiet_Names_Forever", "Names.lua")
    o = g.options
    if ns.L["Play"] == "Play" and ns.L["Your sounds"] == "Your sounds":
        fails.append(f"{locale}: the file did not load its translations for this language")
    try:
        general = test_panel.opt(o, "general")
        custom = test_panel.opt(o, "custom")
        for volume in (0, 25, 100):
            test_panel.settings(g).volume = volume
            general.args.volumeNote.name()
        test_panel.settings(g).volume = 25
        for query in ("tiger", "tiger stand", "zzzqqq", "999999 999998", "567440"):
            custom.args.find.set(None, query)
            custom.args.note.name()
        custom.args.find.set(None, "562394")
        custom.args.addPicked.func(None)
        custom.args.addPicked.func(None)
        test_panel.opt(custom, "n562394").func(None)
        for page in test_panel.pages(o).values():
            for option in page.args.values():
                for field in ("name", "desc"):
                    value = option[field]
                    if value is not None and not isinstance(value, str):
                        value(lua.table(handler=page.handler))
        for command in ("", "help", "status", "list", "log", "log", "add 111111 567440", "remove 111111 5",
                        "add x", "play x", "find tiger", "toggle", "toggle"):
            g.SlashCmdList.JUSTQUIET(command)
    except Exception as err:  # noqa: BLE001
        fails.append(f"{locale}: running in this language failed: {str(err)[:300]}")


def main():
    fails = []
    want = used_keys()
    labels = sound_labels()
    untranslated = {}
    toc = read("JustQuiet.toc").replace("\\", "/")
    paths = sorted(glob.glob(os.path.join(ROOT, "Locales", "*.lua")))
    if not paths:
        fails.append("no locale files")
    for path in paths:
        name = os.path.basename(path)
        locale = name[:-4]
        raw = open(path, "rb").read()
        # A Windows checkout (core.autocrlf) has CRLF line ends; the patterns below expect LF.
        text = raw.decode("utf-8").replace("\r\n", "\n")
        if raw.startswith(b"\xef\xbb\xbf"):
            fails.append(f"{name}: starts with a byte order mark")
        if "Locales/" + name not in toc:
            fails.append(f"{name}: not loaded by the TOC")
        if f'"{locale}"' not in text:
            fails.append(f"{name}: does not check for its own game language")
        if "—" in text or "―" in text:
            fails.append(f"{name}: has an em dash")
        pairs = re.findall(r"^L\[" + STR + r"\] = " + STR + r"$", text, re.M)
        lines = [line for line in text.splitlines() if line.startswith("L[")]
        if len(pairs) != len(lines):
            fails.append(f"{name}: {len(lines) - len(pairs)} entries are not a plain one-line string")
        got = {k for k, _ in pairs}
        if len(got) != len(pairs):
            fails.append(f"{name}: a text is translated twice")
        for k in sorted(want - got):
            fails.append(f"{name}: missing {k[:60]!r}")
        # A sound name with no translation reads in English: reported, not a failure, so a new
        # sound can be listed before every language has a name for it.
        untranslated[name] = len(labels - got)
        for k in sorted(got - want - labels):
            fails.append(f"{name}: translates a text the addon does not use: {k[:60]!r}")
        same = 0
        for k, v in pairs:
            if tokens(k) != tokens(v):
                fails.append(f"{name}: format tokens differ for {k[:60]!r}: {tokens(v)}")
            if not v.strip():
                fails.append(f"{name}: empty translation for {k[:60]!r}")
            if v == k and k not in SAME_OK:
                same += 1
        if same > 12:
            fails.append(f"{name}: {same} texts are still in English")
        toc_note = re.search(r"^## Notes-" + locale + r": (.+)$", toc, re.M)
        if not toc_note or toc_note.group(1).startswith("Turns down"):
            fails.append(f"{name}: the TOC has no translated Notes-{locale} line")
        if not any(f.startswith(name) for f in fails):
            run_in(locale, path, fails)

    for f in fails[:60]:
        print("FAIL", f)
    if not fails:
        print(f"PASS locales ({len(paths)} files, {len(want)} texts, {len(labels)} sound names)")
        for name, count in sorted(untranslated.items()):
            if count:
                print(f"  note: {name} has {count} sound names still in English")
    sys.exit(1 if fails else 0)


if __name__ == "__main__":
    main()
