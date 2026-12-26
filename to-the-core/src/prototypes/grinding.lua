-- Getting rid of rock: grinders crush stone to gravel, gravel to sand and sand
-- to dust, each step turning 3 items into 2 and taking three times as long,
-- so the later steps need many more grinders. Winnowers, which only work under open sky,
-- let the wind carry the dust away. Sprites from tools/grinding_gfx.py; the
-- grinders' from tools/blender/grinder.py and the winnower's from
-- tools/blender/winnower.py, 32 frames.
local graphics = "__to-the-core__/graphics/"
local bore = require("shared.bore")
local burner_drill = data.raw["mining-drill"]["burner-mining-drill"]

local function animation(name, width, height, shift, frames)
  return {
    filename = graphics .. "entities/" .. name .. ".png",
    width = width,
    height = height,
    frame_count = frames or 8,
    line_length = 8,
    animation_speed = 0.25,
    scale = 0.5,
    shift = shift
  }
end

-- With a shadow layer; `frames` (8 if left out), 8 a row.
local function shaded_animation(name, width, height, shift, frames)
  return {
    layers = {
      animation(name, width, height, shift, frames),
      {
        filename = graphics .. "entities/" .. name .. "-shadow.png",
        width = width,
        height = height,
        frame_count = 1,
        repeat_count = frames or 8,
        scale = 0.5,
        shift = shift,
        draw_as_shadow = true
      }
    }
  }
end


local function machine(name, size, extra)
  local half = size / 2
  local entity = {
    type = "furnace",
    name = name,
    icon = graphics .. "icons/" .. name:gsub("^ttc%-", "") .. ".png",
    icon_size = 64,
    flags = {"placeable-neutral", "placeable-player", "player-creation"},
    minable = {mining_time = 0.5, result = name},
    max_health = 250,
    corpse = "medium-remnants",
    collision_box = {{-half + 0.1, -half + 0.1}, {half - 0.1, half - 0.1}},
    selection_box = {{-half, -half}, {half, half}},
    source_inventory_size = 1,
    result_inventory_size = 1,
    crafting_speed = 1,
    module_slots = 0,
    allowed_effects = {},
    impact_category = "stone"
  }
  for key, value in pairs(extra) do
    entity[key] = value
  end
  if extra.icons then
    entity.icon = nil
  end
  -- Developer mode (shared/developer.lua): twice as fast.
  if require("shared.developer") then
    entity.crafting_speed = entity.crafting_speed * 2
  end
  return entity
end

local function item(name, order)
  return {
    type = "item",
    name = name,
    icon = graphics .. "icons/" .. name:gsub("^ttc%-", "") .. ".png",
    icon_size = 64,
    subgroup = "ttc-processing",
    order = order,
    place_result = name,
    stack_size = 20
  }
end

local function recipe(name, category, time, ingredient, result)
  return {
    type = "recipe",
    name = name,
    categories = {category},
    enabled = true,
    hide_from_player_crafting = true,
    allow_decomposition = false,
    energy_required = time,
    ingredients = {{type = "item", name = ingredient, amount = 3}},
    results = result and {{type = "item", name = result, amount = 2}} or {},
    -- With nothing coming out, the recipe needs its own icon.
    icon = not result and graphics .. "icons/dust.png" or nil,
    icon_size = not result and 64 or nil
  }
end

local function building_recipe(name, ingredients)
  local result = {
    type = "recipe",
    name = name,
    categories = {"crafting"},
    enabled = false,
    energy_required = 5,
    ingredients = {},
    results = {{type = "item", name = name, amount = 1}}
  }
  for _, ingredient in ipairs(ingredients) do
    result.ingredients[#result.ingredients + 1] = {type = "item", name = ingredient[1], amount = ingredient[2]}
  end
  return result
end

local electric_item = item("ttc-electric-grinder", "f[grinding]-b[electric-grinder]")

-- The winnower: a Dutch windmill (tools/blender/winnower.py), its sails
-- turning, so its shadow turns with them.
local winnower_animation = {
  layers = {
    animation("winnower", 576, 384, {0, -1.2}, 32),
    {
      filename = graphics .. "entities/winnower-shadow.png",
      width = 576,
      height = 384,
      frame_count = 32,
      line_length = 8,
      scale = 0.5,
      shift = {0, -1.2},
      draw_as_shadow = true
    }
  }
}
for _, layer in ipairs(winnower_animation.layers) do
  layer.animation_speed = 0.4
end

-- The dust the winnower blows out of its horn: the game's smoke, in the
-- dust's colour, shorter-lived. Smoke needs a burner or fluid energy source,
-- which the winnower (wind) has not, so runtime/winnower.lua makes a puff
-- at the horn's mouth (tools/blender/winnower.py's HORN_MOUTH) while it
-- works; the puff's only effect is the dust, blown up to the sky.
local dust_smoke = table.deepcopy(data.raw["trivial-smoke"]["smoke"])
dust_smoke.name = "ttc-winnower-dust"
dust_smoke.color = {r = 0.62, g = 0.55, b = 0.42, a = 0.5}
dust_smoke.duration = 200
dust_smoke.fade_in_duration = 10
dust_smoke.fade_away_duration = 140
dust_smoke.spread_duration = 200
dust_smoke.start_scale = 0.3
dust_smoke.end_scale = 1.4
dust_smoke.movement_slow_down_factor = 0.985
data:extend({
  dust_smoke,
  {
    type = "explosion",
    name = "ttc-winnower-dust-puff",
    hidden = true,
    flags = {"not-on-map", "placeable-off-grid"},
    animations = {{filename = "__core__/graphics/empty.png", width = 1, height = 1, frame_count = 1}},
    created_effect = {
      type = "direct",
      action_delivery = {
        type = "instant",
        source_effects = {
          {
            type = "create-trivial-smoke",
            smoke_name = "ttc-winnower-dust",
            -- Up the screen is up to the sky; the wind takes it from there.
            speed = {0, -0.045},
            speed_multiplier = 1,
            speed_multiplier_deviation = 0.3,
            offset_deviation = {{-0.12, -0.06}, {0.12, 0.06}},
            starting_frame_deviation = 30
          }
        }
      }
    }
  }
})

-- The electric duster: for now the winnower's old look (a brick platform
-- with a sweeper, tools/grinding_gfx.py), tinted, its sweeper turning faster.
local duster_tint = {r = 0.7, g = 0.8, b = 1}
local duster_icons = {{icon = graphics .. "icons/electric-duster.png", icon_size = 64, tint = duster_tint}}
local duster_animation = shaded_animation("electric-duster", 384, 320, {0, -1})
duster_animation.layers[1].tint = duster_tint
for _, layer in ipairs(duster_animation.layers) do
  layer.animation_speed = 1
end
local duster_item = item("ttc-electric-duster", "f[grinding]-d[electric-duster]")
duster_item.icon = nil
duster_item.icon_size = nil
duster_item.icons = duster_icons

data:extend({
  {type = "recipe-category", name = "ttc-grinding"},
  {type = "recipe-category", name = "ttc-winnowing"},

  -- Each step 3:2 and three times slower than the one before; winnowing
  -- half again as long as sand grinding. A stone grinder needs 2 gravel
  -- grinders, 4 sand grinders and 4 winnowers behind it.
  recipe("ttc-grind-stone", "ttc-grinding", 1, "stone", "ttc-gravel"),
  recipe("ttc-grind-gravel", "ttc-grinding", 3, "ttc-gravel", "ttc-sand"),
  recipe("ttc-grind-sand", "ttc-grinding", 9, "ttc-sand", "ttc-dust"),
  recipe("ttc-winnow-dust", "ttc-winnowing", 13.5, "ttc-dust", nil),
  machine("ttc-grinder", 2, {
    crafting_categories = {"ttc-grinding"},
    -- Built over by the electric grinder, its contents kept.
    fast_replaceable_group = "ttc-grinder",
    next_upgrade = "ttc-electric-grinder",
    -- Gravel and granules from metal-rich rock, room to spare.
    result_inventory_size = 3,
    energy_usage = "90kW",
    energy_source = {
      type = "burner",
      fuel_categories = {"chemical"},
      effectivity = 1,
      fuel_inventory_size = 1,
      emissions_per_minute = {pollution = 4},
      -- Out of the engine house's chimney (tools/blender/grinder.py: at
      -- 0.82, -0.82, its top 1.8 up).
      smoke = {{name = "smoke", position = {0.82, -0.82 - 0.7 * 1.8}, deviation = {0.05, 0.05}, frequency = 5,
        starting_vertical_speed = 0.08, starting_frame_deviation = 60}}
    },
    graphics_set = {animation = shaded_animation("grinder", 256, 256, {0, -0.5}, 32)},
    drawing_box_vertical_extension = 0.5,
    working_sound = burner_drill and burner_drill.working_sound
  }),
  -- Twice as fast, on electricity (electric machinery: the first steam
  -- engine): a motor where the firebox was.
  machine("ttc-electric-grinder", 2, {
    crafting_categories = {"ttc-grinding"},
    fast_replaceable_group = "ttc-grinder",
    crafting_speed = 2,
    result_inventory_size = 3,
    -- Modules as in the bores: speed, efficiency, pollution.
    module_slots = 2,
    allowed_effects = bore.module_effects,
    energy_usage = "150kW",
    energy_source = {
      type = "electric",
      usage_priority = "secondary-input",
      emissions_per_minute = {pollution = 2}
    },
    graphics_set = {animation = shaded_animation("electric-grinder", 256, 256, {0, -0.5}, 32)},
    drawing_box_vertical_extension = 0.5,
    working_sound = burner_drill and burner_drill.working_sound
  }),
  -- Runs on the wind: no fuel, but only under open sky (runtime/init.lua).
  machine("ttc-winnower", 3, {
    crafting_categories = {"ttc-winnowing"},
    -- Built over by the electric duster, its contents kept.
    fast_replaceable_group = "ttc-winnower",
    next_upgrade = "ttc-electric-duster",
    energy_usage = "1kW",
    energy_source = {type = "void"},
    graphics_set = {animation = winnower_animation},
    -- The sails reach well above it.
    drawing_box_vertical_extension = 2.5,
    impact_category = "stone"
  }),
  -- The winnower with an electric fan: ten times as fast, on electricity,
  -- still only under open sky.
  machine("ttc-electric-duster", 3, {
    icons = duster_icons,
    crafting_categories = {"ttc-winnowing"},
    fast_replaceable_group = "ttc-winnower",
    crafting_speed = 10,
    energy_usage = "300kW",
    energy_source = {
      type = "electric",
      usage_priority = "secondary-input",
      emissions_per_minute = {pollution = 1}
    },
    graphics_set = {animation = duster_animation},
    drawing_box_vertical_extension = 1,
    impact_category = "metal"
  }),
  item("ttc-grinder", "f[grinding]-a[grinder]"),
  item("ttc-winnower", "f[grinding]-c[winnower]"),
  electric_item,
  duster_item,
  building_recipe("ttc-grinder", {{"iron-plate", 10}, {"iron-gear-wheel", 10}, {"stone", 20}, {"stone-brick", 5}}),
  building_recipe("ttc-electric-grinder",
    {{"ttc-grinder", 1}, {"electronic-circuit", 5}, {"iron-gear-wheel", 10}, {"steel-plate", 5}}),
  building_recipe("ttc-winnower", {{"stone-brick", 20}, {"iron-gear-wheel", 10}, {"iron-plate", 5}}),
  -- A winnower with an electric fan: ten times as fast (electric engines).
  building_recipe("ttc-electric-duster",
    {{"ttc-winnower", 1}, {"electric-engine-unit", 1}, {"steel-plate", 10}, {"advanced-circuit", 1}})
})

-- No icon of its own yet: only the tinted one.
data.raw.furnace["ttc-electric-duster"].icon = nil

-- Metal-rich rock grinds to gravel, shaking out granules of its metal.
for _, metal in ipairs({"iron", "copper"}) do
  data:extend({
    {
      type = "recipe",
      name = "ttc-grind-" .. metal .. "-rich-rock",
      categories = {"ttc-grinding"},
      enabled = true,
      hide_from_player_crafting = true,
      allow_decomposition = false,
      energy_required = 1,
      ingredients = {{type = "item", name = "ttc-" .. metal .. "-rich-rock", amount = 1}},
      results = {
        {type = "item", name = "ttc-gravel", amount = 1},
        {type = "item", name = "ttc-" .. metal .. "-granules", amount = 1, independent_probability = 0.8}
      },
      main_product = "ttc-gravel",
      icon = graphics .. "icons/" .. metal .. "-rich-rock.png",
      icon_size = 64
    }
  })
end

-- Ore from floor 3's veins on, ground (ore grinding): five granules, a plate
-- and a quarter, where smelting it gives one.
for _, metal in ipairs({"iron", "copper"}) do
  data:extend({
    {
      type = "recipe",
      name = "ttc-grind-" .. metal .. "-ore",
      categories = {"ttc-grinding"},
      enabled = false,
      hide_from_player_crafting = true,
      allow_decomposition = false,
      energy_required = 3.2,
      ingredients = {{type = "item", name = metal .. "-ore", amount = 1}},
      results = {{type = "item", name = "ttc-" .. metal .. "-granules", amount = 5}},
      icon = "__base__/graphics/icons/" .. metal .. "-ore.png",
      icon_size = 64
    }
  })
end

-- Floor 4's oily rock grinds to gravel and oil sand; the oil separator, an
-- electric 3x3 machine with a pipe out to the north, splits the sand from
-- its crude oil. Sprites from tools/blender/oil_separator.py, 32 frames.
local base_assembler = data.raw["assembling-machine"]["assembling-machine-2"]
local separator_animation = shaded_animation("oil-separator", 384, 320, {0, -1}, 32)
data:extend({
  {
    type = "recipe",
    name = "ttc-grind-oily-rock",
    categories = {"ttc-grinding"},
    enabled = true,
    hide_from_player_crafting = true,
    allow_decomposition = false,
    energy_required = 1,
    ingredients = {{type = "item", name = "ttc-oily-rock", amount = 1}},
    results = {
      {type = "item", name = "ttc-gravel", amount = 1},
      {type = "item", name = "ttc-oil-sand", amount = 1, independent_probability = 0.8}
    },
    main_product = "ttc-gravel",
    icon = graphics .. "icons/oily-rock.png",
    icon_size = 64
  },
  {type = "recipe-category", name = "ttc-oil-separation"},
  {
    type = "recipe",
    name = "ttc-separate-oil-sand",
    categories = {"ttc-oil-separation"},
    enabled = false,
    allow_decomposition = false,
    energy_required = 2,
    ingredients = {{type = "item", name = "ttc-oil-sand", amount = 1}},
    results = {
      {type = "fluid", name = "crude-oil", amount = 100},
      {type = "item", name = "ttc-sand", amount = 1}
    },
    main_product = "crude-oil",
    icon = graphics .. "icons/oil-sand.png",
    icon_size = 64,
    subgroup = "fluid-recipes",
    order = "a[oil-processing]-0[separate-oil-sand]"
  },
  {
    type = "assembling-machine",
    name = "ttc-oil-separator",
    icon = graphics .. "icons/oil-separator.png",
    icon_size = 64,
    flags = {"placeable-neutral", "placeable-player", "player-creation"},
    minable = {mining_time = 0.5, result = "ttc-oil-separator"},
    max_health = 300,
    corpse = "medium-remnants",
    collision_box = {{-1.4, -1.4}, {1.4, 1.4}},
    selection_box = {{-1.5, -1.5}, {1.5, 1.5}},
    crafting_categories = {"ttc-oil-separation"},
    fixed_recipe = "ttc-separate-oil-sand",
    crafting_speed = 1,
    energy_usage = "200kW",
    energy_source = {
      type = "electric",
      usage_priority = "secondary-input",
      emissions_per_minute = {pollution = 3}
    },
    result_inventory_size = 1,
    source_inventory_size = 1,
    module_slots = 2,
    allowed_effects = bore.module_effects,
    fluid_boxes = {
      {
        production_type = "output",
        pipe_picture = base_assembler.fluid_boxes[2].pipe_picture,
        pipe_covers = base_assembler.fluid_boxes[2].pipe_covers,
        volume = 1000,
        pipe_connections = {{flow_direction = "output", direction = defines.direction.north, position = {0, -1}}},
        secondary_draw_orders = {north = -1}
      }
    },
    graphics_set = {animation = separator_animation},
    drawing_box_vertical_extension = 1,
    impact_category = "metal",
    working_sound = base_assembler.working_sound
  },
  item("ttc-oil-separator", "f[grinding]-d[oil-separator]"),
  building_recipe("ttc-oil-separator",
    {{"steel-plate", 10}, {"pipe", 10}, {"electronic-circuit", 5}, {"stone-brick", 10}})
})

-- Hardened stone from the deep shafts, slowly. For now: it is meant to need
-- more than time later on.
data:extend({
  {
    type = "recipe",
    name = "ttc-grind-hardened-stone",
    categories = {"ttc-grinding"},
    enabled = true,
    hide_from_player_crafting = true,
    allow_decomposition = false,
    energy_required = 5,
    ingredients = {{type = "item", name = "ttc-hardened-stone", amount = 1}},
    results = {{type = "item", name = "ttc-gravel", amount = 1}}
  }
})
