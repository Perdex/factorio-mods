-- Progression technologies. None are researched with science: the runtime
-- researches them when a shaft first reaches a floor (`reached_unlocks` in
-- shared/layers.lua) or a bore first digs up a resource (`unlocks`); a few
-- use the game's own crafting triggers instead. The floors chain into the trunk
-- of the tree; base technologies hang off them (prototypes/progression.lua).

local icons = "__to-the-core__/graphics/icons/"
local technologies = {
  {
    name = "ttc-reach-floor-1",
    icon = icons .. "mk1-bore.png",
    recipes = {"ttc-mk1-bore", "ttc-glass"}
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
    -- A bore can't move itself, so a pusher has to be within reach of the
    -- first one.
    name = "ttc-burner-pusher",
    prerequisites = {"ttc-reach-floor-1"},
    icon = icons .. "burner-pusher.png",
    recipes = {"ttc-burner-pusher"},
    trigger = {type = "craft-item", item = "ttc-mk1-bore", count = 1}
  },
  {
    name = "ttc-reach-floor-2",
    prerequisites = {"ttc-reach-floor-1"},
    icon = icons .. "grinder.png",
    -- Iron heads come with the iron, but floor 2's walls don't pay for them:
    -- worth it for finding veins, not for digging out room.
    recipes = {"ttc-grinder", "ttc-sort-iron-rich-rock", "ttc-iron-plate-from-granules", "ttc-iron-drill-head",
      "ttc-mobile-floor"}
  },
  {
    -- Dust only piles up once there's more than one grinder at work.
    name = "ttc-winnower",
    prerequisites = {"ttc-reach-floor-2"},
    icon = icons .. "winnower.png",
    recipes = {"ttc-winnower"},
    trigger = {type = "craft-item", item = "ttc-grinder", count = 2}
  },
  {
    -- For building out a platform that has got some size to it.
    name = "ttc-builder-inserter",
    prerequisites = {"ttc-reach-floor-2"},
    icon = "__base__/graphics/icons/burner-inserter.png",
    recipes = {"ttc-builder-inserter"},
    trigger = {type = "craft-item", item = "ttc-mobile-floor", count = 10}
  },
  {
    name = "ttc-iron-discovery",
    prerequisites = {"ttc-reach-floor-2"},
    icon = "__base__/graphics/icons/iron-ore.png",
    recipes = {"ttc-mk2-bore"}
  },
  -- Drill heads come floor by floor: clay heads from floor 1, iron heads from
  -- floor 2 (where clay heads from floor 1 still do most of the digging),
  -- reinforced from floor 4, hardened from floor 5 and carbide from floor 6.
  {
    name = "ttc-reach-floor-3",
    prerequisites = {"ttc-reach-floor-2"},
    icon = icons .. "core-drill.png",
    recipes = {"ttc-sort-copper-rich-rock", "ttc-copper-plate-from-granules"}
  },
  {
    -- Researched halfway down the shaft to floor 4 (`unlocks` in the shaft
    -- config, shared/layers.lua).
    name = "ttc-manhole",
    prerequisites = {"ttc-reach-floor-3"},
    icon = icons .. "manhole.png",
    recipes = {"ttc-manhole"}
  },
  {
    name = "ttc-reach-floor-4",
    prerequisites = {"ttc-reach-floor-3"},
    icon = icons .. "reinforced-drill-head.png",
    recipes = {"ttc-power-connector", "ttc-reinforced-drill-head"}
  },
  {
    name = "ttc-reach-floor-5",
    prerequisites = {"ttc-reach-floor-4"},
    icon = icons .. "hardened-drill-head.png",
    recipes = {"ttc-hardened-drill-head"}
  },
  {
    -- There is no floor 6 yet: out of reach for now.
    name = "ttc-reach-floor-6",
    prerequisites = {"ttc-reach-floor-5"},
    icon = icons .. "carbide-drill-head.png",
    recipes = {"ttc-carbide-drill-head"}
  }
}

for index, technology in ipairs(technologies) do
  local effects = {}
  for _, recipe in ipairs(technology.recipes) do
    effects[#effects + 1] = {type = "unlock-recipe", recipe = recipe}
  end
  data:extend({
    {
      type = "technology",
      name = technology.name,
      icon = technology.icon,
      icon_size = 64,
      prerequisites = technology.prerequisites,
      effects = effects,
      research_trigger = technology.trigger or {
        type = "scripted",
        trigger_description = {"ttc-trigger." .. technology.name},
        icon = technology.icon,
        icon_size = 64
      },
      order = string.format("a-%02d", index)
    }
  })
end

-- The Mk3 bore needs bore coolant: first made with petroleum gas, so it comes
-- with oil processing; lubricant makes it cheaper later.
for technology, recipes in pairs({
  ["oil-processing"] = {"ttc-mk3-bore", "ttc-coolant-from-petroleum"},
  ["lubricant"] = {"ttc-coolant-from-lubricant"},
  ["electronics"] = {"ttc-electric-pusher"}
}) do
  for _, recipe in ipairs(recipes) do
    table.insert(data.raw.technology[technology].effects, {type = "unlock-recipe", recipe = recipe})
  end
end

