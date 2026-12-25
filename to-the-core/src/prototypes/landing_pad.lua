-- The landing pad (runtime/holes.lua): a 3x3 cushion of sandbags and
-- biomass, built on the floor below a hole. Whatever falls onto it takes no
-- fall damage. Players and biters walk over it; buildings, belts and items
-- on the ground stay off.
local holes = require("shared.holes")

local graphics = "__to-the-core__/graphics/"

data:extend({
  {
    type = "simple-entity-with-owner",
    name = holes.landing_pad,
    icon = graphics .. "icons/landing-pad.png",
    icon_size = 64,
    flags = {"placeable-neutral", "player-creation"},
    minable = {mining_time = 0.5, result = holes.landing_pad},
    max_health = 200,
    collision_box = {{-1.4, -1.4}, {1.4, 1.4}},
    collision_mask = {layers = {object = true, floor = true, transport_belt = true, item = true, car = true}},
    selection_box = {{-1.5, -1.5}, {1.5, 1.5}},
    render_layer = "floor",
    is_military_target = false,
    picture = {filename = graphics .. "entities/landing-pad.png", width = 192, height = 192, scale = 0.5},
    map_color = {r = 0.45, g = 0.5, b = 0.25}
  },
  {
    type = "item",
    name = holes.landing_pad,
    icon = graphics .. "icons/landing-pad.png",
    icon_size = 64,
    subgroup = "ttc-boring",
    order = "e[transfer]-f[landing-pad]",
    place_result = holes.landing_pad,
    stack_size = 10
  },
  {
    type = "recipe",
    name = holes.landing_pad,
    categories = {"crafting"},
    enabled = false,
    energy_required = 2,
    ingredients = {
      {type = "item", name = "ttc-biomass", amount = 20},
      {type = "item", name = "ttc-sand", amount = 20},
      {type = "item", name = "iron-stick", amount = 10}
    },
    results = {{type = "item", name = holes.landing_pad, amount = 1}}
  }
})
