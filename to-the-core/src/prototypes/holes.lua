-- Holes and scaffolding (runtime/holes.lua, shared/holes.lua). A hole is a
-- dark pit, with a mask that keeps buildings, belts, paths and landfill off
-- it but lets characters, units and items onto it. Scaffolding is a stone
-- path's copy that only goes over holes.
local holes = require("shared.holes")

local hole = table.deepcopy(data.raw.tile["out-of-map"])
hole.name = holes.tile
hole.order = "z[other]-t[ttc-hole]"
hole.subgroup = nil
hole.collision_mask = {layers = {ground_tile = true, water_tile = true, resource = true, floor = true, object = true,
  doodad = true}}
-- Under every ground, as out-of-map is, so the ground around draws its edge
-- going down into it (the transitions base draws towards the void, sent to
-- holes instead: prototypes/void_edges.lua); inside, a dark texture
-- (tools/hole_tile_gfx.py).
hole.layer_group = "zero"
hole.layer = 1
hole.variants = {
  main = {{picture = "__to-the-core__/graphics/terrain/hole.png", count = 4, size = 1, scale = 0.5}},
  empty_transitions = true
}
hole.map_color = {r = 0.02, g = 0.02, b = 0.02}
hole.absorptions_per_second = {pollution = 0}
hole.minable = nil

local scaffolding = table.deepcopy(data.raw.tile["stone-path"])
scaffolding.name = holes.scaffolding
scaffolding.order = "z[other]-t[ttc-scaffolding]"
scaffolding.minable = {mining_time = 0.2, result = holes.scaffolding}
scaffolding.map_color = {r = 0.45, g = 0.4, b = 0.3}
scaffolding.absorptions_per_second = {pollution = 0}
scaffolding.walking_speed_modifier = 1
scaffolding.next_direction = nil

data:extend({
  hole,
  scaffolding,
  {
    type = "item",
    name = holes.scaffolding,
    icons = {{icon = "__base__/graphics/icons/stone-brick.png", icon_size = 64, tint = {r = 0.75, g = 0.6, b = 0.4}}},
    subgroup = "ttc-boring",
    order = "e[transfer]-e[scaffolding]",
    stack_size = 100,
    place_as_tile = {result = holes.scaffolding, condition_size = 1, condition = {layers = {}},
      tile_condition = {holes.tile}}
  },
  {
    type = "recipe",
    name = holes.scaffolding,
    categories = {"crafting"},
    enabled = false,
    energy_required = 1,
    ingredients = {
      {type = "item", name = "steel-plate", amount = 1},
      {type = "item", name = "iron-stick", amount = 4}
    },
    results = {{type = "item", name = holes.scaffolding, amount = 2}}
  }
})
