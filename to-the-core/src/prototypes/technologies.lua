-- Progression technologies. None are researched with science: the runtime
-- researches them when a shaft first reaches a floor (`reached_unlocks` in
-- shared/layers.lua) or a bore first digs up a resource (`unlocks`); a few
-- use the game's own crafting triggers instead. The floors chain into the trunk
-- of the tree; base technologies hang off them (prototypes/progression.lua).

local icons = "__to-the-core__/graphics/icons/"
local silo = require("shared.silo")

-- The silo's technologies: the rocket silo, with what each step takes in
-- the corner.
local function silo_icons(material, tint)
  return {
    {icon = "__base__/graphics/icons/rocket-silo.png", icon_size = 64},
    {icon = material, icon_size = 64, tint = tint, scale = 0.25, shift = {8, 8}}
  }
end

local technologies = {
  {
    name = "ttc-reach-floor-1",
    icon = icons .. "mk1-bore.png",
    recipes = {"ttc-mk1-bore", "ttc-glass", "ttc-resource-radar"}
  },
  {
    -- Only after the first bore: the first shaft's clay is what its bricks
    -- are made of, and heads made first could leave too little.
    name = "ttc-clay-drill-head",
    prerequisites = {"ttc-reach-floor-1"},
    icon = icons .. "clay-drill-head.png",
    recipes = {"ttc-unfired-clay-drill-head", "ttc-clay-drill-head"},
    trigger = {type = "craft-item", item = "ttc-mk1-bore", count = 1}
  },
  {
    -- Somewhere to keep the spoils: pots come once there's clay to spare for
    -- drill heads too.
    name = "ttc-clay-pot",
    prerequisites = {"ttc-clay-drill-head"},
    icon = icons .. "clay-pot.png",
    recipes = {"ttc-unfired-clay-pot", "ttc-clay-pot"},
    trigger = {type = "craft-item", item = "ttc-clay-drill-head", count = 1}
  },
  {
    -- A bore can't move itself, so a pusher has to be within reach of the
    -- first one.
    name = "ttc-burner-pusher",
    prerequisites = {"ttc-reach-floor-1"},
    icon = "__mobile-platforms__/graphics/icons/burner-pusher.png",
    recipes = {"ttc-burner-pusher"},
    trigger = {type = "craft-item", item = "ttc-mk1-bore", count = 1}
  },
  {
    name = "ttc-reach-floor-2",
    prerequisites = {"ttc-reach-floor-1"},
    icon = icons .. "grinder.png",
    recipes = {"ttc-resource-radar-2"}
  },
  {
    -- Belts, inserters and iron teeth for clay heads are made of iron: they
    -- wait for the first plate.
    name = "ttc-first-iron",
    prerequisites = {"ttc-iron-discovery"},
    icon = "__base__/graphics/icons/iron-plate.png",
    recipes = {"transport-belt", "burner-inserter", "ttc-iron-tipped-clay-drill-head"},
    trigger = {type = "craft-item", item = "iron-plate", count = 1}
  },
  {
    name = "ttc-firearms",
    prerequisites = {"ttc-first-iron"},
    icon = "__base__/graphics/icons/firearm-magazine.png",
    -- Military 0: ammunition, armour and walls.
    recipes = {"firearm-magazine", "light-armor", "stone-wall"},
    trigger = {type = "craft-item", item = "iron-plate", count = 20}
  },
  {
    -- In case biters (or anything else) take the core drill: a new one, for
    -- any floor. In practice floor 3's iron pays for it, but it's there on
    -- floor 2 already.
    name = "ttc-core-drill-plans",
    prerequisites = {"ttc-first-iron"},
    icon = icons .. "core-drill.png",
    recipes = {"ttc-core-drill"},
    trigger = {type = "craft-item", item = "iron-plate", count = 2000}
  },
  {
    -- Dust only piles up once there's more than one grinder at work.
    name = "ttc-winnower",
    prerequisites = {"ttc-iron-discovery"},
    icon = icons .. "winnower.png",
    recipes = {"ttc-winnower"},
    trigger = {type = "craft-item", item = "ttc-grinder", count = 2}
  },
  {
    -- Pipes, the offshore pump and the floor pipe on floor 2, not with steam
    -- power (prototypes/power.lua moves them here): the shaft to floor 3
    -- needs water piped down to the core drill.
    name = "ttc-water-pipes",
    prerequisites = {"ttc-first-iron"},
    icon = "__base__/graphics/icons/offshore-pump.png",
    recipes = {},
    trigger = {type = "craft-item", item = "iron-plate", count = 50}
  },
  {
    -- Some way into floor 2, with belts everywhere: splitters, though they
    -- take circuits, so they wait for floor 3's copper
    -- (prototypes/power.lua moves the unlock here from logistics).
    name = "ttc-splitter",
    prerequisites = {"logistics"},
    icon = "__base__/graphics/icons/splitter.png",
    recipes = {},
    trigger = {type = "craft-item", item = "transport-belt", count = 50}
  },
  {
    -- Crushing veins (a tunnel bore's wall panel), once there's copper to
    -- spare (runtime/bore.lua checks it).
    name = "ttc-vein-crushing",
    prerequisites = {"steam-power"},
    icon = icons .. "steel-drill-head.png",
    recipes = {},
    effects = {{type = "nothing", effect_description = {"technology-effect.ttc-vein-crushing"},
      icon = icons .. "steel-drill-head.png", icon_size = 64}},
    trigger = {type = "craft-item", item = "copper-plate", count = 100}
  },
  {
    -- For building out a platform that has got some size to it, and taking
    -- apart what's in its way. They're electric: they come with power.
    name = "ttc-builder-inserter",
    prerequisites = {"automation", "electronics", "steam-power"},
    icon = "__base__/graphics/icons/burner-inserter.png",
    recipes = {"ttc-builder-inserter", "ttc-deconstructor-inserter"},
    trigger = {type = "craft-item", item = "ttc-mobile-floor", count = 10}
  },
  {
    -- The first iron-rich rock dug up (`unlocks` in shared/layers.lua): the
    -- core drill brings some up on floor 1, digging the shaft to floor 2.
    -- Sorting it, and grinders to get more of its iron out.
    name = "ttc-iron-discovery",
    prerequisites = {"ttc-reach-floor-1"},
    icon = "__base__/graphics/icons/iron-ore.png",
    recipes = {"ttc-sort-iron-rich-rock", "ttc-grinder", "ttc-iron-plate-from-granules"}
  },
  -- Drill heads come floor by floor: clay heads from floor 1, iron heads from
  -- floor 2 (where clay heads from floor 1 still do most of the digging),
  -- reinforced from floor 4, depleted uranium ones with uranium processing
  -- (floor 5).
  {
    -- Floor 5's radar waits for its circuits too. Floor 4 has no veins to
    -- find.
    name = "ttc-resource-radar-5",
    icons = require("prototypes.radar").icons(5),
    prerequisites = {"ttc-reach-floor-5", "processing-unit"},
    recipes = {"ttc-resource-radar-5"},
    trigger = {type = "craft-item", item = "processing-unit", count = 10}
  },
  {
    name = "ttc-reach-floor-3",
    prerequisites = {"ttc-reach-floor-2"},
    icon = icons .. "core-drill.png",
    recipes = {"ttc-resource-radar-3"}
  },
  {
    -- Ore through the grinders: more plates from it than smelting gets
    -- (prototypes/grinding.lua), once there are plates of both coming
    -- (shared/progression.lua).
    name = "ttc-ore-grinding",
    prerequisites = {"steam-power"},
    icon = icons .. "iron-granules.png",
    recipes = {"ttc-grind-iron-ore", "ttc-grind-copper-ore"}
  },
  {
    -- Floor 5's rare earths, once the first rock is dug up
    -- (shared/progression.lua): leached with sulfuric acid and light oil,
    -- reduced to neodymium, made into magnets (prototypes/rare_earths.lua).
    name = "ttc-rare-earth-processing",
    prerequisites = {"ttc-reach-floor-5", "sulfur-processing", "advanced-oil-processing"},
    icon = icons .. "magnet.png",
    recipes = {"ttc-rare-earth-oxide", "ttc-neodymium", "ttc-magnet"}
  },
  {
    -- Electricity for machines: the first steam engine. Takes over automation
    -- 2, which is out of the tree (shared/progression.lua).
    name = "ttc-electric-machinery",
    prerequisites = {"steam-power", "electronics", "steel-processing"},
    icon = icons .. "electric-grinder.png",
    recipes = {"ttc-electric-grinder", "ttc-mk2-bore", "assembling-machine-2", "ttc-rotator", "ttc-drilling-mud"},
    trigger = {type = "craft-item", item = "steam-engine", count = 1}
  },
  {
    -- Belts out of the bores (runtime/unloader.lua), once there are a few
    -- electric bores to keep up with.
    name = "ttc-bore-unloader",
    prerequisites = {"ttc-electric-machinery"},
    icon = "__base__/graphics/icons/fast-loader.png",
    recipes = {"ttc-bore-unloader"},
    trigger = {type = "craft-item", item = "ttc-mk2-bore", count = 4}
  },
  {
    -- Air handling (runtime/pollution.lua): surface air pumped down through
    -- floor pipes, swapped for polluted air and let out up top. Comes once
    -- there are floor pipes to carry it.
    name = "ttc-ventilation",
    prerequisites = {"ttc-electric-machinery", "ttc-water-pipes"},
    icon = icons .. "air-pump.png",
    recipes = {"ttc-air-pump", "ttc-pump-air", "ttc-air-exchanger", "ttc-exchange-air", "ttc-air-discharge"},
    trigger = {type = "craft-item", item = "ttc-pipe-down", count = 4}
  },
  {
    -- Researched halfway down the shaft to floor 4 (`unlocks` in the shaft
    -- config, shared/layers.lua).
    -- Named for the manhole it once unlocked (saves keep it researched).
    name = "ttc-manhole",
    prerequisites = {"ttc-reach-floor-3"},
    icon = icons .. "manhole.png",
    recipes = {"ttc-hole-drill", "ttc-scaffolding", "ttc-stairs", "ttc-landing-pad"}
  },
  {
    name = "ttc-reach-floor-4",
    prerequisites = {"ttc-reach-floor-3"},
    icon = icons .. "reinforced-drill-head.png",
    recipes = {}
  },
  {
    -- The way out, marked well before it can be built: the silo goes down
    -- to floor 6, so floors 5 and 6 are dug with it in mind (SILO.md).
    name = "ttc-silo-survey",
    prerequisites = {"ttc-reach-floor-4", "ttc-manhole", "circuit-network"},
    icon = "__base__/graphics/icons/rocket-silo.png",
    recipes = {"ttc-silo-stake"},
    -- Surveying is measuring: a laser ranger for each corner of the shaft.
    trigger = {type = "craft-item", item = "ttc-laser-ranger", count = 4}
  },
  -- The rocket silo in four stages (SILO.md), named "Rocket silo 1/4" to
  -- "4/4" so the tree reads as one build: the survey, then the shaft and its
  -- lining (once a level is broken through), then one technology per level,
  -- side by side after the lining, in any order: that level's fit-out. The
  -- last, once every level is fitted out, is the base game's rocket silo
  -- technology (shared/progression.lua): the rocket segments and the rocket.
  {
    name = silo.lining,
    prerequisites = {silo.survey, "concrete"},
    icons = silo_icons("__base__/graphics/icons/refined-concrete.png"),
    recipes = silo.technology_recipes(silo.lining)
  },
  {
    name = "ttc-silo-launch",
    prerequisites = {silo.lining, "low-density-structure", "electric-engine"},
    icons = silo_icons("__base__/graphics/icons/low-density-structure.png"),
    recipes = silo.technology_recipes("ttc-silo-launch"),
    trigger = {type = "craft-item", item = "low-density-structure", count = 100}
  },
  {
    name = "ttc-silo-guidance",
    prerequisites = {silo.lining, "processing-unit", "electric-engine"},
    icons = silo_icons("__base__/graphics/icons/processing-unit.png"),
    recipes = silo.technology_recipes("ttc-silo-guidance"),
    trigger = {type = "craft-item", item = "processing-unit", count = 100}
  },
  {
    name = "ttc-silo-upper-stage",
    prerequisites = {silo.lining, "rocket-fuel", "low-density-structure", "fluid-handling"},
    icons = silo_icons("__base__/graphics/icons/rocket-fuel.png"),
    recipes = silo.technology_recipes("ttc-silo-upper-stage"),
    trigger = {type = "craft-item", item = "rocket-fuel", count = 100}
  },
  {
    name = "ttc-silo-interstage",
    prerequisites = {silo.lining, "explosives", "electric-engine"},
    icons = silo_icons("__base__/graphics/icons/explosives.png"),
    recipes = silo.technology_recipes("ttc-silo-interstage"),
    trigger = {type = "craft-item", item = "explosives", count = 100}
  },
  {
    name = "ttc-silo-fuel-tank",
    prerequisites = {silo.lining, "rocket-fuel", "fluid-handling"},
    icons = silo_icons("__base__/graphics/icons/storage-tank.png"),
    recipes = silo.technology_recipes("ttc-silo-fuel-tank"),
    trigger = {type = "craft-item", item = "storage-tank", count = 20}
  },
  {
    name = "ttc-silo-oxidizer",
    prerequisites = {silo.lining, "oil-processing", "low-density-structure", "fluid-handling"},
    icons = silo_icons("__base__/graphics/icons/fluid/water.png", {r = 0.55, g = 1, b = 0.85}),
    recipes = silo.technology_recipes("ttc-silo-oxidizer"),
    trigger = {type = "craft-fluid", fluid = "ttc-coolant", amount = 20000}
  },
  {
    name = "ttc-silo-engines",
    prerequisites = {silo.lining, "engine", "processing-unit", "low-density-structure", "fluid-handling"},
    icons = silo_icons("__base__/graphics/icons/engine-unit.png"),
    recipes = silo.technology_recipes("ttc-silo-engines"),
    trigger = {type = "craft-item", item = "engine-unit", count = 200}
  },
  {
    name = "ttc-reach-floor-5",
    prerequisites = {"ttc-reach-floor-4"},
    icon = icons .. "depleted-uranium-drill-head.png",
    recipes = {}
  },
  {
    -- Radiation shielding for the modular armor's grid
    -- (prototypes/shielding_equipment.lua), once low density structures are
    -- being made: the surface becomes somewhere to stay.
    name = "ttc-passive-radiation-shielding",
    prerequisites = {"modular-armor", "low-density-structure"},
    icon = icons .. "passive-radiation-shielding.png",
    recipes = {"ttc-passive-radiation-shielding"},
    trigger = {type = "craft-item", item = "low-density-structure", count = 10}
  },
  {
    -- One powered module does what five passive ones do, and more.
    name = "ttc-active-radiation-shielding",
    prerequisites = {"ttc-passive-radiation-shielding", "processing-unit"},
    icon = icons .. "active-radiation-shielding.png",
    recipes = {"ttc-active-radiation-shielding"},
    trigger = {type = "craft-item", item = "ttc-passive-radiation-shielding", count = 5}
  },
  {
    -- The deepest floor, for now: geothermal power from its magma, gas from
    -- its fissures.
    name = "ttc-reach-floor-6",
    prerequisites = {"ttc-reach-floor-5"},
    icon = icons .. "core-drill.png",
    recipes = {"ttc-magma-tap", "heat-pipe", "heat-exchanger", "steam-turbine", "ttc-gas-extractor",
      "ttc-resource-radar-6"}
  }
}

for index, technology in ipairs(technologies) do
  local effects = technology.effects or {}
  for _, recipe in ipairs(technology.recipes) do
    effects[#effects + 1] = {type = "unlock-recipe", recipe = recipe}
  end
  data:extend({
    {
      type = "technology",
      name = technology.name,
      -- Named outright: the game reads a name ending in -N as level N of a
      -- series, named and described as ttc-reach-floor plus " N",
      -- like military-2.
      localised_name = {"technology-name." .. technology.name},
      localised_description = {"technology-description." .. technology.name},
      icon = technology.icon,
      icons = technology.icons,
      icon_size = 64,
      prerequisites = technology.prerequisites,
      effects = effects,
      research_trigger = technology.trigger or {
        type = "scripted",
        trigger_description = {"ttc-trigger." .. technology.name},
        icon = technology.icon,
        icons = technology.icons,
        icon_size = 64
      },
      order = string.format("a-%02d", index)
    }
  })
end

-- There are no oil wells: no pumpjacks.
do
  local kept = {}
  for _, effect in ipairs(data.raw.technology["oil-gathering"].effects) do
    if not (effect.type == "unlock-recipe" and effect.recipe == "pumpjack") then
      kept[#kept + 1] = effect
    end
  end
  data.raw.technology["oil-gathering"].effects = kept
end

-- Automation 2 is out of the tree; its assembling machine 2 comes with
-- electric machinery, so a save that had it researched doesn't keep it.
data.raw.technology["automation-2"].effects = {}
-- The same for walls, which come with military 0 (ttc-firearms).
data.raw.technology["stone-wall"].effects = {}

-- Mining productivity also adds to veins' drops (runtime/wear.lua): say so.
for name, technology in pairs(data.raw.technology) do
  if name:find("^mining%-productivity") then
    technology.localised_description = {"technology-description.ttc-mining-productivity"}
  end
end

-- Enabled from the start in the base game; here they come with iron
-- (ttc-first-iron, ttc-firearms). The burner mining drill stays, but never
-- unlocks: there is no ore to mine.
for _, name in ipairs({"transport-belt", "burner-inserter", "firearm-magazine", "light-armor", "burner-mining-drill"}) do
  data.raw.recipe[name].enabled = false
end

-- Unlocks added to base technologies. The Mk3 bore needs bore coolant: first
-- made with petroleum gas, so it comes with oil processing; lubricant makes
-- it cheaper later.
for technology, recipes in pairs({
  ["oil-processing"] = {"ttc-mk3-bore", "ttc-coolant-from-petroleum"},
  -- Oil comes from floor 4's oily rock, not from wells.
  ["oil-gathering"] = {"ttc-oil-separator", "ttc-separate-oil-sand"},
  ["lubricant"] = {"ttc-coolant-from-lubricant"},
  -- An electric fan for the winnower.
  ["electric-engine"] = {"ttc-electric-duster"},
  -- Floor 5's uranium-238 tips the heads that dig floor 6.
  ["uranium-processing"] = {"ttc-depleted-uranium-drill-head"},
  -- Steel heads (ttc-iron-drill-head) take circuits and sticks: they come
  -- with electronics, on floor 3, sticks and all.
  ["electronics"] = {"ttc-electric-pusher", "ttc-iron-drill-head", "iron-stick"},
  -- Mobile Platforms' laser ranger: only of use with wires.
  ["circuit-network"] = {"ttc-laser-ranger"},
  ["electric-energy-distribution-1"] = {"ttc-power-connector"},
  -- With the first grinder (shared/progression.lua), the first thing to
  -- pollute underground: vents, and a monitor to watch the air.
  ["automation"] = {"ttc-mobile-floor", "ttc-air-vent", "ttc-pollution-monitor"},
  -- Copper (steam power comes with the first copper-rich rock): its
  -- granules into plates, and low pipes, which take copper.
  ["steam-power"] = {"ttc-copper-plate-from-granules", "ttc-low-pipe", "ttc-low-pipe-riser"},
  -- Reinforced heads take advanced circuits (and steel and sulfur).
  ["advanced-circuit"] = {"ttc-reinforced-drill-head"}
}) do
  for _, recipe in ipairs(recipes) do
    table.insert(data.raw.technology[technology].effects, {type = "unlock-recipe", recipe = recipe})
  end
end

