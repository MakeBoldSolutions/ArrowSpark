"""Ski-run level names for the Advanced, Expert and Master tiers.

The three hardest tiers are named like runs on one giant mountain: Advanced
levels are the black-diamond runs, Expert the double-black steeps, and Master
the summits and backcountry above them. Every name is an arrow or archery pun
on ski terrain.

Names are chosen deterministically. Each tier first uses its own signature
names (whole hand-written puns), then pairs an archery word with a piece of
that tier's terrain, alliterating pairs first ("Crossbow Couloir", "Bullseye
Bowl"). Inside each group the order is a SHA-256 ranking of the text, so the
result never depends on a Python version, a random module or dictionary
order. No two levels in the catalog share a name, no archery word is paired
twice inside one tier, and every name fits the Level Select button.

Usage (from the repository root):
  python tests/level_names.py             print the names each level would get
  python tests/level_names.py --write     write them into the recipes and the hand-built packs
  python tests/level_names.py --check     exit 1 unless recipes and packs already carry them

Rebuild the generated packs from their recipes afterwards
(tests/run_level_pack_build.py), so the packs pick up the recipe titles.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import re
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
CATALOG = REPO / "levels" / "catalog.json"
PACKS = REPO / "levels" / "packs"
RECIPES = REPO / "levels" / "recipes"

TIERS = ("advanced", "expert", "master")
MAX_LENGTH = 24

# The catalog check forbids difficulty wording in titles.
BANNED = ("difficulty", "level", "easy medium hard")

# Levels the story and the site already name. They keep their titles.
KEEP = {"dense_weave", "almost_a_knot", "reference_knot"}

# Packs whose levels are named for their shape in their recipe (the shaped
# knots). They keep those titles, and no other level may take one.
OWN_NAME_PACKS = {"master_knots"}

# Archery words. Each is paired with terrain at most once per tier.
ARCHERY = (
    "Arrowhead", "Archer's", "Bowstring", "Broadhead", "Bullseye", "Crossbow",
    "Cupid's", "Deadeye", "Feather", "Fletcher's", "Fletching", "Flight Path",
    "Hawkeye", "Headstrong", "Longbow", "Loose Arrow", "Nock", "Point Blank",
    "Quiver", "Ricochet", "Robin Hood's", "Sharpshooter", "Shaft", "Stray Arrow",
    "Straight Shot", "Tailspin", "Tell's", "Twang", "Volley", "Windage",
    "Aim", "Arrowroot", "Arrowsmith", "Bolt", "Bowman's", "Draw Weight",
    "Notch", "Overdraw", "Sight Line", "Target", "Trueflight", "Yew",
)

# The terrain of each tier, from groomed black runs to the summit.
TERRAIN = {
    "advanced": (
        "Bend", "Bowl", "Glade", "Gully", "Moguls", "Ridge", "Run", "Slope",
        "Switchback", "Trail", "Traverse", "Woods",
    ),
    "expert": (
        "Chute", "Cliffs", "Cornice", "Couloir", "Drop", "Face", "Gauntlet",
        "Headwall", "Plunge", "Spine", "Steeps", "Wall",
    ),
    "master": (
        "Abyss", "Arete", "Avalanche", "Col", "Crevasse", "Glacier", "Icefall",
        "Massif", "Peak", "Pinnacle", "Summit", "Whiteout",
    ),
}

# Whole puns, used before any generated pair.
SIGNATURES = {
    "advanced": (
        "Arrowdynamic", "Aim High Trail", "Bend It Like Bowman", "Bow Down Bowl",
        "Head for the Hills", "Mogul Fletch", "Quiver Me Timbers", "Ski You Later",
        "Straight and Arrow", "Tip of the Iceberg", "Tree Well Aimed", "Shoot the Breeze",
    ),
    "expert": (
        "Arrow-Raising Descent", "Couloir Me Crazy", "Double Black Arrow", "Downhill Draw",
        "Point Break", "Shoot the Chute", "Slippery Slope Shot", "Tail of Two Cliffs",
        "The Long Way Down", "Fletcher's Freefall", "Drop the Bow", "Sheer Arrogance",
    ),
    "master": (
        "Arrowvalanche", "Glacier Than Thou", "Kilimanjarrow", "Matterhorn of Fact",
        "Mount Fletchmore", "Peak Performance", "Snow Way Out", "Summit to Remember",
        "Yeti Set Go", "Abominable Archer", "Mount Everarrow", "The Final Descent",
    ),
}


def _rank(text: str) -> str:
    return hashlib.sha256(text.encode("utf-8")).hexdigest()


def _initial(word: str) -> str:
    return re.sub(r"[^a-z]", "", word.lower())[:1]


def candidates(tier: str) -> list[tuple[str, str | None]]:
    """(name, archery word or None) for one tier, in the order they are used."""
    signatures = sorted(SIGNATURES[tier], key=lambda name: _rank(f"{tier}|sig|{name}"))
    pairs = [(f"{word} {place}", word) for word in ARCHERY for place in TERRAIN[tier]]
    pairs = [pair for pair in pairs if len(pair[0]) <= MAX_LENGTH]
    alliterative = [pair for pair in pairs if _initial(pair[1]) == _initial(pair[0].split(" ")[-1])]
    others = [pair for pair in pairs if pair not in alliterative]
    alliterative.sort(key=lambda pair: _rank(f"{tier}|a|{pair[0]}"))
    others.sort(key=lambda pair: _rank(f"{tier}|b|{pair[0]}"))
    return [(name, None) for name in signatures] + alliterative + others


def names_for(tier: str, count: int, taken: set[str]) -> list[str]:
    """`count` unique names for a tier, never reusing anything in `taken`.

    The chosen names are then spread along the tier by their rank, so the
    signature puns are not all bunched at the easy end.
    """
    chosen: list[str] = []
    used_words: set[str] = set()
    for name, word in candidates(tier):
        if len(chosen) == count:
            break
        if name.lower() in taken or (word is not None and word in used_words):
            continue
        if any(banned in name.lower() for banned in BANNED):
            continue
        chosen.append(name)
        taken.add(name.lower())
        if word is not None:
            used_words.add(word)
    if len(chosen) < count:
        raise SystemExit(f"level_names: only {len(chosen)} names available for {tier}, {count} needed")
    return sorted(chosen, key=lambda name: _rank(f"{tier}|order|{name}"))


def _write(path: Path, text: str) -> None:
    """Writes text with LF line endings on every platform, like the files it replaces."""
    path.write_bytes(text.encode("utf-8"))


def _load(path: Path) -> dict:
    return json.loads(path.read_text(encoding="utf-8"))


def catalog_levels() -> list[dict]:
    """Every level in catalog order, with the pack it lives in."""
    levels = []
    for pack in _load(CATALOG)["packs"]:
        path = PACKS / f"{pack}.json"
        if not path.exists():
            continue  # not built yet; its recipe still lists the ids to name
        for level in _load(path)["levels"]:
            levels.append({"id": level["id"], "title": level["title"], "group": level["group"], "pack": pack})
    return levels


def tier_ids(levels: list[dict], recipes: dict[str, dict]) -> dict[str, list[str]]:
    """The ids to name in each tier: the catalog's own levels plus any recipe
    level not built into a pack yet, in catalog then recipe order."""
    ids = {tier: [level["id"] for level in levels if level["group"] == tier and level["pack"] not in OWN_NAME_PACKS]
           for tier in TIERS}
    for recipe in recipes.values():
        tier = recipe["group"]
        if tier in ids and recipe["pack"] not in OWN_NAME_PACKS:
            for level in recipe["levels"]:
                if level["id"] not in ids[tier]:
                    ids[tier].append(level["id"])
    return ids


def plan() -> dict[str, str]:
    """id -> name for every level this tool names."""
    levels = catalog_levels()
    recipes = {path.stem: _load(path) for path in sorted(RECIPES.glob("*.json"))}
    ids = tier_ids(levels, recipes)
    taken = {level["title"].lower() for level in levels
             if level["group"] not in TIERS or level["id"] in KEEP or level["pack"] in OWN_NAME_PACKS}
    for recipe in recipes.values():
        if recipe["pack"] in OWN_NAME_PACKS:
            taken.update(level["title"].lower() for level in recipe["levels"])
    names: dict[str, str] = {}
    for tier in TIERS:
        to_name = [level_id for level_id in ids[tier] if level_id not in KEEP]
        for level_id, name in zip(to_name, names_for(tier, len(to_name), taken)):
            names[level_id] = name
    return names


def _replace_title(text: str, level_id: str, title: str) -> str:
    """Replaces one level's title line in a pack, leaving every other byte as is."""
    pattern = re.compile(r'("id": "' + re.escape(level_id) + r'",\s*\n\s*"title": )"[^"\n]*"')
    updated, count = pattern.subn(lambda match: match.group(1) + json.dumps(title), text)
    if count != 1:
        raise SystemExit(f"level_names: could not find the title of '{level_id}'")
    return updated


def apply(names: dict[str, str], write: bool) -> list[str]:
    """Brings recipes and hand-built packs in line with `names`. Returns what
    differs (or differed, when writing)."""
    differences = []
    for path in sorted(RECIPES.glob("*.json")):
        recipe = _load(path)
        changed = False
        for level in recipe["levels"]:
            name = names.get(level["id"])
            if name is not None and level["title"] != name:
                differences.append(f"{path.name}: {level['id']} '{level['title']}' -> '{name}'")
                level["title"] = name
                changed = True
        if changed and write:
            _write(path, json.dumps(recipe, indent=1) + "\n")
    recipe_ids = {level["id"] for path in RECIPES.glob("*.json") for level in _load(path)["levels"]}
    for level in catalog_levels():
        name = names.get(level["id"])
        if name is None or level["id"] in recipe_ids or level["title"] == name:
            continue
        differences.append(f"{level['pack']}.json: {level['id']} '{level['title']}' -> '{name}'")
        if write:
            path = PACKS / f"{level['pack']}.json"
            _write(path, _replace_title(path.read_bytes().decode("utf-8"), level["id"], name))
    return differences


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--write", action="store_true", help="write the names into recipes and hand-built packs")
    mode.add_argument("--check", action="store_true", help="exit 1 unless recipes and packs already carry the names")
    args = parser.parse_args()

    names = plan()
    if args.check:
        differences = apply(names, write=False)
        for line in differences:
            print(f"level_names: out of date: {line}")
        print(f"level_names: {'ok' if not differences else 'stale'} ({len(names)} names)")
        return 0 if not differences else 1
    if args.write:
        for line in apply(names, write=True):
            print(f"level_names: {line}")
        print(f"level_names: wrote {len(names)} names; rebuild the generated packs from their recipes")
        return 0
    for level_id, name in names.items():
        print(f"{level_id:20} {name}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
