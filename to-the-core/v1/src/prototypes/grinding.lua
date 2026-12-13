-- Getting rid of rock: grinders crush stone to gravel, gravel to sand and sand
-- to dust, each step turning 3 items into 2 and taking three times as long,
-- so the later steps need many more grinders. Winnowers, which only work under open sky,
-- let the wind carry the dust away. Sprites from v1/tools/grinding_gfx.py.
local graphics = "__to-the-core__/graphics/"
local burner_drill = data.raw["mining-drill"]["burner-mining-drill"]

local function animation(name, width, height, shift)
  return {
    filename = graphics .. "entities/" .. name .. ".png",
    width = width,
    height = height,
    frame_count = 8,
    line_length = 8,
    animation_speed = 0.25,
    scale = 0.5,
    shift = shift
  }
end

-- With a shadow layer, drawn by v1/tools/render3d.py.
local function shaded_animation(name, width, height, shift)
  return {
    layers = {
      animation(name, width, height, shift),
      {
        filename = graphics .. "entities/" .. name .. "-shadow.png",
        width = width,
        height = height,
        frame_count = 1,
        repeat_count = 8,
        scale = 0.5,
        shift = shift,
        draw_as_shadow = true
      }
    }
  }
end

-- The electric grinder's colour, over the grinder's sprites.
local electric_tint = {r = 0.7, g = 0.85, b = 1}

local function tinted(animation)
  for _, layer in ipairs(animation.layers) do
    if not layer.draw_as_shadow then
      layer.tint = electric_tint
    end
  end
  return animation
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
  return entity
end

local function item(name, order)
  return {
    type = "item",
    name = name,
    icon = graphics .. "icons/" .. name:gsub("^ttc%-", "") .. ".png",
    icon_size = 64,
    subgroup = "ttc-boring",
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
electric_item.icon = nil
electric_item.icons = {{icon = graphics .. "icons/grinder.png", icon_size = 64, tint = electric_tint}}

data:extend({
  {type = "recipe-category", name = "ttc-grinding"},
  {type = "recipe-category", name = "ttc-winnowing"},

  -- Each step 3:2 and three times slower than the one before. With the
  -- winnowing, a stone grinder needs 2 gravel grinders, 4 sand grinders and
  -- 4 winnowers behind it.
  recipe("ttc-grind-stone", "ttc-grinding", 2, "stone", "ttc-gravel"),
  recipe("ttc-grind-gravel", "ttc-grinding", 6, "ttc-gravel", "ttc-sand"),
  recipe("ttc-grind-sand", "ttc-grinding", 18, "ttc-sand", "ttc-dust"),
  recipe("ttc-winnow-dust", "ttc-winnowing", 27, "ttc-dust", nil),
  machine("ttc-grinder", 2, {
    crafting_categories = {"ttc-grinding"},
    -- Gravel and granules from metal-rich rock, room to spare.
    result_inventory_size = 3,
    energy_usage = "90kW",
    energy_source = {
      type = "burner",
      fuel_categories = {"chemical"},
      effectivity = 1,
      fuel_inventory_size = 1,
      emissions_per_minute = {pollution = 4}
    },
    graphics_set = {animation = shaded_animation("grinder", 256, 256, {0, -0.5})},
    drawing_box_vertical_extension = 0.5,
    working_sound = burner_drill and burner_drill.working_sound
  }),
  -- Twice as fast, on electricity (electric machinery: the first steam
  -- engine). For now the grinder's look, tinted.
  machine("ttc-electric-grinder", 2, {
    icons = {{icon = graphics .. "icons/grinder.png", icon_size = 64, tint = electric_tint}},
    crafting_categories = {"ttc-grinding"},
    crafting_speed = 2,
    result_inventory_size = 3,
    energy_usage = "150kW",
    energy_source = {
      type = "electric",
      usage_priority = "secondary-input",
      emissions_per_minute = {pollution = 2}
    },
    graphics_set = {animation = tinted(shaded_animation("grinder", 256, 256, {0, -0.5}))},
    drawing_box_vertical_extension = 0.5,
    working_sound = burner_drill and burner_drill.working_sound
  }),
  -- Runs on the wind: no fuel, but only under open sky (runtime/init.lua).
  machine("ttc-winnower", 3, {
    crafting_categories = {"ttc-winnowing"},
    energy_usage = "1kW",
    energy_source = {type = "void"},
    graphics_set = {animation = animation("winnower", 256, 320, {0, -1})},
    drawing_box_vertical_extension = 1,
    impact_category = "wood"
  }),
  item("ttc-grinder", "f[grinding]-a[grinder]"),
  item("ttc-winnower", "f[grinding]-c[winnower]"),
  electric_item,
  building_recipe("ttc-grinder", {{"iron-plate", 10}, {"iron-gear-wheel", 10}, {"stone", 20}, {"stone-brick", 5}}),
  building_recipe("ttc-electric-grinder",
    {{"ttc-grinder", 1}, {"electronic-circuit", 5}, {"iron-gear-wheel", 10}, {"steel-plate", 5}}),
  building_recipe("ttc-winnower", {{"wood", 30}, {"stone-brick", 10}, {"iron-gear-wheel", 10}, {"iron-plate", 5}})
})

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
      energy_required = 2,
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
    energy_required = 10,
    ingredients = {{type = "item", name = "ttc-hardened-stone", amount = 1}},
    results = {{type = "item", name = "ttc-gravel", amount = 1}}
  }
})
