-- Mobile floor: a tile whose connected platform moves, with everything on it,
-- when a pusher standing on it pushes (runtime/platform.lua). Looks like
-- concrete with a tint.
local pusher = require("shared.pusher")

local name = pusher.floor_tile
local tile = table.deepcopy(data.raw.tile["concrete"])
tile.name = name
tile.minable = {mining_time = 0.2, result = name}
tile.mined_sound = data.raw.tile["concrete"].mined_sound
tile.next_direction = nil
tile.tint = {r = 0.75, g = 0.7, b = 0.55}
tile.map_color = {r = 0.5, g = 0.46, b = 0.34}
tile.placeable_by = nil

local concrete_item = data.raw.item["concrete"]
data:extend({
  tile,
  {
    type = "item",
    name = name,
    icons = {{icon = concrete_item.icon, icon_size = concrete_item.icon_size or 64, tint = {r = 0.85, g = 0.78, b = 0.55}}},
    subgroup = pusher.subgroup,
    order = "b[pusher]-z[mobile-floor]",
    stack_size = 100,
    place_as_tile = {result = name, condition_size = 1, condition = {layers = {water_tile = true, out_of_map = true}}}
  },
  {
    type = "recipe",
    name = name,
    categories = {"crafting"},
    enabled = false,
    energy_required = 1,
    ingredients = {
      {type = "item", name = "stone-brick", amount = 4},
      {type = "item", name = "iron-plate", amount = 2}
    },
    results = {{type = "item", name = name, amount = 1}}
  }
})
