"""How long each floor takes, with a reference mining operation.

Run through tests/drilling_time.sh, which hands it the prototype dump
(machines, recipes) and the mod's floor, bore, silo and hole drill config
(tests/progression_export.lua).

One stage a floor: from arriving on floor N until the shaft to floor N+1 is
through; on floor 6, until the rocket silo stands and its rocket is made.
Each stage keeps every bore of the stages before it digging (but those
taken down after their `until` stage: floors 1 and 2's walls after floor 2)
and adds its own (STAGES), so the operation grows floor by floor; all of
them dig with the stage's drill heads, the best by then. SUPPORT bores are
sized by the script: most, never fewer than the stage before had, dig what
the whole operation uses up as it goes (fuel, the heads' iron, coolant's
oil), so the reference bores' digging all goes to the stage's needs; the
clay drills (floor 1's clay veins), sized afresh each stage, are as many as
keep clay from holding it up, and dig only as long as it's needed. What a
stage has left at its end (of rock, WASTE, only stone, and what of it the
next stage uses isn't ground away) carries over to the next.

Every bore digs all the time at its full rate: its drops a second, less
what the operation uses up as it goes (drill heads, fuel or power, a large
bore's coolant), expanded through the recipes down to what digging gives,
are the net rates. A stage's time is the longest of:

- the core drill digging the shaft down (with the stage's shaft heads);
- for each dug material, what the stage needs of it once over its net rate:
  the shaft's heads, fluid and the drill's fuel; the stage's own new bores
  and their pushers (against what the whole stage digs, though the first
  are built before the rest dig: a little short); on floor 6 the silo
  (every story's stages and the rocket, the holes through floors S-5 and the
  round shaft dug out on floors 1-6);
- on floor 6, the silo's own digging: its holes, one platform of HOLE_DRILLS
  hole drills going down the stories, and each floor's shaft, dug by that
  floor's bores.

A material the operation uses faster than it digs never catches up: the
stage doesn't balance and says so.

"In play" estimates real play time (BUILD_MINUTES, MODULED_WEIGHT,
BORE_UPKEEP, MIN_PLAY_FACTOR): the player builds the stage's new processing
buildings and bores, in time growing with the square root of their number
(builds run in parallel; with modules they count twice), in the share of
their time the bores leave; at least a multiple of the stage's own time.
The buildings (by FACTORIES, per recipe category, working DUTY_CYCLE of the
time) do all the stage's production over its play time: what the bores use
up in the stage's own time of digging (spread over the play time, the bores
digging slower), its one-off needs, and grinding spare stone to dust and
winnowing it away (from floor 2). Fewer buildings for a longer stage, which
takes less time to build: the two are settled together over
PLAY_ITERATIONS rounds. They stay from stage to stage. Each stage also says
how many whole veins its bores dig out, by floor (a vein's average size
from its radius range).

Fuel is counted in MJ (coal 4, biomass 1); electricity as the coal its
boilers burn. Not counted: crafting (assumes enough factories, and their
energy), walking, building, fighting; rock
waste (always more than enough), except as the stone behind sand, gravel
and dust once grinders come (floor 2). Shafts' drops count only for the
stage on the floor they reach (the shaft into floor 1's clay and sand).

Oil: advanced oil processing's crude is shared over all its products by
amount (JOINT); from floor 5, petroleum comes from it and bore coolant from
lubricant (LATER_RECIPES). Rare earths come from floor 5's veins, dug as
needed (the silo's processing units and electric engines).

Every material is used from what earlier stages left as well as what's dug:
support bores grow only when that would run out within the stage, or hold
it up (they never shrink: bores keep digging, for the floors after). So
coolant's dust takes stone from what's piled up (the shafts' and the silo
holes', hardened stone as its gravel's worth) before bores dig more for it,
and all the stone that's left is ground away. From floor
3, rich rock is ground and smelted too, as the ore its plates save, its
gravel joining the stone. Shaft clearing on a floor with bores on its walls
is part of their digging (only time). The processing buildings a stage
builds are made in it (settle, a few rounds).

Each stage also says what its buildings are for (drill heads, coolant, the
shaft, the silo's parts and digging, getting rid of rock), and the same for
its oily rock and what holds it up.

Edit STAGES and SUPPORT to try other operations; --verbose lists every
material's rate and need.
"""

import argparse
import json
import math
import os
import sys
from collections import defaultdict

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from pollution_estimate import (BURNER_FACTORY, ELECTRIC_FACTORY, HAND_AND_STONE, RECIPES, Data,  # noqa: E402
                                 power_kw)

MK1, MK2, MK3 = "ttc-mk1-bore", "ttc-mk2-bore", "ttc-mk3-bore"
PUSHER = {MK1: "ttc-burner-pusher", MK2: "ttc-electric-pusher", MK3: "ttc-electric-pusher"}
BORE_NAME = {MK1: "Mk1", MK2: "Mk2", MK3: "Mk3"}
HEAD_NAME = {"wooden": "wooden", "clay": "clay", "iron_tipped_clay": "iron-tipped", "iron": "steel",
             "reinforced": "reinforced", "depleted_uranium": "DU"}

# The hole drills breaking through the silo's floors, one platform going down.
HOLE_DRILLS = 9
SILO_HEAD = "depleted_uranium"
# Modules in every slot of the bores digging these floors (from the stage
# they're first dug).
MODULES = {5: "speed-module", 6: "speed-module"}
# Play time (2026-12-25, the user's estimate): what the player does is
# build, BUILD_MINUTES times the square root of the new buildings (builds
# run in parallel): processing buildings (grinders, furnaces, assemblers,
# winnowers...) and the bores, each with modules counting twice; while the
# bores take a share of their time, BORE_UPKEEP for one and as much again
# each time their number quadruples (8% for 1, 24% for 4, 40% for 16, 56%
# for 64). The machinery's own time, MIN_PLAY_FACTOR times the calculated
# time, is the least a stage takes.
BUILD_MINUTES = 30
MODULED_WEIGHT = 2
BORE_UPKEEP = 0.08
MIN_PLAY_FACTOR = 3
# Processing buildings work this share of the time (waiting on inputs, full
# outputs, power): the production takes that much more of them.
DUTY_CYCLE = 0.8
# Rounds of sizing a stage's buildings for its play time and its play time
# for its buildings (settle_play).
PLAY_ITERATIONS = 10
# The machine for each recipe category, by floor (None: by hand). Floor 1
# has no grinders (its stone is stored); winnowers come with them, electric
# dusters with electric engines (lubricant, floor 4), so from floor 5.
_ELECTRIC = dict(ELECTRIC_FACTORY, **{"ttc-winnowing": "ttc-winnower", "centrifuging": "centrifuge"})
FACTORIES = [HAND_AND_STONE,
             dict(BURNER_FACTORY, **{"ttc-winnowing": "ttc-winnower"}),
             _ELECTRIC, _ELECTRIC,
             dict(_ELECTRIC, **{"ttc-winnowing": "ttc-electric-duster"})]
# Not processing buildings: the silo's own sections.
NOT_BUILT = {"ttc-silo", "ttc-rocket"}
# Items a second a bore's two output loaders carry: yellow for the electric
# bore, red for the large one. A burner bore has none (inserters).
BELT_ITEMS = {MK2: 2 * 15, MK3: 2 * 30}


def bores(floor, count, bore, vein=None, coolant="ttc-coolant", until=None):
    """`count` bores of a tier digging `floor`'s walls (or veins named
    `vein`), with the stage's drill heads. A large bore needs coolant; on
    drilling mud it runs at 60% speed, 25% on floors 5 and 6. `until`: the last stage they dig in
    (they're taken down after it)."""
    return {"floor": floor, "count": count, "bore": bore, "vein": vein, "coolant": coolant, "until": until}


def support(items, floor, bore, grow, vein=None, coolant="ttc-coolant", mode="running", until=None):
    """Bores sized by the script in the stages listed in `grow` (after those
    they keep their count). "running": for what the whole operation uses up
    of `items` as it goes (heads, fuel, coolant): as many as keep the stock
    from running out or `items` from holding the stage up; never fewer than
    the stage before had (they keep digging). "keep up": as many as keep `items` from holding the
    stage up, counting what earlier stages left over; sized afresh each
    stage, so they may stop."""
    group = bores(floor, 0, bore, vein, coolant, until)
    group.update(items=[items] if isinstance(items, str) else items, grow=set(grow), mode=mode)
    return group


# The reference operation: what each stage adds (`bores`), and the tier
# that digs room on its floor (`room`); the drill heads every bore uses in
# it, those of the floors above too (the best by then); and the heads its
# core drill digs the shaft down with. `productivity`: mining productivity
# on veins' drops, by then (one level researched on floor 5, two on floor 6:
# +10% each).
# Pared down to what keeps each stage's time (2026-12-29): from floor 2 the
# core drill or the silo's hole drills set the pace, and the support bores
# alone, digging on into the floors after, keep up; a vein hit gives 0.5 ore
# on every floor, so iron and copper come cheapest from floor 3's veins.
STAGES = [
    # Floors 1 and 2's walls aren't worth keeping up after floor 2.
    {"floor": 1, "head": "clay", "shaft_head": "clay", "room": MK1, "bores": [bores(1, 3, MK1, until=2)]},
    {"floor": 2, "head": "clay", "shaft_head": "clay", "room": MK1, "bores": []},
    {"floor": 3, "head": "iron", "shaft_head": "iron", "room": MK2, "bores": []},
    {"floor": 4, "head": "reinforced", "shaft_head": "reinforced", "room": MK2, "bores": []},
    {"floor": 5, "head": "depleted_uranium", "shaft_head": "depleted_uranium", "productivity": 0.1, "room": MK3,
     "bores": []},
    {"floor": 6, "head": "depleted_uranium", "productivity": 0.2, "silo": True, "room": MK3,
     "build": {"ttc-hole-drill": HOLE_DRILLS}, "bores": []},
]

# Each stage also digs room on its new floor while it's the lowest: this
# many bores on its walls, of the stage's `room` tier, unless its own bores
# dig them. They stop at the next floor (the room is dug).
ROOM_BORES = 2

# Bores the script adds where the reference operation runs short.
SUPPORT = [
    # The clay drills: floor 1's clay veins keep up with the clay heads.
    support("ttc-clay", 1, MK1, vein="ttc-clay", grow=range(2, 7), mode="keep up"),
    # Fuel: floor 1's walls give biomass, then coal veins.
    support("fuel", 2, MK1, vein="coal", grow=[2]),
    support("fuel", 3, MK2, vein="coal", grow=range(3, 7)),
    # The heads' iron and copper, rock to grind into dust (drilling mud,
    # coolant), the large bores' coolant (petroleum from oily rock) and
    # uranium for depleted uranium heads.
    support("ttc-iron-rich-rock", 2, MK1, grow=[2], until=2),
    support("iron-ore", 3, MK2, vein="iron-ore", grow=range(3, 7)),
    support("copper-ore", 3, MK2, vein="copper-ore", grow=range(3, 7)),
    # Stone comes from every wall: bores just for it only if it runs short.
    support("stone", 3, MK2, grow=range(3, 7), mode="keep up"),
    support(["ttc-oily-rock", "sulfur"], 4, MK2, grow=range(4, 7)),
    support("uranium-ore", 5, MK3, vein="uranium-ore", grow=range(5, 7)),
    # Rare earths, only in floor 5's veins: magnets for electric engines,
    # oxide for processing units (the silo's, the large bores').
    support("ttc-rare-earth-rock", 5, MK3, vein="ttc-rare-earth-rock", grow=range(5, 7), mode="keep up"),
]

# Which recipe makes an item here, on top of tests/pollution_estimate.py's.
MORE_RECIPES = {
    "ttc-sand": "ttc-grind-gravel",
    "ttc-gravel": "ttc-grind-stone",
    "heavy-oil": "advanced-oil-processing",
    "light-oil": "advanced-oil-processing",
    "solid-fuel": "solid-fuel-from-light-oil",
    "uranium-238": "uranium-processing",
    "uranium-235": "uranium-processing",
    "stone-brick": "stone-brick",
    "ttc-rare-earth-concentrate": "ttc-grind-rare-earth-rock",
}
# Recipes the player switches to once they're unlocked, by the floor they're
# in use from: advanced oil processing (500 plastic) for petroleum too, and
# bore coolant from lubricant (the lubricant technology), a fifth of the oil.
LATER_RECIPES = {5: {"petroleum-gas": "advanced-oil-processing", "ttc-coolant": "ttc-coolant-from-lubricant"}}
# Recipes making several products used alike (cracking evens them out): what
# goes in is shared over all of them by amount, not charged in full to the
# one asked for (advanced oil processing: 0.8 crude an oil, not 4 a heavy).
JOINT = {"advanced-oil-processing"}
# Dug, never crafted. Sand and gravel only until grinders come (floor 2).
# Sulfur is made from petroleum too; what the walls give counts as the oil
# it saves.
MORE_RECIPES["sulfur"] = "sulfur"
MADE_TOO = {"sulfur"}
DUG = {"ttc-clay", "stone", "ttc-iron-rich-rock", "ttc-copper-rich-rock", "ttc-oily-rock",
       "iron-ore", "copper-ore", "uranium-ore", "ttc-hardened-stone",
       "ttc-rare-earth-rock"}
FREE = {"water", "wood"}
FUEL_MJ = {"coal": 4, "ttc-biomass": 1}
# Too much of it anyway; only needed as the stone ground to sand and dust.
WASTE = {"stone", "ttc-hardened-stone", "ttc-gravel", "ttc-sand", "ttc-biter-egg", "ttc-medium-biter-egg"}


def expected(product):
    amount = product.get("amount")
    if amount is None:
        amount = (product.get("amount_min", 0) + product.get("amount_max", 0)) / 2
    chance = product.get("probability", 1) * product.get("independent_probability", 1)
    shared = product.get("shared_probability")
    if shared:
        chance *= shared["max"] - shared["min"]
    return amount * chance


def drop_rates(drops):
    return {d["name"]: d["chance"] * (d["minimum"] + d["maximum"]) / 2 for d in drops}


def add(into, more, scale=1):
    for item, amount in more.items():
        into[item] += amount * scale


def key(group):
    return (group.get("items") is not None, group["floor"], group["vein"], group["bore"])


def describe(group):
    rock = group["vein"] + " veins" if group["vein"] else "walls"
    bore = BORE_NAME.get(group["bore"], group["bore"])
    mud = ", on mud" if group["bore"] == MK3 and group["coolant"] != "ttc-coolant" else ""
    return f"{bore}, {HEAD_NAME[group['head']]} heads{mud}: floor {group['floor']} {rock}"


class Model:
    def __init__(self, data, config):
        self.data = data
        self.silo = config["silo"]
        self.data_config = config["bore"]
        self.hole = config["hole_drill"]
        self.memo = {}
        self.tally = None

    # Recipes ----------------------------------------------------------------

    def raw(self, item, count, floor):
        """What `count` of an item takes, down to what digging gives (and fuel
        in MJ), for a stage on `floor`."""
        if count == 0 or item in FREE:
            return {}
        if item in FUEL_MJ:
            return {"fuel": count * FUEL_MJ[item]}
        if item in DUG or item == "fuel" or (floor < 2 and item in ("ttc-sand", "ttc-gravel")):
            return {item: count}
        per_one, seconds = self.expand(item, floor)
        if self.tally is not None:
            add(self.tally, seconds, count)
        return {name: amount * count for name, amount in per_one.items()}

    def expand(self, item, floor):
        """One of an item: what it takes down to what digging gives, and the
        crafting seconds (at speed 1) by recipe category on the way."""
        cache = (item, floor)
        if cache not in self.memo:
            overrides = dict(MORE_RECIPES)
            if floor < 3:
                overrides.update({"iron-plate": RECIPES["iron-plate"], "copper-plate": RECIPES["copper-plate"]})
            else:
                overrides.update({"iron-plate": "iron-plate", "copper-plate": "copper-plate"})
            for since, recipes in LATER_RECIPES.items():
                if floor >= since:
                    overrides.update(recipes)
            name = self.data.recipe_for(item, overrides)
            recipe = self.data.recipes[name]
            made = sum(expected(r) for r in recipe["results"] if r["name"] == item or name in JOINT)
            if not made:
                raise KeyError(f"{name} makes no {item}")
            per_one = defaultdict(float)
            seconds = defaultdict(float)
            category = (recipe.get("categories") or [recipe.get("category", "crafting")])[0]
            seconds[category] += recipe.get("energy_required", 0.5) / made
            tally, self.tally = self.tally, None
            for ingredient in recipe.get("ingredients", []):
                share = ingredient["amount"] / made
                name_in = ingredient["name"]
                add(per_one, self.raw(name_in, share, floor))
                if not (name_in in FREE or name_in in FUEL_MJ or name_in in DUG
                        or (floor < 2 and name_in in ("ttc-sand", "ttc-gravel"))):
                    add(seconds, self.expand(name_in, floor)[1], share)
            self.tally = tally
            self.memo[cache] = (dict(per_one), dict(seconds))
        return self.memo[cache]

    def crafting(self, compute):
        """Runs `compute` and returns its result and the crafting seconds by
        recipe category of everything it expanded (counted in an outer
        tally too, if one is running)."""
        outer, self.tally = self.tally, defaultdict(float)
        try:
            result = compute()
            return result, dict(self.tally)
        finally:
            if outer is not None:
                add(outer, self.tally)
            self.tally = outer

    def buildings(self, seconds_per_second, floor):
        """Machines a stage needs to keep up: recipe category seconds a second
        over the machine's speed, by machine (hand crafting needs none)."""
        load = self.machine_load(seconds_per_second, floor)
        return {machine: math.ceil(count - 1e-9) for machine, count in load.items() if count > 1e-9}

    def machine_load(self, seconds_per_second, floor):
        """buildings, not rounded up."""
        machines = FACTORIES[min(floor, len(FACTORIES)) - 1]
        out = defaultdict(float)
        for category, rate in seconds_per_second.items():
            if category in NOT_BUILT:
                continue
            machine = machines.get(category, category)
            if machine is None:
                continue
            speed = self.speed(machine) if machine in self.data.raw.get("assembling-machine", {}) or \
                machine in self.data.raw.get("furnace", {}) else 1
            out[machine] += rate / speed / DUTY_CYCLE
        return out

    def raw_all(self, items, floor):
        out = defaultdict(float)
        for item, count in items.items():
            add(out, self.raw(item, count, floor))
        return out

    # Machines ---------------------------------------------------------------

    def head(self, name, floor):
        head = self.data.heads[name]
        factor = self.data.weak_factor if head.get("weak_from") and floor >= head["weak_from"] else 1
        return head, factor

    def speed(self, machine):
        return self.data.entity(machine)["crafting_speed"]

    def power_mj(self, machine):
        """MJ a second while working: fuel, or the coal behind electricity."""
        return power_kw(self.data.entity(machine)["energy_usage"]) / 1000

    def push_mj(self, pusher):
        entity = self.data.entity(pusher)
        recipe = self.data.recipes[entity["fixed_recipe"]]
        return recipe.get("energy_required", 1) / entity["crafting_speed"] * self.power_mj(pusher)

    def modules(self, group):
        """The modules in one of the group's bores: (name, count)."""
        name = MODULES.get(group["floor"])
        slots = self.data.tiers[group["bore"]].get("modules", 0)
        return (name, slots) if name and slots else (None, 0)

    def vein_tiles(self, floor, vein_name):
        """A vein's average size in tiles: a disc of its radius range."""
        vein = next(v for v in self.data.layer(floor)["veins"] if v["name"] == vein_name)
        low, high = vein["radius"]
        return math.pi * (low * low + low * high + high * high) / 3

    def module_factors(self, group):
        """Speed and power multipliers from a bore's modules."""
        name, count = self.modules(group)
        if not name:
            return 1, 1
        effect = self.data.raw["module"][name]["effect"]
        return (1 + count * effect.get("speed", 0),
                max(0.2, 1 + count * effect.get("consumption", 0)))

    def group_rates(self, group, count=None):
        """A group's hits a second, what it digs a second and what it uses up
        a second (items before crafting, fuel in MJ)."""
        tally, self.tally = self.tally, None
        try:
            return self._group_rates(group, count)
        finally:
            self.tally = tally

    def _group_rates(self, group, count):
        count = group["count"] if count is None else count
        head, factor = self.head(group["head"], group["floor"])
        slow = 0.5 if group["bore"] == MK3 and group["coolant"] != "ttc-coolant" else 1
        speed, power = self.module_factors(group)
        slow *= speed
        hits = count * self.speed(group["bore"]) * factor * slow / head["hit_time"]
        hits_per_tile, drops = self.data.dig_rock({"floor": group["floor"], "vein": group["vein"]})
        if group["vein"]:
            # Mining productivity adds to everything a vein gives.
            drops = {item: rate * (1 + group.get("productivity", 0)) for item, rate in drops.items()}
        # No faster than two of its floor's wall tiles a second, veins too, and
        # no more than its belts carry away (it waits on a full output).
        wall_hits = self.data.layer(group["floor"])["hits_per_tile"]
        hits = min(hits, count * self.data_config["max_tiles_per_second"] * wall_hits)
        belts = BELT_ITEMS.get(group["bore"])
        per_hit = sum(drops.values())
        if belts and per_hit:
            hits = min(hits, count * belts / per_hit)
        dug = defaultdict(float)
        for item, rate in drops.items():
            if item in FUEL_MJ:
                dug["fuel"] += rate * hits * FUEL_MJ[item]
            elif item in MADE_TOO:
                # Dug, it saves what making it takes.
                add(dug, self.raw(item, rate * hits, group["floor"]))
            elif item not in WASTE or item in ("stone", "ttc-sand", "ttc-gravel"):
                dug[item] += rate * hits
        used = defaultdict(float)
        used[head["item"]] += hits / (head["durability"] * factor)
        used["fuel"] += count * self.power_mj(group["bore"]) * power
        tier = self.data.tiers[group["bore"]]
        steps = hits / hits_per_tile / tier.get("width", 2)
        used["fuel"] += steps * self.push_mj(PUSHER[group["bore"]])
        if tier.get("coolant"):
            used[group["coolant"]] += count * tier["coolant"]
        return hits, dug, used

    def shaft(self, to, head_name):
        """The shaft down to floor `to`: hits, the core drill's seconds, and
        what it takes."""
        layer = self.data.layer(to)
        head, factor = self.head(head_name, to - 1)
        hits = layer["shaft"]["hits"]
        seconds = hits * head["hit_time"] / (self.speed("ttc-core-drill") * factor)
        needs = {head["item"]: hits / (head["durability"] * factor)}
        needs = self.raw_all(needs, to - 1)
        needs["fuel"] += seconds * self.power_mj("ttc-core-drill")
        fluid = layer["shaft"].get("fluid")
        if fluid:
            add(needs, self.raw(fluid["name"], fluid["per_hit"] * hits, to - 1))
        return hits, seconds, needs

    def silo_needs(self, floor, groups):
        """Everything the silo takes once, by part (each story's stages, the
        rocket, the holes through each floor, the shaft dug out on each floor),
        and the seconds its own digging needs (holes by one hole drill
        platform, each floor's shaft by that floor's bores). Each part's
        crafting seconds go in self.part_crafts."""
        parts = {}
        self.part_crafts = {}

        def part(name, compute):
            parts[name], self.part_crafts[name] = self.crafting(compute)
        for name, recipe in sorted(self.data.recipes.items()):
            if name.startswith(("ttc-silo-walls-", "ttc-silo-fit-out-", "ttc-silo-segment-")):
                story = name.rsplit("-", 1)[1]
                stage = name[len("ttc-silo-"):-len(story) - 1]
                part(f"story {story} {stage}", lambda: self.raw_all(
                    {i["name"]: i["amount"] for i in recipe.get("ingredients", [])}, floor))
        count = self.data.raw["rocket-silo"]["ttc-rocket-silo"].get("rocket_parts_required", 1)
        part("the rocket", lambda: self.raw_all({i["name"]: i["amount"] * count
                                                 for i in self.data.recipes["ttc-rocket"]["ingredients"]
                                                 if not i["name"].startswith("ttc-rocket-segment-")}, floor))
        holes = self.silo["shaft_tiles"]
        hole_hits = 0
        hole_seconds = 0
        # What the silo's digging brings up: the holes' tiles drop what the
        # shaft into that floor does, the shafts what the floor's walls do.
        drops = defaultdict(float)
        for story in range(0, self.silo["bottom_floor"]):
            layer = self.data.layer(story + 1)
            hits = holes * math.ceil(layer["shaft"]["hits"] / self.hole["tiles_per_shaft"])
            head, factor = self.head(SILO_HEAD, story)
            seconds = hits * head["hit_time"] / (self.hole["crafting_speed"] * factor)
            hole_hits += hits
            hole_seconds += seconds / HOLE_DRILLS
            add(drops, drop_rates(layer["shaft"]["drops"]), hits)

            def hole(layer=layer, hits=hits, head=head, factor=factor, seconds=seconds):
                needs = self.raw_all({head["item"]: hits / (head["durability"] * factor)}, floor)
                needs["fuel"] += seconds * power_kw(self.hole["energy"]) / 1000
                fluid = layer["shaft"].get("fluid")
                if fluid:
                    add(needs, self.raw(fluid["name"], fluid["per_hit"] * hits, floor))
                return needs
            part(f"holes {story} -> {story + 1}", hole)
        # Only the bottom story has to be dug out, but players dig the shaft
        # out on the floors above too (the apron is optional).
        cleared = self.silo["shaft_tiles"]
        clear_seconds = 0
        clear_hits = 0
        for dug_floor in range(1, self.silo["bottom_floor"] + 1):
            hits = cleared * self.data.layer(dug_floor)["hits_per_tile"]
            clear_hits += hits
            head, factor = self.head(SILO_HEAD, dug_floor)
            # The bores on the floor's walls dig it out as part of their
            # digging: their wear, fuel and drops are counted already, so it
            # only takes them time. Elsewhere a bore is brought in.
            rate = sum(self.group_rates(dict(g, head=SILO_HEAD))[0] for g in groups
                       if g["floor"] == dug_floor and not g["vein"] and g["count"])
            if rate:
                clear_seconds = max(clear_seconds, hits / rate)
                continue
            # One large bore brought in, a floor at a time alongside the rest.
            brought = bores(dug_floor, 1, MK3, coolant="ttc-coolant")
            clear_seconds = max(clear_seconds, hits / self.group_rates(dict(brought, head=SILO_HEAD))[0])
            add(drops, drop_rates(self.data.layer(dug_floor)["drops"]), hits)

            def clear(dug_floor=dug_floor, hits=hits, head=head, factor=factor):
                needs = self.raw_all({head["item"]: hits / (head["durability"] * factor)}, floor)
                bore_seconds = hits * head["hit_time"] / (self.speed(MK3) * factor)
                needs["fuel"] += bore_seconds * self.power_mj(MK3)
                if self.data.layer(dug_floor).get("needs_coolant"):
                    add(needs, self.raw("ttc-coolant", bore_seconds * self.data.tiers[MK3]["coolant"], floor))
                return needs
            part(f"clearing floor {dug_floor}", clear)
        return parts, {"holes": (hole_hits, hole_seconds), "clearing": (clear_hits, clear_seconds)}, drops


class Stage:
    """One stage, its bore counts settled."""

    def __init__(self, model, index, spec, groups, previous_groups, carried=None):
        self.model = model
        self.carried = carried or {}
        self.kept_stone = 0
        self.index = index
        self.spec = spec
        self.floor = spec["floor"]
        self.groups = groups
        self.previous_groups = previous_groups

    def smelt_rich_rock(self, items):
        """From floor 3, where plates come from ore: rich rock (in `items`,
        changed in place) is ground to granules and smelted too, as the ore
        its plates save; its gravel joins the stone (ground to dust with the
        rest). Returns the grinding seconds it takes."""
        if self.floor < 3:
            return 0
        model = self.model
        seconds = 0
        for metal in ("iron", "copper"):
            rock = items.pop(f"ttc-{metal}-rich-rock", 0)
            if not rock:
                continue
            grind = model.data.recipes[f"ttc-grind-{metal}-rich-rock"]
            smelt = model.data.recipes[f"ttc-{metal}-plate-from-granules"]
            granules = sum(expected(r) for r in grind["results"] if r["name"] == f"ttc-{metal}-granules")
            per_plate = smelt["ingredients"][0]["amount"] / sum(expected(r) for r in smelt["results"])
            items[f"{metal}-ore"] = items.get(f"{metal}-ore", 0) + rock * granules / per_plate
            gravel = sum(expected(r) for r in grind["results"] if r["name"] == "ttc-gravel")
            add(items, model.raw("ttc-gravel", rock * gravel, self.floor))
            seconds += rock * grind.get("energy_required", 0.5)
        return seconds

    def evaluate(self):
        model = self.model
        self.hits = 0
        self.dug = defaultdict(float)
        self.group_dug = {}
        self.group_used = {}
        self.group_hits = {}
        used = defaultdict(float)
        self.rich_grind = 0
        for group in self.groups:
            if group["count"]:
                hits, dug, use = model.group_rates(group)
                self.rich_grind += self.smelt_rich_rock(dug)
                self.hits += hits
                add(self.dug, dug)
                add(used, use)
                self.group_dug[key(group)] = dug
                self.group_used[key(group)] = model.raw_all(use, self.floor)
                self.group_hits[key(group)] = hits
        if self.floor >= 2:
            # Grinders: sand and gravel are ground from stone.
            for item in ("ttc-sand", "ttc-gravel"):
                add(self.dug, model.raw(item, self.dug.pop(item, 0), self.floor))
        # What it uses up as it goes, and the crafting that takes a second.
        self.used, self.running_crafts = model.crafting(lambda: model.raw_all(used, self.floor))
        self.net = defaultdict(float, self.dug)
        add(self.net, self.used, -1)
        # The same by what's used up (drill heads, fuel, coolant): what each
        # takes a second, and its crafting.
        self.running_uses = {item: model.crafting(lambda: model.raw(item, rate, self.floor))
                             for item, rate in used.items()}
        if self.rich_grind:
            grind = {"ttc-grinding": self.rich_grind}
            self.running_crafts = defaultdict(float, self.running_crafts)
            add(self.running_crafts, grind)
            self.running_uses["rich rock"] = ({}, grind)

        # What the stage needs once (and the crafting it takes in all).
        self.needs = {}
        self.bounds = {}
        model.tally = defaultdict(float)
        if self.spec.get("silo"):
            self.silo_parts, digging, silo_drops = model.silo_needs(self.floor, self.groups)
            self.needs["the silo"] = defaultdict(float)
            for needs in self.silo_parts.values():
                add(self.needs["the silo"], needs)
            self.once_parts = {name: (needs, model.part_crafts[name]) for name, needs in self.silo_parts.items()}
            for name, (hits, seconds) in digging.items():
                self.bounds[f"silo {name} ({hits / 1e6:.2f} M hits)"] = seconds
            self.shaft_hits = 0
        else:
            (hits, seconds, shaft), crafts = model.crafting(lambda: model.shaft(self.floor + 1, self.spec["shaft_head"]))
            self.once_parts = {"the shaft": (shaft, crafts)}
            self.shaft_hits = hits
            self.needs["the shaft"] = shaft
            self.bounds["core drill"] = seconds
        once_crafts = model.tally
        model.tally = None
        # Stock: what the stage's shaft brings up (the first stage also has
        # the shaft into floor 1's; floor 6, the silo's digging). Hardened
        # stone grinds to gravel.
        self.stock = defaultdict(float, self.carried)
        self.hardened = 0
        shafts = [] if self.spec.get("silo") else [self.floor + 1]
        if self.floor == 1:
            shafts.append(1)
        brought = defaultdict(float)
        for to in shafts:
            shaft = model.data.layer(to)["shaft"]
            add(brought, drop_rates(shaft["drops"]), shaft["hits"])
        if self.spec.get("silo"):
            add(brought, silo_drops)
        for item, amount in brought.items():
            if item == "ttc-hardened-stone":
                self.hardened += amount
                item = "ttc-gravel"
            if self.floor >= 2 and item in ("ttc-gravel", "ttc-sand"):
                add(self.stock, model.raw(item, amount, self.floor))
            else:
                self.stock[item] += amount
        grind = self.smelt_rich_rock(self.stock)
        if grind:
            once_crafts["ttc-grinding"] = once_crafts.get("ttc-grinding", 0) + grind
            self.once_parts["rich rock"] = ({}, {"ttc-grinding": grind})

        # The stage's own new bores and pushers. Counted against what the
        # whole stage digs, though the first few are built before the rest
        # dig (so a little short).
        setup = defaultdict(float)
        self.new_bores = []
        for group in self.groups:
            before = next((g["count"] for g in self.previous_groups if key(g) == key(group)), 0)
            if group["count"] > before:
                self.new_bores.append((group, group["count"] - before))
                setup[group["bore"]] += group["count"] - before
                setup[PUSHER[group["bore"]]] += group["count"] - before
                module, slots = model.modules(group)
                if module:
                    setup[module] += (group["count"] - before) * slots
        for item, count in self.spec.get("build", {}).items():
            setup[item] += count
        self.needs["the stage's new bores"], setup_crafts = model.crafting(lambda: model.raw_all(setup, self.floor))
        self.once_parts["new bores"] = (self.needs["the stage's new bores"], setup_crafts)
        add(once_crafts, setup_crafts)

        # Time for each material.
        self.times = {}
        self.short = {}
        total = defaultdict(float)
        for needs in self.needs.values():
            add(total, needs)
        self.total = total
        for item in set(total) | {i for i, r in self.net.items() if r < -1e-9}:
            need = total.get(item, 0) - self.stock.get(item, 0)
            rate = self.net.get(item, 0)
            if rate < -1e-9:
                continue
            elif need <= 1e-9:
                continue
            else:
                self.times[item] = need / rate if rate > 1e-9 else math.inf
        self.time = max(list(self.bounds.values()) + list(self.times.values()) + [0])
        # Materials used up faster than they're dug: what earlier floors
        # piled up covers them, if it lasts the stage.
        for item, rate in list(self.net.items()):
            if rate < -1e-9 and self.stock.get(item, 0) + rate * self.time < total.get(item, 0):
                self.short[item] = rate
                self.times[item] = math.inf
        if self.short:
            self.time = math.inf
        self.once_crafts = once_crafts
        # "keep up" bores dig only as long as their items are needed, then
        # wait (their share of the stage's time; the heads and fuel they'd
        # use waiting aren't taken off).
        self.duty = {}
        for group in self.groups:
            if group.get("mode") == "keep up" and group["count"] and 0 < self.time < math.inf:
                own = self.group_dug.get(key(group), {})
                share = 0
                for item in group["items"]:
                    dug = own.get(item, 0) * self.time
                    others = (self.net.get(item, 0) - own.get(item, 0)) * self.time
                    wanted = total.get(item, 0) - self.stock.get(item, 0) - others
                    if dug > 0:
                        share = max(share, wanted / dug)
                self.duty[key(group)] = min(1, max(0, share))
        return self

    def count_buildings(self, duration):
        """The processing buildings the stage needs to do all its production
        over `duration` seconds (its play time): what the bores use up over
        the stage's own time (the bores dig that long in all, spread over
        the play time), its one-off needs, and (from floor 2, with grinders)
        its spare stone and the shaft's hardened stone ground to dust and
        winnowed away. Sets buildings_needed and production_buildings (those
        not for rock)."""
        model = self.model
        if duration in (0, math.inf) or self.time in (0, math.inf):
            self.buildings_needed = self.production_buildings = {}
            return
        # The share of the play time the bores' digging fills.
        spread = min(1, self.time / duration)
        rate = defaultdict(float)
        add(rate, self.running_crafts, spread)
        add(rate, self.once_crafts, 1 / duration)
        waste = defaultdict(float)
        if self.floor >= 2:
            # All the stone the stage has left (dug, and in stock: the shafts'
            # and the silo's, hardened stone as its gravel's worth), less
            # what the next stage takes of it (kept, not ground).
            spare = (self.stock.get("stone", 0) + self.net.get("stone", 0) * self.time
                     - self.total.get("stone", 0) - self.kept_stone) / duration
            hardened = self.hardened / duration
            # Each step turns 3 into 2: a stone makes 8/27 dust.
            dust = max(0, spare) * 8 / 27
            _, grinding = model.crafting(lambda: model.raw("ttc-dust", dust, self.floor))
            add(waste, grinding)
            grind_hardened = model.data.recipes["ttc-grind-hardened-stone"]
            waste["ttc-grinding"] += hardened * grind_hardened.get("energy_required", 0.5)
            winnow = model.data.recipes["ttc-winnow-dust"]
            waste["ttc-winnowing"] += dust / winnow["ingredients"][0]["amount"] * winnow.get("energy_required", 0.5)
        self.production_buildings = model.buildings(rate, self.floor)
        add(rate, waste)
        self.buildings_needed = model.buildings(rate, self.floor)
        self.duration, self.waste_crafts = duration, waste

    def by_purpose(self):
        """What the stage's buildings and materials are for: purpose ->
        (buildings, not rounded up; what it takes over the stage, down to
        what digging gives). Purposes: what the bores use up (drill heads,
        fuel, coolant), the shaft, the new bores, the silo's walls, fit-out,
        rocket segments and digging, and getting rid of rock."""
        model = self.model
        if self.time in (0, math.inf) or getattr(self, "duration", 0) in (0, math.inf):
            return {}
        spread = min(1, self.time / self.duration)
        out = {}

        def put(purpose, crafts_rate, needs):
            load, total = out.get(purpose, (0, defaultdict(float)))
            add(total, needs)
            out[purpose] = (load + sum(model.machine_load(crafts_rate, self.floor).values()), total)

        for item, (needs, crafts) in self.running_uses.items():
            purpose = {"ttc-coolant": "bore coolant", "fuel": "bore fuel", "rich rock": "rich rock to plates"}.get(
                item, "drill heads" if item.endswith("drill-head") else item)
            put(purpose, {c: s * spread for c, s in crafts.items()}, {i: a * self.time for i, a in needs.items()})
        for part, (needs, crafts) in self.once_parts.items():
            words = part.split()
            if words[0] == "story":
                purpose = {"walls": "silo walls", "fit-out": "silo fit-out"}.get(words[2], "silo rocket")
            elif part == "the rocket":
                purpose = "silo rocket"
            elif words[0] in ("holes", "clearing"):
                purpose = "silo digging"
            else:
                purpose = {"rich rock": "rich rock to plates"}.get(part, part)
            put(purpose, {c: s / self.duration for c, s in crafts.items()}, needs)
        put("getting rid of rock", self.waste_crafts, {})
        return out

    def settle_play(self, most):
        """The stage's play time and buildings, settled together: its
        buildings are sized for its play time, which is the time it takes the
        player to build them and its new bores (over the share the bores
        leave), and at least
        MIN_PLAY_FACTOR times the stage's own time. `most`: the most of each
        building any stage before needed (they stay)."""
        share = self.bore_share()
        floor_time = MIN_PLAY_FACTOR * self.time
        duration = floor_time
        self.play_trace = []
        for _ in range(PLAY_ITERATIONS):
            self.count_buildings(duration)
            self.new_buildings = {m: c - most.get(m, 0) for m, c in self.buildings_needed.items()
                                  if c > most.get(m, 0)}
            self.built = sum(self.new_buildings.values())
            # Builds run in parallel: the square root of what's built, bores
            # too, those with modules twice.
            self.weighted_built = self.built + sum(
                count * (MODULED_WEIGHT if self.model.modules(group)[0] else 1) for group, count in self.new_bores)
            if share >= 1 or duration == math.inf:
                self.play = math.inf
                return
            wanted = max(floor_time, BUILD_MINUTES * 60 * math.sqrt(self.weighted_built) / (1 - share))
            self.play_trace.append((duration, self.built, wanted))
            if abs(wanted - duration) <= 0.005 * duration:
                break
            # Halfway each time: more time needs fewer buildings.
            duration = (duration + wanted) / 2
        self.play = max(duration, wanted)

    def veins_dug(self):
        """(floor, vein) -> how many whole veins the stage's bores dig out."""
        dug = defaultdict(float)
        for group in self.groups:
            hits = self.group_hits.get(key(group), 0)
            if group["vein"] and hits:
                tile_hits, _ = self.model.data.dig_rock({"floor": group["floor"], "vein": group["vein"]})
                dug[(group["floor"], group["vein"])] += (hits * self.time * self.duty.get(key(group), 1) / tile_hits
                                                        / self.model.vein_tiles(group["floor"], group["vein"]))
        return dug

    def bore_share(self):
        """The share of the player's time the stage's bores take."""
        count = sum(g["count"] for g in self.groups)
        return BORE_UPKEEP * (1 + math.log2(count)) if count else 0

    def play_time(self):
        """The stage in play (settle_play)."""
        return self.play

    def limit(self):
        every = dict(self.bounds, **self.times)
        return max(every, key=every.get) if every else None

    def rest_time(self, targeted):
        """The stage's time leaving out the targeted materials."""
        return max([0] + list(self.bounds.values()) +
                   [t for item, t in self.times.items() if item not in targeted])

    def leftover(self):
        """What the stage has left at its end for the next: its stock and
        what it dug over its time, less its needs. Of rock (WASTE), only
        stone: it's everywhere, ground to dust and winnowed away unless the
        next stage uses it (kept_stone)."""
        if self.time == math.inf:
            return {}
        left = {}
        for item in set(self.stock) | set(self.net):
            if item in WASTE and item != "stone":
                continue
            idle = sum((1 - duty) * self.group_dug.get(k, {}).get(item, 0) for k, duty in self.duty.items())
            rate = self.net.get(item, 0)
            amount = (self.stock.get(item, 0) + (rate - idle) * self.time
                      - self.total.get(item, 0))
            if amount > 1e-9:
                left[item] = amount
        return left


def settle(model):
    """Bore counts for every stage, and its buildings: the processing
    buildings each stage builds are made in it too (their materials and
    crafting), which can change the buildings; settled over a few rounds."""
    built = [{} for _ in STAGES]
    for _ in range(6):
        stages = settle_once(model, built)
        now = [dict(stage.new_buildings) if hasattr(stage, "new_buildings") else {} for stage in stages]
        if now == built:
            break
        built = now
    return stages


def settle_once(model, built):
    """Bore counts for every stage, support groups grown as needed; `built`:
    the processing buildings each stage makes, by machine."""
    support_counts = {key(g): 0 for g in SUPPORT}
    stages = []
    reference = []
    plans = []
    for index, spec in enumerate(STAGES, 1):
        added = list(spec["bores"])
        for group in added:
            match = next((g for g in reference if key(g) == key(group)), None)
            if match:
                match["count"] += group["count"]
            else:
                reference.append(dict(group))
        plan = [dict(g) for g in reference if not g["until"] or index <= g["until"]]
        # Room on the new floor, while it's the lowest: ROOM_BORES on its
        # walls, of the stage's room tier, unless the stage already digs them.
        if not any(g["floor"] == spec["floor"] and not g["vein"] and g["count"] for g in added):
            plan.append(dict(bores(spec["floor"], ROOM_BORES, spec["room"]), room=True))
        plans.append(plan)
    previous_groups = []
    carried = {}
    own = dict(support_counts)
    for index, spec in enumerate(STAGES):
        floor = spec["floor"]
        build = defaultdict(int, spec.get("build", {}))
        add(build, built[index])
        spec = dict(spec, build=dict(build))

        def groups_for(counts):
            groups = plans[index] + [dict(g, count=counts[key(g)]) for g in SUPPORT
                                     if (counts[key(g)] or index + 1 in g["grow"])
                                     and not (g["until"] and index + 1 > g["until"])]
            return [dict(g, head=spec["head"], productivity=spec.get("productivity", 0)) for g in groups]

        growing = [g for g in SUPPORT if index + 1 in g["grow"] and g["floor"] <= floor]
        targeted = {item for g in growing for item in g["items"]}
        for group in growing:
            if group["mode"] == "keep up":
                own[key(group)] = 0
        for _ in range(5000):
            stage = Stage(model, index + 1, spec, groups_for(own), previous_groups, carried).evaluate()
            rest = stage.rest_time(targeted)
            grew = False
            for group in growing:
                own_dug = stage.group_dug.get(key(group), {})
                if group["mode"] == "keep up":
                    late = [item for item in group["items"] if item in stage.short or
                            stage.times.get(item, 0) > rest * 1.0001 or
                            (rest == math.inf and stage.times.get(item, 0) == math.inf)]
                else:
                    # Only when the stock runs out, or the item holds the
                    # stage up (they never shrink: the bores keep digging).
                    late = [item for item in group["items"] if item in stage.short or
                            stage.times.get(item, 0) > rest * 1.0001]
                if late:
                    own[key(group)] += max(1, own[key(group)] // 20)
                    grew = True
                    break
            if not grew or max(own.values()) > 2000:
                break
        stages.append(stage)
        previous_groups = stage.groups
        carried = stage.leftover()
    # Spare stone the next stage uses isn't ground away.
    for stage, after in zip(stages, stages[1:]):
        stage.kept_stone = min(after.carried.get("stone", 0),
                               max(0, after.total.get("stone", 0) - after.net.get("stone", 0) * after.time))
    # Buildings stay once built: a stage builds what it needs over the most
    # any stage before it needed.
    most = {}
    for stage in stages:
        stage.settle_play(most)
        for machine, count in stage.buildings_needed.items():
            most[machine] = max(most.get(machine, 0), count)
    return stages


def duration(seconds):
    if seconds == math.inf:
        return "never"
    if seconds >= 3600:
        return f"{seconds / 3600:.1f} h"
    return f"{seconds / 60:.0f} min"


def label(item):
    return {"fuel": "fuel (MJ)"}.get(item, item)


class Style:
    """ANSI styling, or none (piped output, NO_COLOR, --color never)."""

    CODES = {"bold": "1", "dim": "2", "red": "1;31", "green": "32", "yellow": "33", "cyan": "1;36"}

    def __init__(self, on):
        self.on = on

    def __getattr__(self, name):
        code = self.CODES[name]
        return lambda text: f"\033[{code}m{text}\033[0m" if self.on else str(text)


def new_bores_text(stage):
    """The stage's new bores, as a count per tier."""
    counts = defaultdict(int)
    for group, count in stage.new_bores:
        counts[group["bore"]] += count
    tiers = [MK1, MK2, MK3] + sorted(set(counts) - {MK1, MK2, MK3})
    return ", ".join(f"{counts[t]} {BORE_NAME.get(t, t)}" for t in tiers if counts[t])


def report(stages, verbose, s):
    print(s.bold("Each floor's time with the reference operation") + s.dim(" (STAGES and SUPPORT in "
                                                                            "tests/drilling_time.py)") + "\n")
    so_far = 0
    summary = []
    for stage in stages:
        so_far += stage.time
        what = "the rocket silo and its rocket" if stage.spec.get("silo") else f"the shaft to floor {stage.floor + 1}"
        bores = sum(g["count"] for g in stage.groups)
        limit = stage.limit()
        print(s.bold(f"{stage.index}. Floor {stage.floor}, until {what}: ") + s.cyan(duration(stage.time))
              + ", held up by " + s.yellow(label(limit)) + s.dim(f"; {duration(so_far)} so far")
              + "; in play " + s.cyan(duration(stage.play_time())))
        print(f"   {s.bold(bores)} bores, {stage.hits:,.0f} hits a second:")
        for group in stage.groups:
            if group["count"]:
                line = f"     {group['count']:>4} {describe(group)}" + (" (room)" if group.get("room") else "")
                if group.get("items"):
                    print(s.dim(line + " (support: " + ", ".join(group["items"]) + ")"))
                else:
                    print(line)
        if verbose and stage.carried:
            print(s.dim("   left over from before: " + ", ".join(
                f"{label(i)} {a:,.0f}" for i, a in sorted(stage.carried.items()))))
        if stage.new_bores:
            print("   " + s.bold("new bores built:") + " " + s.green(new_bores_text(stage)))
        if stage.buildings_needed:
            waste = sum(stage.buildings_needed.values()) - sum(stage.production_buildings.values())
            print("   " + s.bold("processing buildings:") + " " + ", ".join(
                f"{count} {machine}" + (s.green(f" (+{stage.new_buildings[machine]})")
                                        if stage.new_buildings.get(machine) else "")
                for machine, count in sorted(stage.buildings_needed.items(), key=lambda kv: -kv[1]))
                + s.dim(f"; {waste} of them for getting rid of rock"))
        purposes = stage.by_purpose()
        if purposes:
            loads = sorted(((load, name) for name, (load, _) in purposes.items() if load >= 0.5), reverse=True)
            if loads:
                print("   " + s.bold("buildings for:") + " " + ", ".join(f"{load:.0f} {name}" for load, name in loads))
            # Where the main materials go: oil, and what holds the stage up.
            for item in dict.fromkeys(["ttc-oily-rock", limit]):
                amounts = {name: needs.get(item, 0) for name, (_, needs) in purposes.items()}
                total = sum(amounts.values())
                if total >= 1:
                    print("   " + s.bold(f"{label(item)} for:") + s.dim(f" ({total:,.0f})") + " " + ", ".join(
                        f"{amount / total:.0%} {name}" for name, amount in
                        sorted(amounts.items(), key=lambda kv: -kv[1]) if amount / total >= 0.02))
        veins = stage.veins_dug()
        if veins:
            print("   " + s.bold("veins dug out:") + " " + ", ".join(
                f"{count:.1f} floor {floor} {vein}" for (floor, vein), count in sorted(veins.items())))
        if stage.short:
            print("   " + s.red("DOESN'T BALANCE: the operation uses these faster than it digs them (a minute):"))
            for item, rate in sorted(stage.short.items()):
                print(s.red(f"     {label(item)}: {rate * 60:,.1f}"))
        print("   " + s.bold("time for each:"))
        every = dict(stage.bounds, **stage.times)
        for name, seconds in sorted(every.items(), key=lambda kv: -kv[1]):
            if name in stage.times:
                need = stage.total.get(name, 0) - stage.stock.get(name, 0)
                rate = stage.net.get(name, 0)
                detail = f"{need:,.0f} needed, {rate * 60:,.1f} a minute spare" if rate > 0 else ""
            else:
                detail = ""
            if seconds >= stage.time * 0.25 or verbose:
                text = f"{duration(seconds):>8}  {label(name)}"
                text = s.yellow(text) if name == limit else text
                print("     " + text + (s.dim(f": {detail}") if detail else ""))
        users = sorted(((stage.group_used.get(key(g), {}).get(limit, 0), g) for g in stage.groups if g["count"]),
                       key=lambda pair: -pair[0])
        if users and users[0][0] > 0:
            print(f"   most {label(limit)} used up as it goes (a minute): " +
                  "; ".join(f"{rate * 60:,.0f} by {g['count']} {describe(g)}" for rate, g in users[:3] if rate > 0))
        if stage.spec.get("silo"):
            # Each part's share of the materials that take longest.
            slow = [i for i, _ in sorted(stage.times.items(), key=lambda kv: -kv[1])
                    if stage.times[i] >= stage.time * 0.05][:4]
            print("   " + s.bold("the silo, by part") + s.dim(" (hours of the spare digging each takes):"))
            print(s.dim("     " + f"{'':<22}" + "".join(f"{label(i)[:16]:>18}" for i in slow)))
            for part, needs in stage.silo_parts.items():
                cells = []
                for item in slow:
                    rate = stage.net.get(item, 0)
                    amount = needs.get(item, 0)
                    cells.append(f"{amount:>10,.0f} {amount / rate / 3600 if rate > 0 else 0:>5.1f}h")
                if any(needs.get(item, 0) >= 0.5 for item in slow):
                    print(f"     {part:<22}" + "".join(f"{c:>18}" for c in cells))
        if verbose and getattr(stage, "play_trace", None):
            print(s.dim("   play time, round by round (sized for -> new buildings -> takes): " + "; ".join(
                f"{duration(a)} -> {b} -> {duration(c)}" for a, b, c in stage.play_trace)))
        if verbose:
            for name, needs in stage.needs.items():
                if needs:
                    print(s.dim(f"   {name}: " + ", ".join(f"{label(i)} {a:,.0f}" for i, a in sorted(needs.items())
                                                           if a >= 0.5)))
            print(s.dim("   a minute, dug: " + ", ".join(f"{label(i)} {r * 60:,.1f}"
                                                         for i, r in sorted(stage.dug.items()))))
            print(s.dim("   a minute, used: " + ", ".join(f"{label(i)} {r * 60:,.1f}"
                                                          for i, r in sorted(stage.used.items()))))
        print()
        summary.append((stage, so_far))
    print(s.bold("Floor  Bores  Buildings (new)  Bore share  Time      So far     In play  So far     Held up by"))
    played = 0
    for stage, total in summary:
        played += stage.play_time()
        buildings = f"{sum(stage.buildings_needed.values())} ({stage.built})"
        print(f"{stage.floor:>5}  {sum(g['count'] for g in stage.groups):>5}  {buildings:>15}  "
              f"{stage.bore_share():>10.0%}  {s.cyan(f'{duration(stage.time):>8}')}  "
              f"{duration(total):>8}  {s.cyan(f'{duration(stage.play_time()):>8}')}  {duration(played):>8}"
              f"   {s.yellow(label(stage.limit()))}")
    print(s.dim(f"In play: {BUILD_MINUTES} min times the square root of the new buildings and bores (those with "
                f"modules twice), over the share of the player's time the bores leave ({BORE_UPKEEP:.0%} for one, "
                f"{BORE_UPKEEP:.0%} more each time they quadruple); at least {MIN_PLAY_FACTOR} times the stage's "
                f"time."))


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("--dump", required=True)
    parser.add_argument("--config", required=True)
    parser.add_argument("--verbose", action="store_true")
    parser.add_argument("--color", choices=["auto", "always", "never"], default="auto",
                        help="bold and colours (auto: on a terminal, unless NO_COLOR is set)")
    args = parser.parse_args()
    with open(args.dump) as f:
        dump = json.load(f)
    with open(args.config) as f:
        config = json.load(f)
    color = args.color == "always" or (args.color == "auto" and sys.stdout.isatty()
                                       and not os.environ.get("NO_COLOR"))
    model = Model(Data(dump, config), config)
    report(settle(model), args.verbose, Style(color))


if __name__ == "__main__":
    main()
