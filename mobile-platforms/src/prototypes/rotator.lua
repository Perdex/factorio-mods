-- The rotator (shared/pusher.lua): a 1x1 electric assembling machine whose
-- fixed recipe is one quarter turn, which gives it its pace (at most a turn a
-- second) and power use. The script lets it craft only while a turn is
-- wanted, and turns the platform under it when a craft finishes
-- (runtime/rotator.lua). Art from to-the-core/tools/blender/rotator.py.
local pusher = require("shared.pusher")
local rotator = pusher.rotator

local graphics = "__mobile-platforms__/graphics/"
local icon = graphics .. "icons/rotator.png"

local function layer(suffix, shadow)
  return {
    filename = graphics .. "entities/rotator" .. suffix .. ".png",
    width = 128,
    height = 128,
    scale = 0.5,
    frame_count = 1,
    draw_as_shadow = shadow
  }
end

data:extend({
  {type = "recipe-category", name = rotator.recipe_category},
  {
    type = "assembling-machine",
    name = rotator.name,
    icon = icon,
    icon_size = 64,
    flags = {"placeable-neutral", "placeable-player", "player-creation"},
    minable = {mining_time = 0.3, result = rotator.name},
    max_health = 200,
    collision_box = {{-0.4, -0.4}, {0.4, 0.4}},
    selection_box = {{-0.5, -0.5}, {0.5, 0.5}},
    crafting_categories = {rotator.recipe_category},
    fixed_recipe = rotator.name .. "-turn",
    show_recipe_icon = false,
    show_recipe_icon_on_map = false,
    crafting_speed = 1,
    energy_usage = rotator.energy,
    energy_source = {type = "electric", usage_priority = "secondary-input", emissions_per_minute = {pollution = 1}},
    graphics_set = {animation = {layers = {layer("", nil), layer("-shadow", true)}}},
    circuit_wire_max_distance = default_circuit_wire_max_distance,
    circuit_connector = circuit_connector_definitions.create_vector(universal_connector_template, {
      {variation = 18, main_offset = util.by_pixel(0, 4), shadow_offset = util.by_pixel(4, 6), show_shadow = true},
      {variation = 18, main_offset = util.by_pixel(0, 4), shadow_offset = util.by_pixel(4, 6), show_shadow = true},
      {variation = 18, main_offset = util.by_pixel(0, 4), shadow_offset = util.by_pixel(4, 6), show_shadow = true},
      {variation = 18, main_offset = util.by_pixel(0, 4), shadow_offset = util.by_pixel(4, 6), show_shadow = true}
    }),
    module_slots = 0,
    allowed_effects = {},
    impact_category = "metal"
  },
  {
    type = "item",
    name = rotator.name,
    icon = icon,
    icon_size = 64,
    subgroup = pusher.subgroup,
    order = "b[pusher]-z[rotator]",
    place_result = rotator.name,
    stack_size = 20
  },
  -- One quarter turn: nothing goes in or comes out (the amount-0 hidden
  -- product makes the machine count finished crafts).
  {
    type = "recipe",
    name = rotator.name .. "-turn",
    icon = icon,
    icon_size = 64,
    subgroup = pusher.subgroup,
    order = "b[pusher]-z[rotator]-turn",
    categories = {rotator.recipe_category},
    enabled = true,
    hide_from_player_crafting = true,
    allow_decomposition = false,
    energy_required = rotator.turn_time,
    ingredients = {},
    results = {{type = "item", name = pusher.push_item, amount = 0}}
  },
  {
    type = "recipe",
    name = rotator.name,
    categories = {"crafting"},
    enabled = false,
    energy_required = 3,
    ingredients = {
      {type = "item", name = "ttc-electric-pusher", amount = 1},
      {type = "item", name = "iron-gear-wheel", amount = 10},
      {type = "item", name = "electronic-circuit", amount = 5}
    },
    results = {{type = "item", name = rotator.name, amount = 1}}
  }
})
