"""Readable labels and page groups for sound files, derived from their paths.

Used by gen_data.py. A row's note in Data/sounds.csv, when present, is the label; otherwise the
file name is matched against NAMED, then parsed as a character emote, then cleaned up word by
word. Labels are for players, so they say what is heard, not how the file is named. The addon
numbers labels that repeat on a page. A file that matches nothing is an error: add it to NAMED.
"""
import re

GROUPS = ["Interface and items", "Characters", "Creatures", "World", "Spells"]
TOP_GROUP = {"interface": 0, "item": 0, "character": 1, "creature": 2, "doodad": 3, "emitters": 3,
             "ambience": 3, "event": 3, "spell": 4, "spells": 4}

NAMED = [  # (file name regex, label); a trailing number or letter becomes the variant
    (r"^iabilitiesopen", "Spellbook: open"), (r"^iabilitiesclose", "Spellbook: close"),
    (r"^iabilitiesturnpage", "Spellbook: turn page"),
    (r"^iquestlogopen", "Quest log and map: open"), (r"^iquestlogclose", "Quest log and map: close"),
    (r"^uminimapopen", "Minimap: open"), (r"^uminimapclose", "Minimap: close"),
    (r"^talentscreenopen", "Talents: open"), (r"^talentscreenclose", "Talents: close"),
    (r"^idrinking", "Drinking"), (r"^ieating", "Eating"),
    (r"^pickupbag", "Pick up a bag"), (r"^putdownbag", "Put down a bag"),
    (r"^pickupbook", "Pick up a book"), (r"^putdownbook", "Put down a book"),
    (r"^pickupcloth_leather", "Pick up cloth or leather"), (r"^putdowncloth_leather", "Put down cloth or leather"),
    (r"^pickupfoodgeneric", "Pick up food"), (r"^putdownfoodgeneric", "Put down food"),
    (r"^pickupmeat", "Pick up meat"), (r"^putdownmeat", "Put down meat"),
    (r"^pickupparchment_paper", "Pick up parchment"), (r"^putdownparchment_paper", "Put down parchment"),
    (r"^skinning", "Skinning"), (r"^ui_bagsorting", "Bag sorting"), (r"^usecrinklingpaper", "Crinkling paper"),
    (r"^feast_aurastart", "Feast"), (r"^fx_bite_eat_flesh", "Bite: flesh"), (r"^fx_bite_eat_plant", "Bite: plant"),
    (r"^fx_brewbubblefizz", "Brew fizz"), (r"^spell_mk_brew_drink", "Monk: drink brew"),
    (r"^spell_mk_tea_drink", "Monk: drink tea"), (r"^fx_battlepet_ability_lick", "Battle pet: lick"),
    (r"primaldog_foley_eating", "Primal dog: eating"), (r"^mon_goren_eating", "Goren: eating"),
    (r"^mon_pug_dog_panting", "Pug: panting"), (r"^mon_pug_dog_sniff", "Pug: sniff"),
    (r"^mon_verming_snorts", "Virmen: snort"), (r"^pet_tigercub_yawn", "Tiger cub: yawn"),
    (r"^fleshgolembelch", "Flesh golem: belch"), (r"^coil_meksteam", "Mekgineer Steamrigger: steam"),
    (r"^mon_naga_hiss_layer_long", "Naga: long hiss"), (r"^mon_naga_hiss_layer_short", "Naga: short hiss"),
    (r"^mon_steel_warhorse_breath", "Warhorse: breathing"),
    (r"captvomitgoo", "Vashj'ir intro: vomit"), (r"captvomitvox", "Vashj'ir intro: retching"),
    (r"murderrow-ext-cough", "Silvermoon: coughing"), (r"steamemitter", "Ironforge: steam"),
    (r"airbrakehiss", "Rocket drill: air brake hiss"), (r"warcreche-waterdrips", "Forbidden Reach: water drips"),
    (r"hotspring_boil", "Hot spring: boiling"), (r"^coilfangsteamvault", "Steamvault: ambience"),
    (r"^gundrakwatersteam", "Gundrak: water and steam"), (r"necropolis_int_whispers", "Nazmir necropolis: whispers"),
    (r"oldgodwhispers", "Old God whispers"), (r"nzothfish_whispers", "N'Zoth fish: whispers"),
    (r"mantid_queen_whispers", "Mantid queen: whispers"),
    (r"^bf\d*_oildrips", "Oil drips"), (r"^deepholm_mercurydrip", "Deepholm: mercury drip"),
    (r"^fx_cave_water_dripping", "Cave: dripping water"), (r"^fx_drippingamber", "Dripping amber"),
    (r"^fx_water_drip_", "Water drip"), (r"^fx_waterdrips_loop", "Water drips"),
    (r"^worgen_rain_drips", "Rain drips"), (r"^worgen_paper_animated", "Blowing paper"),
    (r"inkandquill", "Ink and quill"), (r"^nerubianegg_closed_inhale", "Nerubian egg: inhale"),
    (r"^nerubianegg_closed_exhale", "Nerubian egg: exhale"),
    (r"^borean_geysersteamstand", "Borean Tundra: geyser steam"), (r"^coilfang_steam_choppy", "Coilfang: steam burst"),
    (r"^deadminesteamwhistleon", "Deadmines: steam whistle"),
    (r"mechagon_arenafloordoor", "Mechagon: arena door steam"), (r"mechagon_buttonconsole", "Mechagon: console steam"),
    (r"mechagonsteam", "Mechagon: steam"), (r"gnome_vaultdoor_close", "Gnome vault door: closing steam"),
    (r"gnome_vaultdoor_open", "Gnome vault door: opening steam"), (r"steamcosmetic", "Steam puff"),
    (r"^go_ironforgesteamtank", "Ironforge: steam tank"), (r"^go_ul_titansteam", "Ulduar: titan steam"),
    (r"uldum_pyramid_peak_steam", "Uldum: pyramid steam"), (r"^jewelcraft_grinder", "Jewelcrafting grinder: steam"),
    (r"^sizzle", "Sizzle"), (r"^steamgeyser", "Steam geyser"), (r"^steamwarmloop", "Warm steam"),
    (r"^steamloop", "Steam"),
]
NAMED = [(re.compile(p), label) for p, label in NAMED]

RACES = {
    "bloodelf": "Blood Elf", "draenei": "Draenei", "dwarf": "Dwarf", "gnome": "Gnome", "goblin": "Goblin",
    "human": "Human", "nightelf": "Night Elf", "orc": "Orc", "tauren": "Tauren", "troll": "Troll",
    "undead": "Undead", "scourge": "Undead", "worgen": "Worgen", "gilnean": "Worgen (human form)",
    "pandaren": "Pandaren", "nightborne": "Nightborne", "voidelf": "Void Elf",
    "highmountaintauren": "Highmountain Tauren", "lightforgeddraenei": "Lightforged Draenei",
    "zandalaritroll": "Zandalari Troll", "kultiranhuman": "Kul Tiran", "kultiran": "Kul Tiran",
    "darkirondwarf": "Dark Iron Dwarf", "vulpera": "Vulpera", "magharorc": "Mag'har Orc",
    "mechagnome": "Mechagnome", "dracthyrdragonkin": "Dracthyr", "dracthyrvisage": "Dracthyr (visage)",
    "earthendwarfearthen": "Earthen", "harronirharanir": "Haranir", "skyborneelf": "Skyborne Elf",
    "dhbloodelf": "Blood Elf demon hunter", "dhnightelf": "Night Elf demon hunter",
}
ACTIONS = {"kiss": "kiss", "sigh": "sigh", "yawn": "yawn", "eat": "eating", "sniff": "sniff",
           "drink": "drinking", "runbreathing": "breathing while running", "breathing": "breathing", "emotesniff": "sniff"}
EMOTE = re.compile(r"^(?P<race>[a-z]+?)(?P<sex>female|male)(?:emote)?(?P<act>%s)(?:loop)?(?P<n>\d*)$"
                   % "|".join(sorted(ACTIONS, key=len, reverse=True)))


def label_for(path, note, file_id):
    """The label without a variant number; the addon numbers labels that repeat on a page."""
    if note:
        return note
    stem = path.rsplit("/", 1)[-1].rsplit(".", 1)[0]
    stem = re.sub(r"_?%s$" % file_id, "", stem)          # some names end in their own file ID
    for rx, label in NAMED:
        if rx.search(stem):
            return label
    squashed = re.sub(r"^vo_(\d+_)?", "", stem)
    squashed = re.sub(r"^pc", "", squashed.replace("_", "").replace("-", ""))
    m = EMOTE.match(squashed)
    if m and m.group("race") in RACES:
        return f"{RACES[m.group('race')]} {m.group('sex')}: {ACTIONS[m.group('act')]}"
    raise SystemExit(f"{file_id}: no label for {path}; add a note in sounds.csv or a NAMED entry in sound_labels.py")


def group_for(path):
    return TOP_GROUP.get(path.split("/")[1], 3)


def natural_key(text):
    return [int(t) if t.isdigit() else t.lower() for t in re.split(r"(\d+)", text)]
