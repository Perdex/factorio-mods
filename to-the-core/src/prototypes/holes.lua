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

-- Holes under stairs (runtime/stairs.lua): a paved stairwell, solid to stand
-- on; the hole's own mask keeps buildings off. Its edge over the open hole
-- beside is a hole's edge (prototypes/void_edges.lua): the stone face shows
-- in front of the stairs.
local stairwell = table.deepcopy(data.raw.tile["stone-path"])
stairwell.name = holes.stairwell
stairwell.order = "z[other]-t[ttc-stairwell]"
stairwell.minable = nil
stairwell.collision_mask = table.deepcopy(hole.collision_mask)
stairwell.map_color = {r = 0.3, g = 0.27, b = 0.22}
stairwell.absorptions_per_second = {pollution = 0}
stairwell.walking_speed_modifier = 1
stairwell.next_direction = nil
stairwell.placeable_by = nil
-- The stairs' own stone, nearly even (tools/hole_tile_gfx.py), so they look
-- built into it; stone path's edge stays.
stairwell.variants.main = {
  {picture = "__to-the-core__/graphics/terrain/stairwell.png", count = 4, size = 1, scale = 0.5}
}

data:extend({
  hole,
  scaffolding,
  stairwell,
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

-- What a character stranded below takes (runtime/stranded.lua): no armour
-- resists it.
data:extend({{type = "damage-type", name = holes.damage_type}})
