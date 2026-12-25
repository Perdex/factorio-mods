-- Stairs (runtime/stairs.lua): 3x1, turned to point the way down, built
-- beside three holes (on their right going down, the handrail's side). Each pair is a flight
-- down on the floor above and its hidden partner up on the floor below; the
-- core drill's shafts get pairs of their own that can't be picked up.
local shaft = require("shared.shaft")

local graphics = "__to-the-core__/graphics/"
local icon = {{icon = graphics .. "icons/stairs.png", icon_size = 64}}

-- Rendered by tools/core_drill_gfx.py: 4x4-tile frames centred on the
-- stairs, one per direction.
local function picture(kind)
  local function frame(direction)
    return {filename = graphics .. "entities/stairs-" .. kind .. "-" .. direction .. ".png", width = 256,
      height = 256, scale = 0.5}
  end
  return {north = frame("north"), east = frame("east"), south = frame("south"), west = frame("west")}
end

local function stairs(name, kind, extra)
  local entity = {
    type = "simple-entity-with-owner",
    name = name,
    icons = icon,
    flags = {"placeable-neutral", "player-creation", "not-flammable"},
    max_health = 300,
    -- Like the old stair blockers: buildings, belts, items on the ground and
    -- vehicles stay off, players and biters walk over.
    collision_box = {{-0.45, -1.45}, {0.45, 1.45}},
    collision_mask = {layers = {object = true, floor = true, transport_belt = true, item = true, car = true}},
    selection_box = {{-0.5, -1.5}, {0.5, 1.5}},
    selection_priority = 40,
    -- Among buildings, by position: a pit's near stairs in front of its
    -- fence and the core drill, the far ones behind.
    render_layer = "object",
    is_military_target = false,
    picture = picture(kind),
    map_color = {r = 0.55, g = 0.5, b = 0.42}
  }
  for key, value in pairs(extra) do
    entity[key] = value
  end
  return entity
end

data:extend({
  stairs(shaft.stairs_name, "down", {
    minable = {mining_time = 0.5, result = shaft.stairs_name},
    placeable_by = {item = shaft.stairs_name, count = 1}
  }),
  stairs(shaft.stairs_up_name, "up", {
    hidden = true,
    flags = {"placeable-neutral", "not-blueprintable", "not-deconstructable", "not-flammable"}
  }),
  {
    type = "item",
    name = shaft.stairs_name,
    icons = icon,
    subgroup = "ttc-boring",
    order = "e[transfer]-f[stairs]",
    stack_size = 20,
    place_result = shaft.stairs_name
  },
  {
    type = "recipe",
    name = shaft.stairs_name,
    categories = {"crafting"},
    enabled = false,
    energy_required = 2,
    ingredients = {
      {type = "item", name = "stone", amount = 10},
      {type = "item", name = "iron-plate", amount = 5}
    },
    results = {{type = "item", name = shaft.stairs_name, amount = 1}}
  }
})
