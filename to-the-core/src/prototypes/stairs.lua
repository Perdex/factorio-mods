-- Stairs (runtime/stairs.lua): 3x1, turned to point the way down, built over
-- three holes in a row (the handrail on their right going down). Each pair is a flight
-- down on the floor above and its hidden partner up on the floor below. The
-- core drill's shafts get pairs of the same: they can be picked up and built
-- elsewhere, and biters go for them as for any building.
local shaft = require("shared.shaft")

local graphics = "__to-the-core__/graphics/"
-- Up and down both.
local icon = require("prototypes.floor_arrows").icons(graphics .. "icons/stairs.png", "both")

-- Rendered by tools/core_drill_gfx.py: 4x4-tile frames centred on the
-- stairs, one per direction. `from_top`: drawn from a point at the stairs'
-- top edge (1.5 tiles above the middle going north or south, half a tile
-- going east or west).
local function picture(kind, from_top)
  local function frame(direction, down)
    return {filename = graphics .. "entities/stairs-" .. kind .. "-" .. direction .. ".png", width = 256,
      height = 256, scale = 0.5, shift = from_top and {0, down} or nil}
  end
  return {north = frame("north", 1.5), east = frame("east", 0.5), south = frame("south", 1.5),
    west = frame("west", 0.5)}
end

-- Buildings, belts, items on the ground and vehicles stay off stairs;
-- players and biters walk over. A flight down stands on holes, which keep the
-- buildings off it themselves, so it only needs what holes let onto them.
local solid_mask = {layers = {object = true, floor = true, transport_belt = true, item = true, car = true}}
local over_holes_mask = {layers = {item = true, car = true}}

local function stairs(name, kind, extra)
  local entity = {
    type = "simple-entity-with-owner",
    name = name,
    icons = icon,
    flags = {"placeable-neutral", "player-creation", "not-flammable"},
    max_health = 300,
    collision_box = {{-0.45, -1.45}, {0.45, 1.45}},
    collision_mask = kind == "down" and over_holes_mask or solid_mask,
    selection_box = {{-0.5, -1.5}, {0.5, 1.5}},
    selection_priority = 40,
    -- Under buildings and characters: what shows the stairs among them is
    -- their art (below); this is the same picture, and the one held to
    -- build them.
    render_layer = "lower-object",
    -- Biters attack them, at either end: losing one end loses the pair.
    is_military_target = true,
    picture = picture(kind),
    map_color = {r = 0.55, g = 0.5, b = 0.42}
  }
  for key, value in pairs(extra) do
    entity[key] = value
  end
  return entity
end

-- The stairs' pictures among buildings and characters, each placed at its
-- stairs' top edge: the game draws what's further south in front, so a
-- player anywhere on the stairs, or a building south of their top, is drawn
-- in front of them; a pit's near stairs in front of the core
-- drill, the far ones behind.
for name, kind in pairs({[shaft.stairs_name] = "down", [shaft.stairs_up_name] = "up"}) do
  data:extend({{
    type = "simple-entity-with-owner",
    name = shaft.stairs_art_names[name],
    icons = icon,
    hidden = true,
    flags = {"placeable-neutral", "placeable-off-grid", "not-on-map", "not-blueprintable", "not-deconstructable",
      "not-flammable"},
    collision_box = {{-0.05, -0.05}, {0.05, 0.05}},
    collision_mask = {layers = {}},
    selectable_in_game = false,
    render_layer = "object",
    picture = picture(kind, true)
  }})
end

-- Rails on the edges of stairs that border a hole (runtime/stairs.lua):
-- they stop characters and units (both collide on `player`), unseen (the
-- stairs' handrail shows on one side; on the other, the hole's edge).
for kind, name in pairs(shaft.rail_names) do
  local long, short = 0.5, 0.05
  data:extend({
    {
      type = "simple-entity",
      name = name,
      localised_name = {"entity-name." .. shaft.stairs_name},
      icons = icon,
      hidden = true,
      flags = {"placeable-neutral", "placeable-off-grid", "not-on-map", "not-blueprintable", "not-deconstructable",
        "not-flammable"},
      selectable_in_game = false,
      collision_box = kind == "h" and {{-long, -short}, {long, short}} or {{-short, -long}, {short, long}},
      collision_mask = {layers = {player = true}},
      picture = {filename = "__core__/graphics/empty.png", width = 1, height = 1}
    }
  })
end

data:extend({
  stairs(shaft.stairs_name, "down", {
    minable = {mining_time = 5, result = shaft.stairs_name},
    placeable_by = {item = shaft.stairs_name, count = 1}
  }),
  -- Picked up from either end: the pair goes, and it's one stairs item,
  -- which Q picks from either end too. Only ever made with its flight down:
  -- destroyed, it leaves no ghost of its own (its flight down's ghost brings
  -- the pair back).
  stairs(shaft.stairs_up_name, "up", {
    hidden = true,
    flags = {"placeable-neutral", "not-blueprintable", "not-flammable"},
    minable = {mining_time = 5, result = shaft.stairs_name},
    placeable_by = {item = shaft.stairs_name, count = 1},
    create_ghost_on_death = false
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
