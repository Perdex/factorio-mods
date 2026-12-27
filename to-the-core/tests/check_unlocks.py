"""Checks that no recipe unlocks before its ingredients can be had.

Simulates progression floor by floor (the starting surface is floor 0) from a
`--dump-data` prototype dump and the mod's config (tests/progression_export.lua):

- What can be had: the crash site kit, wood, stone and coal from the
  surface's trees and rocks, water once an offshore pump can be built, each
  reached floor's wall and vein drops (a hot floor only with a coolant bore
  and its coolant), the drops of the shaft dug from it, vein resources such
  as crude oil once something can mine them, and the products of every
  enabled recipe whose ingredients can be had and that something can craft.
- When technologies unlock: on reaching a floor, a discovery (the item dug
  up, from its floor's walls or the shaft dug into it), halfway down a shaft, or the game's own craft, build and
  mine triggers. Technologies that still cost science never unlock, and are
  reported: by the deepest floor, every technology shown is to be had.

A recipe unlocked on a floor where its ingredients can't all be had yet is
reported, with the floor where the missing ones turn up (if any). So is a
technology that shows as available (its prerequisites done) on a floor before
its trigger can fire. Trunk technologies are exempt: reaching the next floor
is what a player works on, and that one is meant to show.

A milestone technology whose goal (an item to produce or build, a fluid) only
comes from recipes that technologies unlock is reported unless one of those
technologies is among its prerequisites, direct or not.

Usage: python3 check_unlocks.py --dump data-raw-dump.json --config config.json
Exits 1 if anything is reported.
"""
import argparse
import json
import sys

parser = argparse.ArgumentParser()
parser.add_argument("--dump", required=True)
parser.add_argument("--config", required=True)
options = parser.parse_args()

with open(options.dump, encoding="utf-8") as f:
    raw = json.load(f)
with open(options.config, encoding="utf-8") as f:
    config = json.load(f)
layers = config["layers"]

# What the game hands out at the start, and what the surface itself offers
# (fish in its lakes, too).
START = {"ttc-core-drill", "ttc-wooden-drill-head", "coal", "wood", "stone", "raw-fish"}
# Dig recipes only list their drops for the output slots; drops are modelled
# from the floors instead.
SKIPPED_CATEGORIES = {"ttc-dig", "ttc-shaft"}
# Unlocked early on purpose: something to want before it can be made.
# The splitter shows up on floor 2, its circuits wait for floor 3's copper;
# so does the fast splitter, with red belts after 500 yellow ones.
# The rocket silo stands waiting for every floor's segment: the silo's parts
# come in any order.
EARLY_ON_PURPOSE = {"splitter", "fast-splitter", "ttc-rocket"}
# The silo's sections and the rocket silo aren't built: the script puts each
# story's up once the stake is down and its shaft broken through.
SCRIPTED_CRAFTERS = {"ttc-silo", "ttc-rocket"}


def names(entries):
    return [entry["name"] for entry in entries or []]


def item_name(value):
    return value["name"] if isinstance(value, dict) else value


recipes = {name: r for name, r in raw["recipe"].items() if not r.get("hidden") and not r.get("parameter")}


def recipe_categories(recipe):
    return recipe.get("categories") or [recipe.get("category", "crafting")]


# Which crafting categories each item's entity brings (machines, the player).
crafter_types = ["assembling-machine", "furnace", "rocket-silo"]
category_items = {}
for type_name in crafter_types:
    for name, entity in raw.get(type_name, {}).items():
        for category in entity.get("crafting_categories", []):
            category_items.setdefault(category, set()).add(name)
item_places = {}
for type_name, prototypes in raw.items():
    for name, prototype in prototypes.items():
        if isinstance(prototype, dict) and prototype.get("place_result"):
            item_places.setdefault(prototype["place_result"], set()).add(name)
hand_categories = set(raw["character"]["character"].get("crafting_categories", ["crafting"]))

# Milestone technologies (prototypes/milestones.lua) cost a "milestone" no lab
# makes; the script researches them once their goal is met (and they're
# chosen). Read back as the triggers they stand for.
GOAL_TRIGGERS = {
    "craft": lambda goal: {"type": "craft-item", "item": goal["name"]},
    "fluid": lambda goal: {"type": "craft-fluid", "fluid": goal["name"]},
    "build": lambda goal: {"type": "build-entity", "entity": goal["name"]},
    # Enemies are about from the start: met once its prerequisites (the
    # turret to kill them with) are done.
    "kill": lambda goal: {"type": "kill"},
    "craft-all": lambda goal: {"type": "craft-all", "items": [part["name"] for part in goal["parts"]]},
}
milestone_goals = raw.get("mod-data", {}).get("ttc-milestones", {}).get("data", {}).get("goals", {})
for name, goal in milestone_goals.items():
    technology = raw["technology"].get(name)
    if technology and goal["kind"] in GOAL_TRIGGERS:
        technology.pop("unit", None)
        technology["research_trigger"] = GOAL_TRIGGERS[goal["kind"]](goal)

# Scripted technologies: what fires them.
scripted = {}
for index, layer in enumerate(layers, 1):
    for technology in layer.get("reached_unlocks", []):
        scripted[technology] = ("floor", index)
    for unlock in layer.get("unlocks", []):
        scripted[unlock["technology"]] = ("dug", index, unlock["item"])
    for unlock in layer.get("shaft", {}).get("unlocks", []):
        scripted[unlock["technology"]] = ("floor", index - 1)
for technology, trigger in config["triggers"].items():
    if "floor" in trigger:
        scripted[technology] = ("tree-floor", trigger["floor"])
    elif "discover" in trigger:
        scripted[technology] = ("discover", trigger["discover"])
    elif "scripted" in trigger:
        # The rocket silo: every level fitted out, so once its prerequisites
        # (each level's fit-out) are done, given a silo.
        scripted[technology] = ("silo-opened",)
# Silo shaft lining: once a story of the silo is broken through, by hole drills.
scripted[config["silo"]["lining"]] = ("silo-opened",)


def floor_drops(floor):
    """Items dug from a floor's walls and veins, and resources in its veins."""
    layer = layers[floor - 1]
    items = set(names(layer.get("drops")))
    resources = set()
    for vein in layer.get("veins", []):
        items |= set(names(vein.get("drops")))
        if vein.get("resource"):
            resources.add(vein["resource"]["name"])
    return items, resources


have = set(START)  # items and fluids that can be had
enabled = {name for name, r in recipes.items() if r.get("enabled", True) is not False}
researched = set()
first_floor = {name: 0 for name in have}  # where each thing can first be had
unlocked_on = {}  # recipe -> (floor, technology)
too_early = {}  # recipe -> (floor, technology, missing ingredients)


def craftable(recipe):
    categories = recipe_categories(recipe)
    if any(c in SKIPPED_CATEGORIES for c in categories):
        return False
    if any(c in SCRIPTED_CRAFTERS for c in categories) and config["silo"]["stake"] not in have:
        return False
    if not any(c in hand_categories or c in SCRIPTED_CRAFTERS or any(i in have for e in category_items.get(c, ()) for i in item_places.get(e, ()))
               for c in categories):
        return False
    return all(name in have for name in names(recipe.get("ingredients")))


def can_place(entity):
    return any(item in have for item in item_places.get(entity, ()))


def produced(item, dug):
    """Produced, as the milestones count it: crafted, or dug up by bores (on
    any floor reached by then)."""
    return item in dug or item in have or any(item in names(recipes[r].get("results")) for r in enabled if r in recipes
                                              and craftable(recipes[r]))


def trigger_fires(name, technology, floor, dug):
    if name in scripted:
        kind = scripted[name]
        if kind[0] == "floor":
            return floor >= kind[1]
        if kind[0] == "tree-floor":
            return floor >= kind[1] and all(p in researched for p in technology.get("prerequisites", []))
        if kind[0] == "silo-opened":
            return (all(p in researched for p in technology.get("prerequisites", []))
                    and config["silo"]["stake"] in have and can_place("ttc-hole-drill"))
        if kind[0] == "dug":
            # Found wherever it's dug up first: a floor's walls, or the shaft
            # dug into it from the floor above (the game counts both).
            return kind[2] in dug
        return kind[1] in dug
    trigger = technology.get("research_trigger")
    if not trigger or technology.get("unit"):
        return False
    if not all(p in researched for p in technology.get("prerequisites", [])):
        return False
    kind = trigger.get("type")
    if kind == "craft-item":
        return produced(item_name(trigger["item"]), dug)
    if kind == "craft-all":
        return all(produced(item, dug) for item in trigger["items"])
    if kind == "craft-fluid":
        fluid = item_name(trigger["fluid"])
        return any(fluid in names(recipes[r].get("results")) for r in enabled if r in recipes
                   and craftable(recipes[r]))
    if kind == "build-entity":
        return can_place(item_name(trigger["entity"]))
    if kind == "kill":
        return True
    if kind == "mine-entity":
        entities = trigger.get("entities") or [trigger.get("entity")]
        return any(item_name(entity) in mined for entity in entities)
    return False


technologies = {name: t for name, t in raw["technology"].items()
                if not t.get("hidden") and t.get("enabled", True) is not False}
trunk = {name for layer in layers for name in layer.get("reached_unlocks", [])} | {"ttc-reach-floor-6"}
available_on = {}  # technology -> the floor its prerequisites were first done
researched_on = {}
mined = set()
for floor in range(0, len(layers) + 1):
    dug, resources = set(), set()
    if floor >= 1:
        layer = layers[floor - 1]
        if not layer.get("needs_coolant") or ("ttc-mk3-bore" in have and "ttc-coolant" in have):
            dug, resources = floor_drops(floor)
    if floor < len(layers):
        dug |= set(names(layers[floor]["shaft"].get("drops")))
    changed = True
    while changed:
        changed = False
        new = set(dug)
        if "offshore-pump" in have:
            new.add("water")
        # Vein resources (crude oil, gas fissures), once a drill that mines
        # their category can be built.
        for resource in resources:
            prototype = raw["resource"].get(resource, {})
            category = prototype.get("category", "basic-solid")
            if any(category in drill.get("resource_categories", []) and can_place(drill_name)
                   for drill_name, drill in raw.get("mining-drill", {}).items()):
                new |= set(names(prototype.get("minable", {}).get("results")))
                mined.add(resource)
        # Steam from water, in a boiler or a heat exchanger.
        if "water" in have and (can_place("boiler") or can_place("heat-exchanger")):
            new.add("steam")
        # What fuel leaves once burnt (spent fuel cells), once a reactor
        # burns it.
        if can_place("nuclear-reactor"):
            for item in list(have):
                burnt = raw.get("item", {}).get(item, {}).get("burnt_result")
                if burnt:
                    new.add(burnt)
        for name in enabled:
            recipe = recipes.get(name)
            if recipe and craftable(recipe):
                new |= set(names(recipe.get("results")))
        for thing in new - have:
            have.add(thing)
            first_floor[thing] = floor
            changed = True
        for name, technology in technologies.items():
            if name not in researched and trigger_fires(name, technology, floor, dug):
                researched.add(name)
                researched_on[name] = floor
                changed = True
                for effect in technology.get("effects", []):
                    if effect.get("type") == "unlock-recipe" and effect["recipe"] not in enabled:
                        enabled.add(effect["recipe"])
                        unlocked_on[effect["recipe"]] = (floor, name)
    for name, technology in technologies.items():
        if name not in available_on and all(p in researched for p in technology.get("prerequisites", [])):
            available_on[name] = floor
    # Check what this floor unlocked against everything it can provide.
    for recipe_name, (unlock_floor, technology) in unlocked_on.items():
        if unlock_floor != floor or recipe_name not in recipes or recipe_name in EARLY_ON_PURPOSE:
            continue
        missing = [n for n in names(recipes[recipe_name].get("ingredients")) if n not in have]
        if missing:
            too_early[recipe_name] = (floor, technology, missing)

problems = []
for recipe_name, (floor, technology, missing) in sorted(too_early.items()):
    later = ", ".join(f"{n} (floor {first_floor[n]})" if n in first_floor else f"{n} (never)" for n in missing)
    problems.append(f"{recipe_name}: unlocked by {technology} on floor {floor}, before {later}")

for name, floor in sorted(available_on.items()):
    if name in trunk or name == "ttc-reach-floor-1" or researched_on.get(name) == floor:
        continue
    fires = f"floor {researched_on[name]}" if name in researched_on else "never"
    problems.append(f"{name}: shows as available on floor {floor}, can only be researched on {fires}")

# A milestone's target comes with its prerequisites: if only technologies
# unlock what makes (or places) it, one of them is a prerequisite, direct or
# not. Otherwise the goal shows before it can be worked on (the simulation
# above only catches that when the two land on different floors).
def ancestors(name):
    seen, stack = set(), list(technologies.get(name, {}).get("prerequisites", []))
    while stack:
        prerequisite = stack.pop()
        if prerequisite not in seen:
            seen.add(prerequisite)
            stack.extend(raw["technology"].get(prerequisite, {}).get("prerequisites", []))
    return seen


# Had without any technology: the start, what's dug up or mined, what the
# recipes enabled from the start make, water and steam.
untaught = set(START) | {"water", "steam"}
for floor in range(1, len(layers) + 1):
    items, resources = floor_drops(floor)
    untaught |= items | set(names(layers[floor - 1]["shaft"].get("drops")))
    for resource in resources:
        untaught |= set(names(raw["resource"].get(resource, {}).get("minable", {}).get("results")))
for name, recipe in recipes.items():
    if recipe.get("enabled", True) is not False:
        untaught |= set(names(recipe.get("results")))
teachers = {}  # item or fluid -> technologies unlocking a recipe that makes it
for name, technology in technologies.items():
    for effect in technology.get("effects", []):
        if effect.get("type") == "unlock-recipe" and effect["recipe"] in recipes:
            for result in names(recipes[effect["recipe"]].get("results")):
                teachers.setdefault(result, set()).add(name)

for name, goal in sorted(milestone_goals.items()):
    if name not in technologies or goal["kind"] not in ("craft", "fluid", "build"):
        continue
    targets = sorted(item_places.get(goal["name"], ())) if goal["kind"] == "build" else [goal["name"]]
    if any(target in untaught for target in targets):
        continue
    taught_by = set().union(*(teachers.get(target, set()) for target in targets))
    if taught_by and not taught_by & ancestors(name):
        problems.append(f"{name}: its goal {goal['name']} comes with {', '.join(sorted(taught_by))}, "
                        "not a prerequisite")

# The whole tree unlocks by the deepest floor.
for name in sorted(set(technologies) - researched):
    problems.append(f"{name}: never researched")

for line in problems:
    print(line)
print(f"{len(researched)} technologies reachable, {len(problems)} unlock order problems")
sys.exit(1 if problems else 0)
