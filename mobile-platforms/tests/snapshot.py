"""The mod's prototype changes, one line each, compared with a recorded copy.

Reads two `--dump-data` prototype dumps, one with the mod and a baseline with
the base game alone, and writes what the mod adds or changes in the numbers a
player plays by:

- recipes: time, categories, ingredients, results, hidden or not, enabled
  from the start or not;
- technologies: the goal or trigger that unlocks them (a To the Core
  milestone's goal from its mod-data), prerequisites, what they unlock;
- items: stack size, fuel value, spoil time, what they place, hidden or not;
- buildings: energy source, crafting speed and categories, fixed recipe,
  inserter speeds, belt speed, inventory size, health.

A prototype is listed only when that line differs from the base game's (or
the base game has none); base prototypes the mod takes out show as "gone".

Any difference from --snapshot is printed as a diff and fails the check:
the numbers only change on purpose. After such a change, pass --update to
record the new lines; the diff in `git diff` is also the list of changed
recipes and technologies for the changelog.

Usage: python3 snapshot.py --dump mod.json --baseline base.json
         --snapshot prototypes.txt [--update]
"""
import argparse
import difflib
import json
import sys

parser = argparse.ArgumentParser()
parser.add_argument("--dump", required=True)
parser.add_argument("--baseline", required=True)
parser.add_argument("--snapshot", required=True)
parser.add_argument("--update", action="store_true")
options = parser.parse_args()

with open(options.dump, encoding="utf-8") as f:
    mod = json.load(f)
with open(options.baseline, encoding="utf-8") as f:
    base = json.load(f)


def number(value):
    if isinstance(value, float):
        return f"{value:.6g}"
    return str(value)


def amounts(entries):
    parts = []
    for entry in entries or []:
        if isinstance(entry, list):  # [name, amount], as in a tech unit
            parts.append(f"{entry[0]} {number(entry[1])}")
            continue
        if "amount" in entry:
            text = f"{entry['name']} {number(entry['amount'])}"
        else:
            text = f"{entry['name']} {number(entry.get('amount_min'))}-{number(entry.get('amount_max'))}"
        if entry.get("probability", 1) != 1:
            text += f" @{number(entry['probability'])}"
        for bound in ("temperature", "minimum_temperature", "maximum_temperature"):
            if bound in entry:
                text += f" {bound}={number(entry[bound])}"
        parts.append(text)
    return ", ".join(parts)


def recipe_line(recipe):
    fields = [
        f"time {number(recipe.get('energy_required', 0.5))}",
        "in " + "/".join(recipe.get("categories") or [recipe.get("category", "crafting")]),
        f"from {amounts(recipe.get('ingredients')) or 'nothing'}",
        f"makes {amounts(recipe.get('results')) or 'nothing'}",
    ]
    if recipe.get("enabled", True):
        fields.append("enabled")
    if recipe.get("hidden"):
        fields.append("hidden")
    elif recipe.get("hide_from_player_crafting"):
        fields.append("not hand-craftable")
    return fields


goals = mod.get("mod-data", {}).get("ttc-milestones", {}).get("data", {}).get("goals", {})


def goal_text(goal):
    kind = goal.get("kind")
    if kind == "floor":
        return f"reach floor {goal['floor']}"
    if kind == "kill":
        return f"kill {goal['count']}"
    if kind == "craft-all":
        return "craft " + ", ".join(f"{part['name']} {part['count']}" for part in goal["parts"])
    text = f"{kind} {goal.get('name', '')} {goal.get('count', 1)}".strip()
    return text + ", doubling each level" if goal.get("doubling") else text


def trigger_text(trigger):
    kind = trigger.get("type")
    if kind == "craft-item":
        item = trigger.get("item")
        return f"craft {item['name'] if isinstance(item, dict) else item} {trigger.get('count', 1)}"
    if kind == "craft-fluid":
        fluid = trigger.get("fluid")
        return f"craft fluid {fluid['name'] if isinstance(fluid, dict) else fluid} {number(trigger.get('amount', 0))}"
    if kind == "build-entity":
        entity = trigger.get("entity")
        return f"build {entity['name'] if isinstance(entity, dict) else entity}"
    if kind == "mine-entity":
        return f"mine {trigger.get('entity')}"
    return json.dumps(trigger.get("trigger_description") or kind)


def technology_line(name, technology):
    if technology.get("hidden"):
        return ["hidden"]
    if name in goals:
        # Milestones are chosen goals; the rest stay trigger technologies.
        unlock = ("trigger " if goals[name].get("steer") else "goal ") + goal_text(goals[name])
    elif technology.get("research_trigger"):
        unlock = "trigger " + trigger_text(technology["research_trigger"])
    else:
        unit = technology.get("unit") or {}
        unlock = f"costs {unit.get('count', unit.get('count_formula'))} x ({amounts(unit.get('ingredients'))})"
    unlocks = [effect.get("recipe") or effect["type"] for effect in technology.get("effects") or []]
    return [unlock, "after " + (", ".join(sorted(technology.get("prerequisites") or [])) or "nothing"),
            "unlocks " + (", ".join(unlocks) or "nothing")]


def item_line(item):
    fields = [f"stack {item.get('stack_size')}"]
    for key, label in (("fuel_value", "fuel"), ("spoil_ticks", "spoils in"), ("place_result", "places")):
        if item.get(key):
            fields.append(f"{label} {number(item[key])}")
    if item.get("hidden"):
        fields.append("hidden")
    return fields


ENTITY_FIELDS = (("crafting_speed", "speed"), ("fixed_recipe", "fixed"), ("rotation_speed", "turns"),
                 ("extension_speed", "reaches"), ("speed", "belt speed"), ("inventory_size", "slots"),
                 ("max_health", "health"))


def entity_line(entity):
    fields = []
    source = entity.get("energy_source")
    if source:
        fields.append(f"energy {source.get('type')} {entity.get('energy_usage') or entity.get('energy_per_movement') or ''}".rstrip())
    if entity.get("crafting_categories"):
        fields.append("crafts " + "/".join(sorted(entity["crafting_categories"])))
    for key, label in ENTITY_FIELDS:
        if key in entity:
            fields.append(f"{label} {number(entity[key])}")
    return fields


def project(dump):
    """{(type, name): [fields]} for every prototype the snapshot covers."""
    lines = {}
    for type_name, prototypes in dump.items():
        for name, prototype in prototypes.items():
            if not isinstance(prototype, dict):
                continue
            if type_name == "recipe":
                fields = recipe_line(prototype)
            elif type_name == "technology":
                fields = technology_line(name, prototype)
            elif "stack_size" in prototype:
                fields = item_line(prototype)
            else:
                fields = entity_line(prototype)
            if fields:
                lines[(type_name, name)] = fields
    return lines


before, after = project(base), project(mod)
# Technologies are all milestones now: compare them in full, base ones too.
lines = []
for key in sorted(set(before) | set(after)):
    if key not in after:
        lines.append(f"{key[0]} {key[1]}: gone")
    elif before.get(key) != after[key]:
        lines.append(f"{key[0]} {key[1]}: " + "; ".join(after[key]))
text = "".join(line + "\n" for line in lines)

try:
    with open(options.snapshot, encoding="utf-8") as f:
        recorded = f.read()
except FileNotFoundError:
    recorded = ""

if text == recorded:
    print(f"{len(lines)} prototype lines as recorded")
    sys.exit(0)
if options.update:
    with open(options.snapshot, "w", encoding="utf-8") as f:
        f.write(text)
    print(f"recorded {len(lines)} prototype lines in {options.snapshot}")
    sys.exit(0)
sys.stdout.writelines(difflib.unified_diff(recorded.splitlines(True), text.splitlines(True),
                                           "recorded", "now", n=0))
print("prototypes differ from the recorded snapshot; if that's intended, run with --update")
sys.exit(1)
