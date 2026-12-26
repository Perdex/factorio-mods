-- Low pipes: flattened pipes on a copper grating, to walk over and build on
-- (no other pipe goes under anything on its own floor). They only connect to
-- each other and to low pipe risers, which take them up to normal pipes. Two
-- can't share a tile, nor cross. Art from tools/low_pipe_gfx.py.
local graphics = "__to-the-core__/graphics/"

local category = "ttc-low-pipe"
local layer = "ttc_low_pipe"

local function picture(name)
  local function part(suffix, shadow)
    return {
      filename = graphics .. "entities/" .. name .. suffix .. ".png",
      priority = "extra-high",
      width = 128,
      height = 128,
      scale = 0.5,
      draw_as_shadow = shadow
    }
  end
  return {layers = {part("", nil), part("-shadow", true)}}
end

-- Low pipes collide only with each other; and they want dug-out solid
-- ground, not rock or water.
local placement = {
  collision_mask = {layers = {[layer] = true}},
  tile_buildability_rules = {
    {
      area = {{-0.29, -0.29}, {0.29, 0.29}},
      required_tiles = {layers = {ground_tile = true}},
      colliding_tiles = {layers = {out_of_map = true, water_tile = true}},
      remove_on_collision = true
    }
  }
}

local base_pipe = data.raw.pipe["pipe"]
local low = table.deepcopy(base_pipe)
low.name = "ttc-low-pipe"
low.icon = graphics .. "icons/low-pipe.png"
low.icon_size = 64
low.icons = nil
low.minable = {mining_time = 0.1, result = "ttc-low-pipe"}
low.placeable_by = nil
low.fast_replaceable_group = nil
low.next_upgrade = nil
low.collision_mask = placement.collision_mask
low.tile_buildability_rules = placement.tile_buildability_rules
-- What stands on it is picked first.
low.selection_priority = 40
for _, connection in ipairs(low.fluid_box.pipe_connections) do
  connection.connection_category = {category}
end
low.fluid_box.pipe_covers = nil
-- It draws nothing of its own: a pipe's picture is drawn among the
-- buildings, so it would show over what stands on it. The script draws its
-- shape on the floor layer instead (runtime/low_pipe.lua), from the sprites
-- below. Only the map's and the cursor's pipe lines stay; no fluid window
-- (the game would draw it among the buildings too).
local shape_sprites = {}
for key in pairs(low.pictures) do
  if key:find("frozen") then
    low.pictures[key] = nil
  elseif not key:find("visualization") then
    if not key:find("flow") and key ~= "fluid_background" and not key:find("window_background") then
      shape_sprites[#shape_sprites + 1] = {
        type = "sprite",
        name = "ttc-low-pipe-" .. key:gsub("_", "-"),
        filename = graphics .. "entities/low-pipe-" .. key:gsub("_", "-") .. ".png",
        priority = "extra-high",
        width = 128,
        height = 128,
        scale = 0.5
      }
    end
    low.pictures[key] = util.empty_sprite()
  end
end
low.draw_window = false
data:extend(shape_sprites)
-- With no picture, the one held in the cursor would show nothing: it shows
-- a lone low pipe as its radius visualisation instead, drawn on the ground.
-- The sprite is stretched over 4 x `distance` tiles (seen in game: 1 drew it
-- twice its size); it's 2 tiles, the pipe in its middle one. Not when one
-- is selected: the script's drawing already shows it.
low.radius_visualisation_specification = {
  sprite = {
    filename = graphics .. "entities/low-pipe-straight-vertical-single.png",
    priority = "extra-high",
    width = 128,
    height = 128
  },
  distance = 0.5,
  draw_in_cursor = true,
  draw_on_selection = false
}

-- The riser: a pipe-to-ground's look and covers, its normal pipe side ahead
-- (the way it faces) and its low pipe side behind.
local function riser_from_pipe_to_ground(name)
  local riser = table.deepcopy(data.raw["pipe-to-ground"]["pipe-to-ground"])
  riser.name = name
  riser.icon = graphics .. "icons/low-pipe-riser.png"
  riser.icon_size = 64
  riser.icons = nil
  riser.hidden = nil
  riser.minable = {mining_time = 0.1, result = "ttc-low-pipe-riser"}
  riser.placeable_by = {item = "ttc-low-pipe-riser", count = 1}
  riser.fast_replaceable_group = nil
  riser.next_upgrade = nil
  riser.fluid_box.volume = base_pipe.fluid_box.volume
  riser.fluid_box.pipe_connections = {
    {direction = defines.direction.north, position = {0, 0}},
    {direction = defines.direction.south, position = {0, 0}, connection_category = {category}}
  }
  return riser
end
local riser_pictures = {
  north = picture("low-pipe-riser-north"),
  east = picture("low-pipe-riser-east"),
  south = picture("low-pipe-riser-south"),
  west = picture("low-pipe-riser-west")
}

-- A storage tank, not a pipe-to-ground: the game turns a pipe-to-ground
-- built after another to face it (pairing them underground), which a
-- riser has no use for. A tank turns all four ways and builds as held.
local riser = riser_from_pipe_to_ground("ttc-low-pipe-riser")
riser.type = "storage-tank"
riser.placeable_by = nil
riser.two_direction_only = false
riser.pictures = {picture = riser_pictures}
riser.window_bounding_box = {{0, 0}, {0, 0}}
riser.flow_length_in_ticks = 1
riser.show_fluid_icon = false

-- Risers from before (pipe-to-grounds) are renamed to this by
-- migrations/0.1.3-low-pipe-riser.json, and swapped for risers on loading
-- (runtime/low_pipe.lua).
local legacy = riser_from_pipe_to_ground("ttc-low-pipe-riser-legacy")
legacy.pictures = riser_pictures
legacy.hidden = true

local function item(name, order)
  return {
    type = "item",
    name = name,
    icon = graphics .. "icons/" .. name:gsub("^ttc%-", "") .. ".png",
    icon_size = 64,
    subgroup = data.raw.item["pipe"].subgroup,
    order = data.raw.item["pipe"].order .. "-" .. order,
    place_result = name,
    stack_size = 100
  }
end

data:extend({
  {type = "collision-layer", name = layer},
  low,
  riser,
  legacy,
  item("ttc-low-pipe", "a"),
  item("ttc-low-pipe-riser", "b"),
  {
    type = "recipe",
    name = "ttc-low-pipe",
    enabled = false,
    energy_required = 0.5,
    ingredients = {{type = "item", name = "iron-plate", amount = 1}, {type = "item", name = "copper-plate", amount = 1}},
    results = {{type = "item", name = "ttc-low-pipe", amount = 1}}
  },
  {
    type = "recipe",
    name = "ttc-low-pipe-riser",
    enabled = false,
    energy_required = 0.5,
    ingredients = {{type = "item", name = "ttc-low-pipe", amount = 1}, {type = "item", name = "pipe", amount = 1}},
    -- Risers come in pairs: one up to normal pipes at each end of a run.
    results = {{type = "item", name = "ttc-low-pipe-riser", amount = 2}}
  }
})
