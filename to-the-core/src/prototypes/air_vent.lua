-- The air vent (runtime/pollution.lua): a hole in the ceiling to the floor
-- below that blocks radiation but lets air pass. It evens out the pollution
-- of its chunk and the one below (shaft stairs do the same, twice as well).
-- A low, wide drum filling a pad 0.15 tiles in from the 2x2 footprint's edges,
-- which the collision box matches. Art from tools/blender/air_vent.py.
local graphics = "__to-the-core__/graphics/"
local air = require("shared.air")

data:extend({
  {
    type = "simple-entity-with-owner",
    name = "ttc-air-vent",
    icon = graphics .. "icons/air-vent.png",
    icon_size = 64,
    flags = {"placeable-neutral", "placeable-player", "player-creation"},
    minable = {mining_time = 0.5, result = "ttc-air-vent"},
    max_health = 300,
    corpse = "small-remnants",
    collision_box = {{-0.85, -0.85}, {0.85, 0.85}},
    selection_box = {{-1, -1}, {1, 1}},
    render_layer = "object",
    impact_category = "metal",
    picture = {
      layers = {
        {
          filename = graphics .. "entities/air-vent.png",
          width = 256,
          height = 192,
          shift = {0, -0.5},
          scale = 0.5
        },
        {
          filename = graphics .. "entities/air-vent-shadow.png",
          width = 256,
          height = 192,
          shift = {0, -0.5},
          scale = 0.5,
          draw_as_shadow = true
        }
      }
    }
  },
  {
    type = "item",
    name = "ttc-air-vent",
    icon = graphics .. "icons/air-vent.png",
    icon_size = 64,
    subgroup = "ttc-boring",
    order = "f[grinding]-e[air-vent]",
    place_result = "ttc-air-vent",
    stack_size = 10
  },
  {
    type = "recipe",
    name = "ttc-air-vent",
    enabled = false,
    energy_required = 5,
    ingredients = {
      {type = "item", name = "iron-plate", amount = 10},
      {type = "item", name = "stone-brick", amount = 20},
      {type = "item", name = "iron-gear-wheel", amount = 5}
    },
    results = {{type = "item", name = "ttc-air-vent", amount = 1}}
  },
  -- Pollution's own damage, and the haze over polluted ground.
  {type = "damage-type", name = "ttc-pollution"}
})

-- Base's big rolling smoke cloud (not the small fast puff), dark and thick,
-- each lasting long enough to overlap the next ones into one layer. Shown
-- even with smoke turned off in the graphics settings: it warns of danger.
local haze = table.deepcopy(data.raw["trivial-smoke"]["smoke"])
haze.name = "ttc-pollution-haze"
haze.localised_name = {"entity-name.ttc-pollution-haze"}
haze.color = {r = 0.33, g = 0.27, b = 0.14, a = 0.8}
haze.duration = 480
haze.fade_in_duration = 90
haze.fade_away_duration = 180
haze.start_scale = 1.5
haze.end_scale = 3
haze.spread_duration = 480
haze.affected_by_wind = false
haze.movement_slow_down_factor = 0.95
haze.show_when_smoke_off = true
-- Between the haze level and harmful: barely there.
local faint_haze = table.deepcopy(haze)
faint_haze.name = "ttc-pollution-haze-faint"
faint_haze.color = {r = 0.33, g = 0.27, b = 0.14, a = 0.25}
data:extend({haze, faint_haze})

-- Air handling (runtime/pollution.lua, shared/air.lua), for floors too deep
-- for vents to keep up: compressed air, as hot as the air it was drawn from
-- is polluted. An electric air pump on the surface draws it, piped down to
-- air exchangers, which swap it for their chunk's air; an air discharge point
-- lets it out where it stands. Art from tools/air_gfx.py.
local assembler = data.raw["assembling-machine"]["assembling-machine-2"]
local pipe_picture, pipe_covers = assembler.fluid_boxes[1].pipe_picture, assembler.fluid_boxes[1].pipe_covers
local steam = data.raw.fluid["steam"]

local function picture(name, tiles)
  local size = tiles * 64
  return {
    layers = {
      {filename = graphics .. "entities/" .. name .. ".png", width = size, height = size, shift = {0, -0.5},
        scale = 0.5},
      {filename = graphics .. "entities/" .. name .. "-shadow.png", width = size + 64, height = size,
        shift = {0, -0.5}, scale = 0.5, draw_as_shadow = true}
    }
  }
end

local function fluid_box(production_type, direction, position, volume)
  return {
    production_type = production_type,
    volume = volume or air.box_volume,
    filter = air.fluid,
    pipe_picture = pipe_picture,
    pipe_covers = pipe_covers,
    pipe_connections = {{flow_direction = production_type, direction = direction, position = position}},
    secondary_draw_orders = {north = -1}
  }
end

local function machine(name, category, recipe, energy, boxes, tiles)
  local half = tiles / 2
  return {
    type = "assembling-machine",
    name = name,
    icon = graphics .. "icons/" .. name:gsub("^ttc%-", "") .. ".png",
    icon_size = 64,
    flags = {"placeable-neutral", "placeable-player", "player-creation"},
    minable = {mining_time = 0.5, result = name},
    max_health = 300,
    corpse = "medium-remnants",
    collision_box = {{-half + 0.1, -half + 0.1}, {half - 0.1, half - 0.1}},
    selection_box = {{-half, -half}, {half, half}},
    crafting_categories = {category},
    fixed_recipe = recipe,
    crafting_speed = 1,
    energy_usage = energy,
    energy_source = {type = "electric", usage_priority = "secondary-input", emissions_per_minute = {}},
    fluid_boxes = boxes,
    graphics_set = {animation = picture(name:gsub("^ttc%-", ""), tiles + 2)},
    drawing_box_vertical_extension = 0.5,
    module_slots = 0,
    allowed_effects = {},
    impact_category = "metal",
    working_sound = assembler.working_sound
  }
end

local function air_item(name, order)
  return {
    type = "item",
    name = name,
    icon = graphics .. "icons/" .. name:gsub("^ttc%-", "") .. ".png",
    icon_size = 64,
    subgroup = "ttc-boring",
    order = "f[grinding]-f[air]-" .. order,
    place_result = name,
    stack_size = 10
  }
end

local function building_recipe(name, ingredients)
  local recipe = {type = "recipe", name = name, enabled = false, energy_required = 5, ingredients = {},
    results = {{type = "item", name = name, amount = 1}}}
  for _, ingredient in ipairs(ingredients) do
    recipe.ingredients[#recipe.ingredients + 1] = {type = "item", name = ingredient[1], amount = ingredient[2]}
  end
  return recipe
end

local function gas(name, tint, order)
  return {
    type = "fluid",
    name = name,
    icons = {{icon = steam.icon, icon_size = steam.icon_size or 64, tint = tint}},
    base_color = tint,
    flow_color = tint,
    -- Its temperature is the pollution it carries: from clean, 0 °C.
    default_temperature = 0,
    max_temperature = air.max_temperature,
    gas_temperature = 0,
    -- Air goes by pipe, not in barrels.
    auto_barrel = false,
    subgroup = "fluid",
    order = "z[ttc-air]-" .. order
  }
end

local discharge = {
  type = "storage-tank",
  name = "ttc-air-discharge",
  icon = graphics .. "icons/air-discharge.png",
  icon_size = 64,
  flags = {"placeable-neutral", "placeable-player", "player-creation"},
  minable = {mining_time = 0.3, result = "ttc-air-discharge"},
  max_health = 150,
  corpse = "small-remnants",
  collision_box = {{-0.4, -0.4}, {0.4, 0.4}},
  selection_box = {{-0.5, -0.5}, {0.5, 0.5}},
  fluid_box = {
    volume = air.discharge_volume,
    filter = air.fluid,
    pipe_covers = pipe_covers,
    pipe_connections = {
      {direction = defines.direction.north, position = {0, 0}},
      {direction = defines.direction.east, position = {0, 0}},
      {direction = defines.direction.south, position = {0, 0}},
      {direction = defines.direction.west, position = {0, 0}}
    }
  },
  window_bounding_box = {{0, 0}, {0, 0}},
  pictures = {picture = picture("air-discharge", 3), window_background = util.empty_sprite(),
    fluid_background = util.empty_sprite(), flow_sprite = util.empty_sprite(),
    gas_flow = util.empty_animation and util.empty_animation(1) or util.empty_sprite()},
  flow_length_in_ticks = 360,
  impact_category = "metal"
}

data:extend({
  gas(air.fluid, {r = 0.62, g = 0.6, b = 0.52}, "a"),
  {type = "recipe-category", name = "ttc-air-pumping"},
  {type = "recipe-category", name = "ttc-air-exchange"},
  {
    type = "recipe",
    -- Made at 0 °C: the script warms it to its chunk's pollution, and takes
    -- that out of the chunk.
    name = "ttc-pump-air",
    categories = {"ttc-air-pumping"},
    enabled = false,
    hidden_in_factoriopedia = true,
    hide_from_player_crafting = true,
    energy_required = 1,
    ingredients = {},
    results = {{type = "fluid", name = air.fluid, amount = air.flow}}
  },
  {
    -- The swap: the air piped in goes in, the chunk's comes out, `flow` a
    -- second. Made at 0 °C, like the pump's: the script adds its chunk's
    -- pollution as heat wherever the air has gone, and takes the difference
    -- out of the chunk (runtime/pollution.lua).
    type = "recipe",
    name = "ttc-exchange-air",
    categories = {"ttc-air-exchange"},
    enabled = false,
    hidden_in_factoriopedia = true,
    hide_from_player_crafting = true,
    energy_required = 1,
    ingredients = {{type = "fluid", name = air.fluid, amount = air.flow}},
    results = {{type = "fluid", name = air.fluid, amount = air.flow}}
  },
  machine("ttc-air-pump", "ttc-air-pumping", "ttc-pump-air", "150kW",
    {fluid_box("output", defines.direction.north, {-0.5, -0.5})}, 2),
  machine("ttc-air-exchanger", "ttc-air-exchange", "ttc-exchange-air", "100kW",
    {fluid_box("input", defines.direction.north, {-0.5, -0.5}),
      fluid_box("output", defines.direction.south, {0.5, 0.5})}, 2),
  discharge,
  air_item("ttc-air-pump", "a"),
  air_item("ttc-air-exchanger", "b"),
  air_item("ttc-air-discharge", "c"),
  building_recipe("ttc-air-pump", {{"iron-plate", 20}, {"iron-gear-wheel", 10}, {"electronic-circuit", 5}, {"pipe", 5}}),
  building_recipe("ttc-air-exchanger",
    {{"steel-plate", 10}, {"iron-gear-wheel", 10}, {"electronic-circuit", 10}, {"pipe", 10}}),
  building_recipe("ttc-air-discharge", {{"pipe", 10}, {"stone-brick", 10}, {"iron-plate", 5}})
})

-- (The air machines flip: data-final-fixes.lua.)

-- Poison and slowdown capsules (military 3) are made with foul compressed
-- air, at least `capsule_temperature` (that polluted where it was drawn), so
-- the floors' foul air has a use: in an assembling machine 2 or 3.
for name, amount in pairs({["poison-capsule"] = 1000, ["slowdown-capsule"] = 500}) do
  local recipe = data.raw.recipe[name]
  if recipe then
    recipe.categories = {"crafting-with-fluid"}
    table.insert(recipe.ingredients, {type = "fluid", name = air.fluid, amount = amount,
      minimum_temperature = air.capsule_temperature})
  end
end
