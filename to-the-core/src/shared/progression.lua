-- How base technologies unlock without science packs or labs. Shared by the
-- data and control stages; FLOORS.md has the plan behind it.
--
-- triggers: technology name -> one of
--   {floor = n}                researched once a shaft reaches floor n and the
--                              technology's prerequisites are done
--   {craft = item, count = n}  the game's own craft-item trigger (an item
--                              bores dig up: counted by the script from the
--                              statistics, runtime/progression.lua)
--   {craft_fluid = fluid, amount = n}  the game's own craft-fluid trigger
--   {build = entity}           the game's own build-entity trigger
--   {craft_all = {{item, n}, ...}}  produce each item, so many of it, once
--                              the technology is available (runtime/progression.lua)
--   doubling = true            (with a count, on an endless technology) the
--                              count doubles with each level after the first
--   {kill = n}                 kill n enemies (biters, spitters, their nests
--                              and worms) once the technology is available
--                              (runtime/progression.lua)
--   {discover = item}          researched when a tunnel bore first digs the
--                              item up (`unlocks` in shared/layers.lua)
--   {scripted = {icon = ...}}  researched by the runtime when its condition
--                              holds; its goal text is ttc-trigger.<name>
--                              (the rocket silo: runtime/silo.lua)
-- A trigger's `after` lists technologies that have to come first, when nothing
-- else in the tree says so: the one that teaches what the trigger wants, or
-- the discovery of its material. A floor only when what it wants can't be
-- had before (tests/check_unlocks.py reports a technology that shows too
-- early). A floor or discover trigger already waits for its floor
-- (prototypes/progression.lua).
-- `prerequisites` replaces the base game's prerequisites outright.
-- removed: technologies taken out of the tree (science packs, research speed).
-- first_packs: the removed packs that stand for nothing: their technologies
--   come from the floors instead. What needed any other removed technology
--   needs what that one needed, or its replacement in `replaced_by`.
-- replaced_by: removed technology -> the mod's technology that took over its
--   unlocks.
--
-- Every technology is mapped, up to the production (purple) and utility
-- (yellow) tiers, split over floors 5 and 6, and the rocket silo on floor 6.
-- What would still cost science (the space science pack's endless levels)
-- is taken out (prototypes/progression.lua).
return {
  removed = {
    "automation-science-pack",
    "logistic-science-pack",
    "military-science-pack",
    "chemical-science-pack",
    "production-science-pack",
    "utility-science-pack",
    "space-science-pack",
    "research-speed-1",
    "research-speed-2",
    "research-speed-3",
    "research-speed-4",
    "research-speed-5",
    "research-speed-6",
    -- Uranium comes from digging, not from mining with fluid.
    "uranium-mining",
    -- Ore comes from digging, not mining drills.
    "electric-mining-drill",
    -- Its assembling machine 2 comes with electric machinery.
    "automation-2",
    -- Walls come with military 0 (ttc-firearms).
    "stone-wall",
    -- Mobile Platforms' own (science) unlocks: here they come with the
    -- floors (prototypes/technologies.lua).
    "mobile-platforms",
    "mobile-platforms-2"
  },

  replaced_by = {
    ["automation-2"] = "ttc-electric-machinery",
    ["stone-wall"] = "ttc-firearms"
  },

  first_packs = {
    "automation-science-pack",
    "logistic-science-pack"
  },

  -- Hidden along with the science technologies.
  removed_items = {
    "lab",
    "electric-mining-drill",
    "automation-science-pack",
    "logistic-science-pack",
    "military-science-pack",
    "chemical-science-pack",
    "production-science-pack",
    "utility-science-pack",
    "space-science-pack"
  },

  triggers = {
    -- Floor 2: iron, but no copper.
    -- The first grinder: rock to deal with is what automation is for.
    ["automation"] = {craft = "ttc-grinder", count = 1, after = {"ttc-iron-discovery"}},
    -- Pollution builds up underground and draws biters: guns come early.
    ["military"] = {craft = "firearm-magazine", count = 20, after = {"ttc-firearms"}},
    -- Power is no use without copper for the poles: it comes with the first
    -- copper-rich rock (floor 3). Its pipes and offshore pump come with
    -- floor 2 instead (prototypes/power.lua).
    ["steam-power"] = {discover = "ttc-copper-rich-rock"},
    ["logistics"] = {craft = "transport-belt", count = 10, after = {"ttc-first-iron"}},
    ["gate"] = {craft = "stone-wall", count = 100, after = {"electronics"}},

    -- Floor 3: copper and coal, the start of the green tier.
    -- Ore grinding (prototypes/technologies.lua), once the plates are coming.
    ["ttc-ore-grinding"] = {craft_all = {{"iron-plate", 1000}, {"copper-plate", 200}}},
    -- Electronics keeps its base trigger, 10 copper plates.
    ["electronics"] = {after = {"steam-power"}},
    ["radar"] = {craft = "electronic-circuit", count = 50, after = {"electronics"}},
    ["toolbelt"] = {craft = "iron-chest", count = 20, after = {"ttc-iron-discovery"}},
    -- Red belts once 500 yellow ones have been made.
    ["logistics-2"] = {craft = "transport-belt", count = 500},
    -- For the surface's lakes, late: after concrete, the bricks' other use.
    ["landfill"] = {craft = "stone-brick", count = 2000, after = {"concrete"}},
    ["repair-pack"] = {craft = "electronic-circuit", count = 50, after = {"electronics"}},
    -- Lamps take circuits: they come with them, not with the glass.
    ["lamp"] = {craft = "electronic-circuit", count = 25, after = {"electronics"}},
    ["fast-inserter"] = {craft = "inserter", count = 100, after = {"electronics"}},
    ["circuit-network"] = {craft = "electronic-circuit", count = 20, after = {"electronics"}},
    ["steel-processing"] = {craft = "iron-plate", count = 500, after = {"ttc-iron-discovery"}},
    -- Mining productivity, by the ore dug while it's researched, a floor's
    -- own each level: floor 3's iron, floor 4's oily rock, floor 5's
    -- uranium. Hand-set: retune from playtests.
    ["mining-productivity-1"] = {craft = "iron-ore", count = 20000, prerequisites = {"ttc-reach-floor-3"}},
    ["mining-productivity-2"] = {craft = "ttc-oily-rock", count = 20000,
      prerequisites = {"mining-productivity-1", "ttc-reach-floor-4"}},
    ["mining-productivity-3"] = {craft = "uranium-ore", count = 50000,
      prerequisites = {"mining-productivity-2", "ttc-reach-floor-5"}},
    -- The endless levels from 4: uranium ore again, twice as much each level.
    ["mining-productivity-4"] = {craft = "uranium-ore", count = 100000, doubling = true,
      prerequisites = {"mining-productivity-3"}},
    -- With the power connector (prototypes/technologies.lua).
    ["electric-energy-distribution-1"] = {craft = "steel-plate", count = 10, after = {"steam-power"}},
    -- Substations once the grid has grown: 100 medium and 50 big poles.
    ["electric-energy-distribution-2"] = {craft_all = {{"medium-electric-pole", 100}, {"big-electric-pole", 50}}},

    -- Biter eggs turn up in floor 3's walls (and more in floor 4's): gun
    -- turrets come with the first copper.
    -- Each bonus series counts one thing all the way up, what it makes
    -- better: shooting speed gun turrets, explosives grenades, flammables
    -- flamethrower ammo, lasers laser turrets; bullet damage kills. Military
    -- 1-2 count magazines, 3-4 (and artillery) kills. Worker robot speed counts
    -- construction robots, their cargo logistic robots, braking force
    -- locomotives, inserter capacity bulk inserters; each inserter and belt
    -- tier the one before.
    ["gun-turret"] = {craft = "copper-plate", count = 20, after = {"steam-power"}},
    ["physical-projectile-damage-1"] = {kill = 50, prerequisites = {"gun-turret"}},
    ["weapon-shooting-speed-1"] = {craft = "gun-turret", count = 10, prerequisites = {"gun-turret"}},

    -- Floor 4: sulfur and oil in the walls; the green tier completes.
    ["physical-projectile-damage-2"] = {kill = 250},
    ["weapon-shooting-speed-2"] = {craft = "gun-turret", count = 25},
    ["heavy-armor"] = {craft = "steel-plate", count = 20, after = {"steam-power"}},
    ["military-2"] = {craft = "firearm-magazine", count = 200, after = {"steam-power"}},
    ["engine"] = {craft = "steel-plate", count = 100},
    ["solar-energy"] = {craft = "steel-plate", count = 100, after = {"electronics"}},
    ["advanced-material-processing"] = {craft = "steel-plate", count = 200},
    ["concrete"] = {craft = "stone-brick", count = 200},
    ["fluid-handling"] = {craft = "engine-unit", count = 10},
    ["automobilism"] = {craft = "engine-unit", count = 20},
    ["railway"] = {craft = "engine-unit", count = 50, after = {"electronics"}},
    ["automated-rail-transportation"] = {build = "locomotive"},
    ["fluid-wagon"] = {build = "cargo-wagon"},
    ["oil-gathering"] = {discover = "ttc-oily-rock"},
    -- No wells to mine crude oil from: the separator's first oil.
    ["oil-processing"] = {craft_fluid = "crude-oil", amount = 100},
    ["flammables"] = {craft_fluid = "petroleum-gas", amount = 10000},
    ["plastics"] = {craft_fluid = "petroleum-gas", amount = 1000},
    ["sulfur-processing"] = {discover = "sulfur"},
    ["explosives"] = {craft = "sulfur", count = 50},
    ["cliff-explosives"] = {craft = "explosives", count = 50},
    ["stronger-explosives-1"] = {craft = "grenade", count = 50},
    ["advanced-circuit"] = {craft = "plastic-bar", count = 100},
    -- Modules for the electric bores and the core drill, before floor 5's
    -- hot rock: with the first advanced circuit, each kind once 50 more
    -- have been made.
    ["modules"] = {craft = "advanced-circuit", count = 1},
    ["speed-module"] = {craft = "advanced-circuit", count = 50},
    ["efficiency-module"] = {craft = "advanced-circuit", count = 50},
    ["productivity-module"] = {craft = "advanced-circuit", count = 50},

    -- Floor 5: into the blue tier.
    ["battery"] = {craft_fluid = "sulfuric-acid", amount = 10000},
    ["electric-energy-accumulators"] = {craft = "battery", count = 50},
    ["bulk-inserter"] = {craft = "fast-inserter", count = 500},
    ["inserter-capacity-bonus-1"] = {craft = "bulk-inserter", count = 50},
    ["inserter-capacity-bonus-2"] = {craft = "bulk-inserter", count = 100},
    ["modular-armor"] = {craft = "advanced-circuit", count = 100},
    ["solar-panel-equipment"] = {craft = "modular-armor", count = 1},
    ["night-vision-equipment"] = {craft = "small-lamp", count = 100, after = {"lamp"}},
    ["belt-immunity-equipment"] = {craft = "fast-transport-belt", count = 200, after = {"logistics-2"}},
    ["battery-equipment"] = {craft = "battery", count = 100},

    -- Military tier (the military science pack is gone): floors 2 and 4
    -- and military crafting milestones.
    ["defender"] = {craft = "piercing-rounds-magazine", count = 200},
    ["follower-robot-count-1"] = {craft = "defender-capsule", count = 50},
    ["follower-robot-count-2"] = {craft = "defender-capsule", count = 150},
    ["energy-shield-equipment"] = {craft = "solar-panel-equipment", count = 5},
    -- Poison and slowdown capsules, made with polluted air.
    ["military-3"] = {kill = 500},
    ["flamethrower"] = {craft_fluid = "light-oil", amount = 10000, after = {"advanced-oil-processing"}},
    ["refined-flammables-1"] = {craft = "flamethrower-ammo", count = 50},
    ["refined-flammables-2"] = {craft = "flamethrower-ammo", count = 200},
    ["land-mine"] = {craft = "explosives", count = 100},
    ["rocketry"] = {craft = "explosives", count = 200},
    ["physical-projectile-damage-3"] = {kill = 500},
    ["physical-projectile-damage-4"] = {kill = 1000},
    ["weapon-shooting-speed-3"] = {craft = "gun-turret", count = 50},
    ["weapon-shooting-speed-4"] = {craft = "gun-turret", count = 100},
    ["stronger-explosives-2"] = {craft = "grenade", count = 200},

    -- Blue tier: blue crafting milestones from floor 4's oil and sulfur,
    -- and reaching floor 5.
    ["processing-unit"] = {craft = "advanced-circuit", count = 200, after = {"ttc-rare-earth-processing"}},
    ["advanced-oil-processing"] = {craft = "plastic-bar", count = 500},
    ["lubricant"] = {craft_fluid = "heavy-oil", amount = 1000},
    ["electric-engine"] = {craft_fluid = "lubricant", amount = 1000, after = {"ttc-rare-earth-processing"}},
    ["robotics"] = {craft = "electric-engine-unit", count = 50},
    ["construction-robotics"] = {craft = "flying-robot-frame", count = 20},
    ["logistic-robotics"] = {craft = "flying-robot-frame", count = 50},
    ["worker-robots-speed-1"] = {craft = "construction-robot", count = 50, after = {"construction-robotics"}},
    ["worker-robots-speed-2"] = {craft = "construction-robot", count = 100},
    ["worker-robots-storage-1"] = {craft = "logistic-robot", count = 100, after = {"logistic-robotics"}},
    ["laser"] = {craft = "battery", count = 100},
    ["laser-turret"] = {craft = "battery", count = 300},
    ["low-density-structure"] = {craft = "steel-plate", count = 1000},
    -- The selector combinator takes advanced circuits.
    ["advanced-combinators"] = {craft = "advanced-circuit", count = 50},
    ["braking-force-1"] = {craft = "locomotive", count = 10},
    ["braking-force-2"] = {craft = "locomotive", count = 20},
    -- Each module tier once 50 of the tier before have been made.
    ["efficiency-module-2"] = {craft = "efficiency-module", count = 50},
    ["productivity-module-2"] = {craft = "productivity-module", count = 50},
    ["speed-module-2"] = {craft = "speed-module", count = 50},
    ["rocket-fuel"] = {craft = "solid-fuel", count = 100},
    ["nuclear-power"] = {craft = "uranium-235", count = 1},
    ["uranium-processing"] = {discover = "uranium-ore", after = {"ttc-rare-earth-processing"}},
    -- Floor 5's rare earths: magnets for electric engines, centrifuges and
    -- beacons, an oxide for processing units (prototypes/rare_earths.lua).
    ["ttc-rare-earth-processing"] = {discover = "ttc-rare-earth-rock"},
    ["advanced-material-processing-2"] = {craft = "steel-furnace", count = 20},
    ["inserter-capacity-bonus-3"] = {craft = "bulk-inserter", count = 200},
    ["distractor"] = {craft = "defender-capsule", count = 300},
    ["tank"] = {craft = "car", count = 5},
    ["explosive-rocketry"] = {craft = "rocket", count = 200},
    ["follower-robot-count-3"] = {craft = "distractor-capsule", count = 50, after = {"distractor"}},
    ["refined-flammables-3"] = {craft = "flamethrower-ammo", count = 500},
    ["physical-projectile-damage-5"] = {kill = 1500},
    ["weapon-shooting-speed-5"] = {craft = "gun-turret", count = 200},
    ["stronger-explosives-3"] = {craft = "grenade", count = 500},
    ["laser-shooting-speed-1"] = {craft = "laser-turret", count = 20, after = {"laser-turret"}},
    ["laser-shooting-speed-2"] = {craft = "laser-turret", count = 50},
    ["laser-shooting-speed-3"] = {craft = "laser-turret", count = 100},
    ["laser-shooting-speed-4"] = {craft = "laser-turret", count = 200},
    ["laser-weapons-damage-1"] = {craft = "laser-turret", count = 20, after = {"laser-turret"}},
    ["laser-weapons-damage-2"] = {craft = "laser-turret", count = 50},
    ["laser-weapons-damage-3"] = {craft = "laser-turret", count = 100},
    ["laser-weapons-damage-4"] = {craft = "laser-turret", count = 200},
    ["power-armor"] = {craft = "processing-unit", count = 100},
    ["battery-mk2-equipment"] = {craft = "battery-equipment", count = 10},
    ["exoskeleton-equipment"] = {craft = "electric-engine-unit", count = 100},
    ["personal-roboport-equipment"] = {craft = "construction-robot", count = 50},
    ["energy-shield-mk2-equipment"] = {craft = "energy-shield-equipment", count = 10},
    ["discharge-defense-equipment"] = {craft = "laser-turret", count = 20},
    ["personal-laser-defense-equipment"] = {craft = "laser-turret", count = 50},

    -- Floor 5: the start of the production and utility tiers, from what
    -- floor 5 makes (uranium, modules, processing units) and from the
    -- fighting in its caverns.
    ["automation-3"] = {craft = "speed-module", count = 50},
    ["logistics-3"] = {craft = "fast-transport-belt", count = 500},
    ["kovarex-enrichment-process"] = {craft = "uranium-235", count = 40},
    ["nuclear-fuel-reprocessing"] = {craft = "uranium-fuel-cell", count = 100},
    ["fission-reactor-equipment"] = {craft = "uranium-fuel-cell", count = 50},
    ["coal-liquefaction"] = {craft_fluid = "heavy-oil", amount = 10000},
    ["inserter-capacity-bonus-4"] = {craft = "bulk-inserter", count = 300},
    ["braking-force-3"] = {craft = "locomotive", count = 40},
    ["braking-force-4"] = {craft = "locomotive", count = 60},
    ["worker-robots-storage-2"] = {craft = "logistic-robot", count = 300},
    ["worker-robots-speed-3"] = {craft = "construction-robot", count = 200},
    ["worker-robots-speed-4"] = {craft = "construction-robot", count = 400},
    ["military-4"] = {kill = 1000},
    ["uranium-ammo"] = {craft = "uranium-238", count = 200},
    ["destroyer"] = {craft = "distractor-capsule", count = 100},
    ["follower-robot-count-4"] = {craft = "destroyer-capsule", count = 50},
    ["stronger-explosives-4"] = {craft = "cluster-grenade", count = 100, after = {"military-4"}},
    ["physical-projectile-damage-6"] = {kill = 2500},
    ["weapon-shooting-speed-6"] = {craft = "gun-turret", count = 400},
    ["refined-flammables-4"] = {craft = "flamethrower-ammo", count = 1000},
    ["laser-weapons-damage-5"] = {craft = "laser-turret", count = 300},
    ["laser-shooting-speed-5"] = {craft = "laser-turret", count = 300},

    -- The rocket silo: the silo's last stage (SILO.md), after every
    -- level's fit-out. Researched once all seven are fitted out
    -- (runtime/silo.lua): every floor makes its rocket segment, and the
    -- surface's section becomes the rocket silo. A launch wins the game.
    ["rocket-silo"] = {scripted = {icon = "__base__/graphics/icons/rocket-silo.png"},
      prerequisites = {"ttc-silo-launch", "ttc-silo-guidance", "ttc-silo-upper-stage", "ttc-silo-interstage",
        "ttc-silo-fuel-tank", "ttc-silo-oxidizer", "ttc-silo-engines"}},

    -- Floor 6, the deepest: the rest of the production and utility tiers.
    ["spidertron"] = {craft = "exoskeleton-equipment", count = 20},
    ["logistic-system"] = {craft = "logistic-robot", count = 50},
    ["power-armor-mk2"] = {craft = "processing-unit", count = 500},
    ["personal-roboport-mk2-equipment"] = {craft = "personal-roboport-equipment", count = 10},
    ["effect-transmission"] = {craft = "speed-module-2", count = 50, after = {"speed-module-2", "ttc-rare-earth-processing"}},
    ["speed-module-3"] = {craft = "speed-module-2", count = 50},
    ["efficiency-module-3"] = {craft = "efficiency-module-2", count = 50},
    ["productivity-module-3"] = {craft = "productivity-module-2", count = 50},
    ["inserter-capacity-bonus-5"] = {craft = "bulk-inserter", count = 450},
    ["inserter-capacity-bonus-6"] = {craft = "bulk-inserter", count = 700},
    ["inserter-capacity-bonus-7"] = {craft = "bulk-inserter", count = 1000},
    ["braking-force-5"] = {craft = "locomotive", count = 80},
    ["braking-force-6"] = {craft = "locomotive", count = 100},
    ["braking-force-7"] = {craft = "locomotive", count = 120},
    ["worker-robots-storage-3"] = {craft = "logistic-robot", count = 600},
    ["worker-robots-speed-5"] = {craft = "construction-robot", count = 800},
    ["artillery"] = {kill = 2500, after = {"ttc-reach-floor-6"}},
    ["atomic-bomb"] = {craft = "uranium-235", count = 500},
    ["stronger-explosives-5"] = {craft = "cluster-grenade", count = 300},
    ["stronger-explosives-6"] = {craft = "cluster-grenade", count = 1000},
    ["refined-flammables-5"] = {craft = "flamethrower-ammo", count = 2000},
    ["refined-flammables-6"] = {craft = "flamethrower-ammo", count = 4000},
    ["laser-weapons-damage-6"] = {craft = "laser-turret", count = 450},
    ["laser-shooting-speed-6"] = {craft = "laser-turret", count = 450},
    ["laser-shooting-speed-7"] = {craft = "laser-turret", count = 700}
  }
}
