"""Rough estimate of the pollution made underground on the way to each floor.

Run through tests/pollution_estimate.sh, which hands it the prototype dump
(machines' emissions, energy and speed; recipes) and the mod's floor and bore
config (tests/progression_export.lua).

SCENARIO below is a guess at a playthrough, one phase a floor (from arriving
on floor N until the shaft to floor N+1 is through): the digging done for its
own sake (room, the walls' drops), with which bores and drill heads; the
shaft; what gets built; and where each raw material comes from when that
isn't enough (`sources`: a vein or wall to dig more of, or a recipe). The
rest comes from the game's own numbers:

- digging: each hit's machine time, so its emissions (and, for electric
  machines, the boilers' share of the power; a large bore's coolant);
- the drill heads those hits wear out, and everything crafted, expanded
  through the recipes down to what digging gives: each craft's machine time
  and emissions;
- more digging from `sources` until what's dug covers what's crafted (which
  takes more heads, and so on); if a source costs more than it gives, the
  phase doesn't balance and says so;
- the rock to get rid of (stone, gravel, sand, hardened stone, grinding's own
  gravel) ground down to dust, which winnows away on the surface.

Nothing but belts, poles, pipes, winnowers and the like can be built on the
surface, so all of it, boilers too, pollutes underground. Not counted: fuel
(burner machines' emissions are counted, not the coal they burn), anything
built on the surface, foul air let out on the surface.

For each floor it prints how many air vents (or air exchangers) would keep
the phase's pollution from building up past the haze level, counting what
comes up from the floors below.

Edit SCENARIO to try other playthroughs; --verbose lists every source and
what was dug and used.
"""

import argparse
import json
from collections import defaultdict

# The haze level, and what moves pollution out of a chunk at that level: an
# air vent passes 0.8% of its chunk's pollution up a second (at best, with
# clean air above); an air exchanger swaps 2% of the chunk's air a second
# (shared/air.lua) for compressed air piped down at INLET_TEMPERATURE (30-50
# near a base), taking out 2% of the difference.
HAZE_LEVEL = 75
VENT_SHARE = 0.008
INLET_TEMPERATURE = 40
# Chunks a dug-out tunnel touches: a 2-wide tunnel, winding a little.
CHUNKS_PER_TILE = 1.5 / 2 / 32

# Items no recipe is used for: what digging gives. Anything else is crafted.
RAW = {"ttc-clay", "stone", "coal", "wood", "water", "sulfur", "ttc-biomass", "ttc-sand",
       "ttc-iron-rich-rock", "ttc-copper-rich-rock", "ttc-oily-rock", "iron-ore", "copper-ore",
       "uranium-ore", "ttc-hardened-stone", "ttc-gravel"}
# Not dug, not worth counting.
FREE = {"water", "wood"}
# Rock waste ground down to dust (and the recipe for each step).
WASTE = {"stone": "ttc-grind-stone", "ttc-gravel": "ttc-grind-gravel", "ttc-sand": "ttc-grind-sand",
         "ttc-hardened-stone": "ttc-grind-hardened-stone"}


def dig(floor, tiles, bore, head, vein=None, pusher=None, width=2):
    """`tiles` of a floor's wall (or of a vein, by its name) dug by `bore`
    with `head` drill heads, pushed on by `pusher` (one push a step of
    `width` tiles)."""
    return {"kind": "dig", "floor": floor, "tiles": tiles, "bore": bore, "head": head, "vein": vein,
            "pusher": pusher, "width": width}


def shaft(to, head):
    """The core drill's shaft down to floor `to`, dug from the floor above."""
    return {"kind": "shaft", "to": to, "head": head}


def make(recipe):
    """A source: what digging doesn't cover is made by `recipe`."""
    return {"kind": "make", "recipe": recipe}


# Machines doing each recipe category; None: by hand (no pollution).
HAND_AND_STONE = {"crafting": None, "advanced-crafting": None, "smelting": "stone-furnace",
                  "ttc-grinding": "ttc-grinder"}
BURNER_FACTORY = dict(HAND_AND_STONE, **{"crafting": "assembling-machine-1",
                                         "advanced-crafting": "assembling-machine-1"})
ELECTRIC_FACTORY = dict(BURNER_FACTORY, **{
    "crafting": "assembling-machine-2", "advanced-crafting": "assembling-machine-2",
    "crafting-with-fluid": "assembling-machine-2", "smelting": "steel-furnace",
    "ttc-grinding": "ttc-electric-grinder", "chemistry": "chemical-plant", "oil-processing": "oil-refinery",
    "ttc-oil-separation": "ttc-oil-separator"})

# Which recipe makes an item, where more than one does (or the name differs).
RECIPES = {
    "iron-plate": "ttc-iron-plate-from-granules",
    "copper-plate": "ttc-copper-plate-from-granules",
    "ttc-iron-granules": "ttc-grind-iron-rich-rock",
    "ttc-copper-granules": "ttc-grind-copper-rich-rock",
    "ttc-oil-sand": "ttc-grind-oily-rock",
    "crude-oil": "ttc-separate-oil-sand",
    "petroleum-gas": "basic-oil-processing",
    "ttc-coolant": "ttc-coolant-from-petroleum",
    "ttc-dust": "ttc-grind-sand",
}
# From floor 3 on, plates come from the veins' ore.
ORE_PLATES = {"iron-plate": "iron-plate", "copper-plate": "copper-plate"}

CLAY_VEIN = dig(1, 0, "ttc-mk1-bore", "clay", vein="ttc-clay", pusher="ttc-burner-pusher")

# The playthrough. `floor`: where the crafting and rock grinding happens.
# `hours`: how long the phase takes (FLOORS.md: 5-10 hours to floor 5).
# `build`: what gets crafted besides drill heads and the shaft's fluid.
# `sources`: where more of a raw material comes from (tiles are added).
SCENARIO = [
    {
        "name": "floor 1, until the shaft to floor 2",
        "floor": 1, "hours": 1.0, "machines": HAND_AND_STONE, "grind_waste": False,
        "work": [
            dig(1, 300, "ttc-mk1-bore", "clay", pusher="ttc-burner-pusher"),
            shaft(2, "clay"),
        ],
        "build": {"ttc-mk1-bore": 3, "ttc-burner-pusher": 3, "stone-furnace": 6},
        "sources": {"ttc-clay": CLAY_VEIN},
    },
    {
        "name": "floor 2, until the shaft to floor 3",
        "floor": 2, "hours": 2.0, "machines": BURNER_FACTORY, "grind_waste": True,
        "work": [
            dig(2, 400, "ttc-mk1-bore", "clay", pusher="ttc-burner-pusher"),
            dig(2, 6, "ttc-mk1-bore", "clay", vein="coal", pusher="ttc-burner-pusher"),
            shaft(3, "clay"),
        ],
        "build": {"ttc-mk1-bore": 4, "ttc-burner-pusher": 4, "ttc-grinder": 20, "assembling-machine-1": 8,
                  "stone-furnace": 20, "transport-belt": 400, "burner-inserter": 60, "ttc-mobile-floor": 60,
                  "ttc-air-vent": 6, "submachine-gun": 1, "firearm-magazine": 100},
        # Floor 1 keeps the clay heads coming.
        "sources": {"ttc-clay": CLAY_VEIN,
                    "ttc-iron-rich-rock": dig(2, 0, "ttc-mk1-bore", "clay", pusher="ttc-burner-pusher")},
    },
    {
        "name": "floor 3, until the shaft to floor 4",
        "floor": 3, "hours": 3.0, "machines": ELECTRIC_FACTORY, "grind_waste": True, "recipes": ORE_PLATES,
        "work": [
            dig(3, 500, "ttc-mk2-bore", "iron", pusher="ttc-electric-pusher"),
            shaft(4, "iron"),
        ],
        "build": {"ttc-mk2-bore": 6, "ttc-electric-pusher": 6, "ttc-electric-grinder": 40,
                  "assembling-machine-2": 20, "steel-furnace": 30, "boiler": 10, "steam-engine": 20,
                  "transport-belt": 1000, "fast-inserter": 100, "gun-turret": 10, "firearm-magazine": 500,
                  "ttc-air-vent": 12, "ttc-air-exchanger": 4, "ttc-air-pump": 2},
        "sources": {"ttc-clay": CLAY_VEIN,
                    "iron-ore": dig(3, 0, "ttc-mk2-bore", "iron", vein="iron-ore", pusher="ttc-electric-pusher"),
                    "copper-ore": dig(3, 0, "ttc-mk2-bore", "iron", vein="copper-ore",
                                      pusher="ttc-electric-pusher"),
                    "coal": dig(3, 0, "ttc-mk2-bore", "iron", vein="coal", pusher="ttc-electric-pusher")},
    },
    {
        "name": "floor 4, until the shaft to floor 5",
        "floor": 4, "hours": 3.0, "machines": ELECTRIC_FACTORY, "grind_waste": True, "recipes": ORE_PLATES,
        "work": [
            # Electric bores with steel heads: reinforced heads (plastic and
            # sulfur) and the large bore's coolant (petroleum) each cost more
            # oil than floor 4's walls give back.
            dig(4, 300, "ttc-mk2-bore", "iron", pusher="ttc-electric-pusher"),
            shaft(5, "reinforced"),
        ],
        "build": {"ttc-oil-separator": 20, "oil-refinery": 6, "chemical-plant": 20,
                  "assembling-machine-2": 30, "ttc-electric-grinder": 60, "boiler": 20, "steam-engine": 40,
                  "piercing-rounds-magazine": 500, "poison-capsule": 50, "slowdown-capsule": 50,
                  "ttc-air-vent": 20, "ttc-air-exchanger": 10, "ttc-air-pump": 2},
        # Floor 3's veins keep the iron, copper and coal coming.
        "sources": {"ttc-clay": CLAY_VEIN,
                    "iron-ore": dig(3, 0, "ttc-mk2-bore", "iron", vein="iron-ore", pusher="ttc-electric-pusher"),
                    "copper-ore": dig(3, 0, "ttc-mk2-bore", "iron", vein="copper-ore",
                                      pusher="ttc-electric-pusher"),
                    "coal": dig(3, 0, "ttc-mk2-bore", "iron", vein="coal", pusher="ttc-electric-pusher"),
                    "ttc-oily-rock": dig(4, 0, "ttc-mk2-bore", "iron", pusher="ttc-electric-pusher"),
                    "sulfur": make("sulfur")},
    },
]


def power_kw(text):
    units = {"W": 1e-3, "kW": 1, "MW": 1e3, "GW": 1e6}
    for unit in ("GW", "MW", "kW", "W"):
        if text.endswith(unit):
            return float(text[: -len(unit)]) * units[unit]
    raise ValueError(text)


def expected(product):
    amount = product.get("amount")
    if amount is None:
        amount = (product.get("amount_min", 0) + product.get("amount_max", 0)) / 2
    return amount * product.get("probability", 1) * product.get("independent_probability", 1)


def drop_rates(drops):
    return {d["name"]: d["chance"] * (d["minimum"] + d["maximum"]) / 2 for d in drops}


class Data:
    def __init__(self, dump, config):
        self.raw = dump
        self.layers = config["layers"]
        self.tiers = config["bore"]["tiers"]
        self.heads = config["bore"]["heads"]
        self.weak_factor = config["bore"]["weak_factor"]
        self.air = config["air"]
        self.recipes = dump["recipe"]
        self.producers = defaultdict(list)
        for name, recipe in self.recipes.items():
            if recipe.get("hidden") or "barrel" in name or "recycling" in name:
                continue
            for result in recipe.get("results", []):
                self.producers[result["name"]].append(name)
        boiler = self.entity("boiler")
        self.boiler_per_kj = boiler["energy_source"]["emissions_per_minute"]["pollution"] / 60 / power_kw(
            boiler["energy_consumption"])

    def entity(self, name):
        for kind in ("furnace", "assembling-machine", "boiler"):
            if name in self.raw.get(kind, {}):
                return self.raw[kind][name]
        raise KeyError("no machine " + name)

    def layer(self, floor):
        return self.layers[floor - 1]

    def pollution_per_second(self, machine):
        """A working machine's own pollution a second, and its power's (if
        electric: the boilers')."""
        entity = self.entity(machine)
        source = entity["energy_source"]
        own = source.get("emissions_per_minute", {}).get("pollution", 0) / 60
        power = 0
        if source["type"] == "electric":
            power = power_kw(entity["energy_usage"]) * self.boiler_per_kj
        return own, power

    def recipe_for(self, item, overrides):
        if item in overrides:
            return overrides[item]
        if item in RECIPES:
            return RECIPES[item]
        if item in self.recipes and item in self.producers[item]:
            return item
        found = self.producers.get(item, [])
        if len(found) != 1:
            raise KeyError(f"no single recipe for {item}: {found}")
        return found[0]

    def dig_rock(self, work):
        """Hits a tile and drops a hit for a dig."""
        layer = self.layer(work["floor"])
        if work["vein"]:
            vein = next(v for v in layer["veins"] if v["name"] == work["vein"])
            return layer["hits_per_tile"] * vein["hardness"], drop_rates(vein["drops"])
        return layer["hits_per_tile"], drop_rates(layer["drops"])


class Phase:
    def __init__(self, data, spec, extra):
        self.data = data
        self.spec = spec
        self.floor = spec["floor"]
        self.overrides = spec.get("recipes", {})
        self.extra = extra                  # source item -> tiles dug or amount made
        self.pollution = defaultdict(float)  # (floor, source) -> pollution
        self.dug = defaultdict(float)       # items dug up
        self.byproduct = defaultdict(float)  # rock waste from crafting
        self.needed = defaultdict(float)    # raw items the crafting took
        self.made = defaultdict(float)      # raw items made by a recipe instead
        self.tiles = defaultdict(float)     # tiles dug, by floor
        self.to_craft = defaultdict(float)

    def machine_time(self, floor, source, machine, seconds):
        own, power = self.data.pollution_per_second(machine)
        self.pollution[(floor, f"{source} ({machine})")] += own * seconds
        if power:
            self.pollution[(floor, "power for " + source)] += power * seconds
        return seconds

    def hits(self, floor, machine, head_name, hits, drops, source):
        head = self.data.heads[head_name]
        factor = self.data.weak_factor if head.get("weak_from") and floor >= head["weak_from"] else 1
        speed = self.data.entity(machine)["crafting_speed"]
        seconds = self.machine_time(floor, source, machine, hits * head["hit_time"] / speed / factor)
        self.to_craft[head["item"]] += hits / (head["durability"] * factor)
        coolant = self.data.tiers.get(machine, {}).get("coolant")
        if coolant:
            self.to_craft["ttc-coolant"] += coolant * seconds
        for item, rate in drops.items():
            self.dug[item] += rate * hits

    def dig(self, work, tiles):
        if tiles <= 0:
            return
        hits_per_tile, drops = self.data.dig_rock(work)
        source = "digging " + (work["vein"] + " veins" if work["vein"] else "walls")
        self.hits(work["floor"], work["bore"], work["head"], tiles * hits_per_tile, drops, source)
        self.tiles[work["floor"]] += tiles
        if work["pusher"]:
            entity = self.data.entity(work["pusher"])
            push = self.data.recipes.get(entity.get("fixed_recipe"), {})
            seconds = push.get("energy_required", 1) / entity.get("crafting_speed", 1)
            self.machine_time(work["floor"], "pushing", work["pusher"], tiles / work["width"] * seconds)

    def run(self):
        for work in self.spec["work"]:
            if work["kind"] == "dig":
                self.dig(work, work["tiles"])
            else:
                layer = self.data.layer(work["to"])
                self.hits(work["to"] - 1, "ttc-core-drill", work["head"], layer["shaft"]["hits"],
                          drop_rates(layer["shaft"]["drops"]), "the shaft")
                fluid = layer["shaft"].get("fluid")
                if fluid:
                    self.to_craft[fluid["name"]] += fluid["per_hit"] * layer["shaft"]["hits"]
        for item, amount in self.extra.items():
            source = self.spec["sources"][item]
            if source["kind"] == "dig":
                self.dig(source, amount)
        for item, count in self.spec.get("build", {}).items():
            self.to_craft[item] += count
        self.craft_all()
        if self.spec["grind_waste"]:
            self.grind_waste()

    def craft_all(self):
        # Crafting is linear: expand each demand down to raw items in any order.
        pending = dict(self.to_craft)
        make = {item: amount for item, amount in self.extra.items()
                if self.spec["sources"][item]["kind"] == "make"}
        while pending:
            item, count = pending.popitem()
            if count <= 0:
                continue
            if item == self.data.air["fluid"]:
                # Foul compressed air (capsules): at least capsule_temperature,
                # so at least that much pollution taken out of the air.
                self.pollution[(self.floor, "foul air used up in crafting")] -= (
                    count * self.data.air["capsule_temperature"] / self.data.air["chunk_air"])
                continue
            if item in RAW:
                made = min(count, make.get(item, 0))
                if made:
                    make[item] -= made
                    self.made[item] += made
                    pending_made = self.craft(item, made, self.spec["sources"][item]["recipe"])
                    for name, amount in pending_made.items():
                        pending[name] = pending.get(name, 0) + amount
                self.needed[item] += count - made
                continue
            for name, amount in self.craft(item, count, self.data.recipe_for(item, self.overrides)).items():
                pending[name] = pending.get(name, 0) + amount

    def craft(self, item, count, name):
        recipe = self.data.recipes[name]
        made = sum(expected(r) for r in recipe["results"] if r["name"] == item)
        if not made:
            raise KeyError(f"{name} makes no {item}: add it to RECIPES")
        runs = count / made
        self.craft_time(name, recipe, runs, "crafting")
        for result in recipe["results"]:
            if result["name"] != item and result["name"] in WASTE:
                self.byproduct[result["name"]] += expected(result) * runs
        return {i["name"]: i["amount"] * runs for i in recipe.get("ingredients", [])}

    def craft_time(self, name, recipe, runs, source):
        category = (recipe.get("categories") or [recipe.get("category", "crafting")])[0]
        machine = self.spec["machines"].get(category, "missing")
        if machine == "missing":
            raise KeyError(f"no machine for {category} ({name}) in {self.spec['name']}")
        if machine is not None:
            speed = self.data.entity(machine)["crafting_speed"]
            self.machine_time(self.floor, source, machine, runs * recipe.get("energy_required", 0.5) / speed)

    def available(self, item):
        have = self.dug.get(item, 0) + self.byproduct.get(item, 0)
        # Gravel and sand also come from grinding the waste rock down.
        if self.spec["grind_waste"] and item in ("ttc-gravel", "ttc-sand"):
            gravel = self.dug.get("ttc-gravel", 0) + self.byproduct.get("ttc-gravel", 0) + (
                self.dug.get("stone", 0) - self.needed.get("stone", 0)) * 2 / 3 + self.dug.get(
                "ttc-hardened-stone", 0)
            have = gravel if item == "ttc-gravel" else have + max(0, gravel) * 2 / 3
        return have

    def shortfalls(self):
        return {item: self.needed[item] - self.available(item) for item in self.needed
                if item not in FREE and self.needed[item] > self.available(item) + 0.5}

    def grind_waste(self):
        # Stone, hardened stone, gravel and sand ground down step by step.
        waste = {item: self.dug.get(item, 0) + self.byproduct.get(item, 0) - self.needed.get(item, 0)
                 for item in WASTE}
        for item in ("ttc-hardened-stone", "stone", "ttc-gravel", "ttc-sand"):
            if waste[item] <= 0:
                continue  # what's short was ground from the rock before it
            recipe = self.data.recipes[WASTE[item]]
            runs = waste[item] / recipe["ingredients"][0]["amount"]
            self.craft_time(WASTE[item], recipe, runs, "grinding waste rock")
            for result in recipe["results"]:
                if result["name"] in WASTE:
                    waste[result["name"]] += expected(result) * runs

    def total(self, floor=None):
        return sum(v for (f, _), v in self.pollution.items() if floor is None or f == floor)


def balanced_phase(data, spec, rounds=100):
    """Runs a phase, digging (or making) more from its sources until what's
    dug covers what's needed. Returns the phase and whatever it couldn't
    balance (a source that costs more than it gives)."""
    extra = defaultdict(float)
    previous = {}
    for _ in range(rounds):
        phase = Phase(data, spec, extra)
        phase.run()
        short = {item: amount for item, amount in phase.shortfalls().items() if item in spec.get("sources", {})}
        if not short:
            return phase, {}
        for item, amount in short.items():
            source = spec["sources"][item]
            if source["kind"] == "dig":
                hits, drops = data.dig_rock(source)
                extra[item] += amount / (hits * drops[item])
            else:
                extra[item] += amount
        # A source that gives less than its own digging takes never catches up.
        if previous and all(short.get(item, 0) >= previous.get(item, 0) * 0.999 for item in short):
            return phase, short
        previous = short
    return phase, short


def exchanger_rate(data):
    """Pollution an air exchanger takes a second from a chunk at the haze
    level, fed compressed air at INLET_TEMPERATURE."""
    return data.air["flow"] / data.air["chunk_air"] * (HAZE_LEVEL - INLET_TEMPERATURE)


def report(data, phases, verbose):
    print("Pollution made underground, by phase (SCENARIO in tests/pollution_estimate.py)\n")
    cumulative = 0
    dug_tiles = defaultdict(float)
    for index, (phase, unbalanced) in enumerate(phases, 1):
        total = phase.total()
        cumulative += total
        minutes = phase.spec["hours"] * 60
        for floor, tiles in phase.tiles.items():
            dug_tiles[floor] += tiles
        print(f"{index}. {phase.spec['name']} ({phase.spec['hours']:g} h)")
        print(f"   {total:,.0f} pollution ({total / minutes:,.0f} a minute); {cumulative:,.0f} so far")
        by_source = defaultdict(float)
        for (floor, source), amount in phase.pollution.items():
            by_source[f"floor {floor}: {source}" if verbose else source.split(" (")[0]] += amount
        for source, amount in sorted(by_source.items(), key=lambda kv: -abs(kv[1])):
            if abs(amount) >= total * 0.02 or verbose:
                print(f"     {amount:>10,.0f}  {100 * amount / total:4.0f}%  {source}")
        dug = ", ".join(f"floor {f} {t:,.0f}" for f, t in sorted(phase.tiles.items()))
        extra = ", ".join(f"{item} {amount:,.0f} {'tiles' if phase.spec['sources'][item]['kind'] == 'dig' else 'made'}"
                          for item, amount in phase.extra.items())
        print(f"   tiles dug: {dug}" + (f" (of which for more {extra})" if extra else ""))
        # Each floor's vents carry its own pollution and everything from below.
        print(f"   to hold it under {HAZE_LEVEL}, by floor (each carries what comes up from below):")
        carried = 0
        for floor in range(max(f for (f, _) in phase.pollution), 0, -1):
            made = phase.total(floor)
            carried += made
            rate = carried / minutes / 60
            chunks = max(1, dug_tiles[floor] * CHUNKS_PER_TILE)
            print(f"     floor {floor}: {made:>8,.0f} made ({made / chunks:>5,.0f} a dug chunk if it all stays,"
                  f" ~{chunks:.0f} chunks); ~{rate / (VENT_SHARE * HAZE_LEVEL):.0f} air vents"
                  f" or ~{rate / exchanger_rate(data):.1f} air exchangers")
        if unbalanced:
            print("   DOESN'T BALANCE: these sources take more than they give:")
            for item, amount in sorted(unbalanced.items()):
                print(f"     {item}: still {amount:,.0f} short")
        short = {item: amount for item, amount in phase.shortfalls().items() if item not in unbalanced}
        if short:
            print("   brought from earlier phases (no source given):")
            for item, amount in sorted(short.items()):
                print(f"     {item}: {amount:,.0f}")
        if verbose:
            print("   dug:", ", ".join(f"{k} {v:,.0f}" for k, v in sorted(phase.dug.items())))
            print("   used:", ", ".join(f"{k} {v:,.0f}" for k, v in sorted(phase.needed.items())))
            if phase.made:
                print("   made:", ", ".join(f"{k} {v:,.0f}" for k, v in sorted(phase.made.items())))
        print()
    print(f"{cumulative:,.0f} pollution in all, none of it absorbed underground.")
    print(f"Vents and exchangers: with clean air above and the chunk at {HAZE_LEVEL} (the haze), a vent moves"
          f" {VENT_SHARE * HAZE_LEVEL * 60:g} a minute; an exchanger fed air at {INLET_TEMPERATURE} °C"
          f" {exchanger_rate(data) * 60:g}.")


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("--dump", required=True)
    parser.add_argument("--config", required=True)
    parser.add_argument("--verbose", action="store_true")
    args = parser.parse_args()
    with open(args.dump) as f:
        dump = json.load(f)
    with open(args.config) as f:
        config = json.load(f)
    data = Data(dump, config)
    report(data, [balanced_phase(data, spec) for spec in SCENARIO], args.verbose)


if __name__ == "__main__":
    main()
