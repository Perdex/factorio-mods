-- Mobile floor: a tile whose connected platform moves, with everything on it,
-- when a pusher standing on it pushes (runtime/platform.lua). A steel deck on
-- caster wheels: riveted tread plates, and round the platform's edge a
-- hazard-striped chassis rail with wheels peeking out from under it. Its
-- outline is concrete's (its masks); the art is drawn into those shapes by
-- to-the-core/tools/mobile_floor_gfx.py.
local pusher = require("shared.pusher")

local graphics = "__mobile-platforms__/graphics/"
local name = pusher.floor_tile
local tile = table.deepcopy(data.raw.tile["concrete"])
tile.name = name
tile.minable = {mining_time = 0.2, result = name}
tile.mined_sound = data.raw.tile["concrete"].mined_sound
tile.next_direction = nil
tile.tint = nil
tile.map_color = {r = 0.42, g = 0.43, b = 0.45}
tile.placeable_by = nil
tile.variants.material_background = {
  picture = graphics .. "terrain/mobile-floor.png",
  count = 8,
  scale = 0.5
}
for part, layout in pairs(tile.variants.transition.overlay_layout) do
  layout.spritesheet = graphics .. "terrain/mobile-floor-" .. part:gsub("_transition", ""):gsub("_", "-") .. ".png"
end
-- An empty tile in a corner of the deck stays mostly empty.
tile.variants.transition.mask_layout.inner_corner.spritesheet = graphics .. "terrain/mobile-floor-inner-corner-mask.png"

data:extend({
  tile,
  {
    type = "item",
    name = name,
    icon = graphics .. "icons/mobile-floor.png",
    icon_size = 64,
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
