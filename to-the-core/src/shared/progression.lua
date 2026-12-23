-- How base technologies unlock without science packs or labs. Shared by the
-- data and control stages; FLOORS.md has the plan behind it.
--
-- triggers: technology name -> one of
--   {floor = n}                researched once a shaft reaches floor n and the
--                              technology's prerequisites are done
--   {craft = item, count = n}  the game's own craft-item trigger
--   {craft_fluid = fluid, amount = n}  the game's own craft-fluid trigger
--   {build = entity}           the game's own build-entity trigger
--   {kill = n}                 kill n enemies (biters, spitters, their nests
--                              and worms) while it's the current research
--                              (runtime/progression.lua)
--   {discover = item}          researched when a tunnel bore first digs the
--                              item up (`unlocks` in shared/layers.lua)
-- A trigger's `after` lists technologies that have to come first, when nothing
-- else in the tree says so. A floor or discover trigger already waits for its
-- floor (prototypes/progression.lua).
-- `prerequisites` replaces the base game's prerequisites outright.
-- removed: technologies taken out of the tree (science packs, research speed).
-- first_packs: the removed packs that stand for nothing: their technologies
--   come from the floors instead. What needed any other removed technology
--   needs what that one needed, or its replacement in `replaced_by`.
-- replaced_by: removed technology -> the mod's technology that took over its
--   unlocks.
--
-- Red, green, military and chemical (blue) science technologies are mapped;
-- production, utility and space science ones keep their costs and stay out
-- of reach until deeper floors exist.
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
    ["automation"] = {craft = "ttc-grinder", count = 1, after = {"ttc-reach-floor-2"}},
    -- Pollution builds up underground and draws biters: guns come early.
    ["military"] = {floor = 2},
    -- Power is no use without copper for the poles: it comes with the first
    -- copper-rich rock (floor 3). Its pipes and offshore pump come with
    -- floor 2 instead (prototypes/power.lua).
    ["steam-power"] = {discover = "ttc-copper-rich-rock"},
    ["logistics"] = {craft = "transport-belt", count = 10, after = {"ttc-first-iron"}},
    ["gate"] = {craft = "stone-wall", count = 100},

    -- Floor 3: copper and coal, the start of the green tier. Electronics
    -- keeps its base trigger, 10 copper plates.
    ["electronics"] = {after = {"ttc-reach-floor-3"}},
    ["radar"] = {floor = 3},
    ["toolbelt"] = {floor = 3},
    -- Red belts once 500 yellow ones have been made.
    ["logistics-2"] = {craft = "transport-belt", count = 200},
    -- No floor 9 yet: landfill stays out of reach for now.
    ["landfill"] = {floor = 9},
    ["repair-pack"] = {craft = "electronic-circuit", count = 50, after = {"electronics"}},
    -- Lamps take circuits: they come with them, not with the glass.
    ["lamp"] = {craft = "electronic-circuit", count = 25, after = {"electronics"}},
    ["fast-inserter"] = {craft = "electronic-circuit", count = 100, after = {"electronics"}},
    ["circuit-network"] = {craft = "electronic-circuit", count = 20, after = {"electronics"}},
    ["steel-processing"] = {floor = 3},
    -- With the power connector (prototypes/technologies.lua).
    ["electric-energy-distribution-1"] = {craft = "steel-plate", count = 10},

    -- Biter eggs turn up in floor 3's walls (and more in floor 4's): gun
    -- turrets come with the first copper, turret upgrades once there are a
    -- few turrets about.
    ["gun-turret"] = {craft = "copper-plate", count = 20, after = {"ttc-reach-floor-3"}},
    ["physical-projectile-damage-1"] = {kill = 50, prerequisites = {"gun-turret"}},
    ["weapon-shooting-speed-1"] = {kill = 50, prerequisites = {"gun-turret"}},

    -- Floor 4: sulfur and oil in the walls; the green tier completes.
    ["physical-projectile-damage-2"] = {kill = 250},
    ["weapon-shooting-speed-2"] = {kill = 250},
    ["heavy-armor"] = {craft = "steel-plate", count = 20},
    ["military-2"] = {craft = "steel-plate", count = 50},
    ["engine"] = {craft = "steel-plate", count = 100},
    ["solar-energy"] = {craft = "steel-plate", count = 100},
    ["advanced-material-processing"] = {craft = "steel-plate", count = 200},
    ["concrete"] = {craft = "stone-brick", count = 200},
    -- Its barrels are for floor 4's oil, though engines come with floor 3's
    -- steel.
    ["fluid-handling"] = {craft = "engine-unit", count = 10, after = {"ttc-reach-floor-4"}},
    ["automobilism"] = {craft = "engine-unit", count = 20},
    ["railway"] = {craft = "engine-unit", count = 50},
    ["automated-rail-transportation"] = {build = "locomotive"},
    ["fluid-wagon"] = {build = "cargo-wagon"},
    ["oil-gathering"] = {floor = 4},
    -- No wells to mine crude oil from: the separator's first oil.
    ["oil-processing"] = {craft_fluid = "crude-oil", amount = 100},
    ["flammables"] = {floor = 4},
    ["plastics"] = {floor = 4},
    ["sulfur-processing"] = {floor = 4},
    ["explosives"] = {craft = "sulfur", count = 50},
    ["cliff-explosives"] = {craft = "explosives", count = 50},
    ["stronger-explosives-1"] = {craft = "grenade", count = 50},
    ["advanced-circuit"] = {craft = "plastic-bar", count = 100},

    -- Floor 5: into the blue tier.
    ["battery"] = {floor = 5},
    ["electric-energy-accumulators"] = {floor = 5},
    ["modules"] = {floor = 5},
    ["speed-module"] = {floor = 5},
    ["efficiency-module"] = {floor = 5},
    ["productivity-module"] = {floor = 5},
    ["mining-productivity-1"] = {floor = 5},
    ["bulk-inserter"] = {floor = 5},
    ["inserter-capacity-bonus-1"] = {floor = 5},
    ["inserter-capacity-bonus-2"] = {floor = 5},
    ["modular-armor"] = {floor = 5},
    ["solar-panel-equipment"] = {floor = 5},
    ["night-vision-equipment"] = {floor = 5},
    ["belt-immunity-equipment"] = {floor = 5},
    ["battery-equipment"] = {floor = 5},

    -- Military tier (the military science pack is gone): floors 2 and 4
    -- and military crafting milestones.
    ["defender"] = {craft = "piercing-rounds-magazine", count = 200},
    ["follower-robot-count-1"] = {craft = "defender-capsule", count = 50},
    ["follower-robot-count-2"] = {craft = "defender-capsule", count = 150},
    ["energy-shield-equipment"] = {floor = 4},
    -- Poison and slowdown capsules, made with polluted air.
    ["military-3"] = {floor = 4},
    ["flamethrower"] = {floor = 4},
    ["refined-flammables-1"] = {craft = "flamethrower-ammo", count = 50},
    ["refined-flammables-2"] = {craft = "flamethrower-ammo", count = 200},
    ["land-mine"] = {craft = "explosives", count = 100},
    ["rocketry"] = {craft = "explosives", count = 200},
    ["physical-projectile-damage-3"] = {craft = "piercing-rounds-magazine", count = 300},
    ["physical-projectile-damage-4"] = {craft = "piercing-rounds-magazine", count = 1000},
    ["weapon-shooting-speed-3"] = {craft = "piercing-rounds-magazine", count = 300},
    ["weapon-shooting-speed-4"] = {craft = "piercing-rounds-magazine", count = 1000},
    ["stronger-explosives-2"] = {craft = "grenade", count = 200},

    -- Blue tier: blue crafting milestones from floor 4's oil and sulfur,
    -- and reaching floor 5.
    ["processing-unit"] = {craft = "advanced-circuit", count = 200},
    ["advanced-oil-processing"] = {craft = "plastic-bar", count = 500},
    ["lubricant"] = {craft_fluid = "heavy-oil", amount = 1000},
    ["electric-engine"] = {craft_fluid = "lubricant", amount = 1000},
    ["robotics"] = {craft = "electric-engine-unit", count = 50},
    ["construction-robotics"] = {craft = "flying-robot-frame", count = 20},
    ["logistic-robotics"] = {craft = "flying-robot-frame", count = 50},
    ["worker-robots-speed-1"] = {craft = "logistic-robot", count = 50},
    ["worker-robots-speed-2"] = {craft = "logistic-robot", count = 200},
    ["worker-robots-storage-1"] = {craft = "logistic-robot", count = 100},
    ["laser"] = {craft = "battery", count = 100},
    ["laser-turret"] = {craft = "battery", count = 300},
    ["low-density-structure"] = {craft = "steel-plate", count = 1000},
    -- The selector combinator takes advanced circuits.
    ["advanced-combinators"] = {craft = "advanced-circuit", count = 50},
    ["braking-force-1"] = {craft = "locomotive", count = 5},
    ["braking-force-2"] = {craft = "locomotive", count = 20},
    ["efficiency-module-2"] = {craft = "processing-unit", count = 100},
    ["productivity-module-2"] = {craft = "processing-unit", count = 100},
    ["speed-module-2"] = {craft = "processing-unit", count = 100},
    ["rocket-fuel"] = {craft = "solid-fuel", count = 100},
    ["nuclear-power"] = {craft = "uranium-235", count = 1},
    ["uranium-processing"] = {discover = "uranium-ore"},
    ["advanced-material-processing-2"] = {floor = 5},
    ["electric-energy-distribution-2"] = {floor = 5},
    ["inserter-capacity-bonus-3"] = {floor = 5},
    ["mining-productivity-2"] = {floor = 5},
    ["distractor"] = {floor = 5},
    ["tank"] = {floor = 5},
    ["explosive-rocketry"] = {floor = 5},
    ["follower-robot-count-3"] = {floor = 5},
    ["refined-flammables-3"] = {floor = 5},
    ["physical-projectile-damage-5"] = {floor = 5},
    ["weapon-shooting-speed-5"] = {floor = 5},
    ["stronger-explosives-3"] = {floor = 5},
    ["laser-shooting-speed-1"] = {floor = 5},
    ["laser-shooting-speed-2"] = {floor = 5},
    ["laser-shooting-speed-3"] = {floor = 5},
    ["laser-shooting-speed-4"] = {floor = 5},
    ["laser-weapons-damage-1"] = {floor = 5},
    ["laser-weapons-damage-2"] = {floor = 5},
    ["laser-weapons-damage-3"] = {floor = 5},
    ["laser-weapons-damage-4"] = {floor = 5},
    ["power-armor"] = {floor = 5},
    ["battery-mk2-equipment"] = {floor = 5},
    ["exoskeleton-equipment"] = {floor = 5},
    ["personal-roboport-equipment"] = {floor = 5},
    ["energy-shield-mk2-equipment"] = {floor = 5},
    ["discharge-defense-equipment"] = {floor = 5},
    ["personal-laser-defense-equipment"] = {floor = 5}
  }
}
