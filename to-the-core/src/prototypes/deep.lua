-- Floor 6's magma and gas (runtime/deep.lua).
--
-- Magma: a tile like water, which nothing walks or builds on and nothing
-- moves onto, drawn with the engine's lava shader. A magma tap stands on it
-- (it can't stand on ground) and gives heat for nothing, like a nuclear
-- reactor that needs no fuel: heat pipes, heat exchangers and steam turbines
-- make power of it. No heat pipe goes through a floor, so the room around a
-- pocket is what limits it.
--
-- Gas: a fissure, a resource like crude oil, which seeps pollution until a
-- gas extractor (a pumpjack) caps it, and gives petroleum gas.
local icons = "__base__/graphics/icons/"
local orange = {r = 1, g = 0.55, b = 0.3}
local yellow = {r = 1, g = 0.95, b = 0.6}

data:extend({
  {
    type = "collision-layer",
    name = "ttc_magma"
  }
})

-- Magma's look: the water shader's lava variation (the expansion shaders
-- feature flag, info.json), with textures of our own (tools/magma_gfx.py).
local terrain = "__to-the-core__/graphics/terrain/"
local effect = {
  type = "tile-effect",
  name = "ttc-magma",
  shader = "water",
  water = {
    shader_variation = "lava",
    noise_textures = {
      {filename = terrain .. "magma-noise-1.png", size = 512, color_channels = 2},
      {filename = terrain .. "magma-noise-2.png", size = 512, color_channels = 1}
    },
    image_textures = {{filename = terrain .. "magma.png"}},
    animation_speed = 1.5,
    animation_scale = {0.7, 0.7},
    tick_scale = 1,
    specular_lightness = {22, 51, 17},
    foam_color = {59, 30, 9},
    foam_color_multiplier = 1.3,
    dark_threshold = {0.755, 0.755},
    reflection_threshold = {1, 1},
    specular_threshold = {0.889, 0.291},
    near_zoom = 1 / 16,
    far_zoom = 1 / 16
  }
}

local magma = table.deepcopy(data.raw.tile["water"])
magma.name = "ttc-magma"
magma.localised_name = {"tile-name.ttc-magma"}
magma.order = "z[ttc]-magma"
magma.subgroup = nil
magma.autoplace = nil
magma.fluid = nil
magma.effect = "ttc-magma"
magma.effect_color = {167, 59, 27}
magma.effect_color_secondary = {120, 40, 10}
magma.map_color = {r = 200, g = 70, b = 20}
-- Water's, but its own layer for water's: a magma tap stands on magma, not
-- on the surface's lakes.
magma.collision_mask = {layers = {ttc_magma = true, resource = true, item = true, player = true, doodad = true,
  floor = true}}
-- Nothing absorbs pollution underground.
magma.absorptions_per_second = {pollution = 0}
magma.default_cover_tile = nil
magma.walking_sound = nil
data:extend({effect, magma})

-- Scales a prototype's pictures by `factor`, wherever they are.
local function scale_pictures(value, factor, seen)
  seen = seen or {}
  if type(value) ~= "table" or seen[value] then
    return
  end
  seen[value] = true
  if value.filename or value.filenames or value.stripes then
    value.scale = (value.scale or 1) * factor
    if value.shift then
      value.shift = {(value.shift[1] or value.shift.x) * factor, (value.shift[2] or value.shift.y) * factor}
    end
  end
  for _, child in pairs(value) do
    scale_pictures(child, factor, seen)
  end
end

-- The magma tap: the nuclear reactor, 3x3, on magma only.
local tap = table.deepcopy(data.raw.reactor["nuclear-reactor"])
tap.name = "ttc-magma-tap"
tap.icon = nil
tap.icons = {{icon = icons .. "nuclear-reactor.png", icon_size = 64, tint = orange}}
tap.minable = {mining_time = 0.5, result = "ttc-magma-tap"}
tap.fast_replaceable_group = nil
tap.next_upgrade = nil
tap.consumption = "20MW"
tap.neighbour_bonus = 0
tap.neighbour_connectable = nil
tap.energy_source = {type = "void"}
tap.meltdown_action = nil
tap.collision_box = {{-1.3, -1.3}, {1.3, 1.3}}
tap.selection_box = {{-1.5, -1.5}, {1.5, 1.5}}
-- Collides with any ground, water and rock: magma only.
tap.collision_mask = {layers = {ground_tile = true, water_tile = true, out_of_map = true, object = true,
  is_object = true, is_lower_object = true}}
tap.connection_patches_connected = nil
tap.connection_patches_disconnected = nil
tap.heat_connection_patches_connected = nil
tap.heat_connection_patches_disconnected = nil
tap.heat_buffer.connections = {
  {position = {0, -1}, direction = defines.direction.north},
  {position = {1, 0}, direction = defines.direction.east},
  {position = {0, 1}, direction = defines.direction.south},
  {position = {-1, 0}, direction = defines.direction.west}
}
for _, key in ipairs({"lower_layer_picture", "heat_lower_layer_picture", "picture", "working_light_picture"}) do
  scale_pictures(tap[key], 0.6)
end
scale_pictures(tap.heat_buffer.heat_picture, 0.6)
tap.light = nil

-- The gas fissure: crude oil's look, yellower, giving petroleum gas.
local fissure = table.deepcopy(data.raw.resource["crude-oil"])
fissure.name = "ttc-gas-fissure"
fissure.icon = nil
fissure.icons = {{icon = icons .. "crude-oil-resource.png", icon_size = 64, tint = yellow}}
fissure.category = "ttc-gas"
fissure.autoplace = nil
fissure.map_color = {r = 0.85, g = 0.8, b = 0.3}
fissure.minable.results = {
  {type = "fluid", name = "petroleum-gas", amount_min = 10, amount_max = 10}
}
if fissure.stages and fissure.stages.sheet then
  fissure.stages.sheet.tint = yellow
end

local extractor = table.deepcopy(data.raw["mining-drill"]["pumpjack"])
extractor.name = "ttc-gas-extractor"
extractor.icon = nil
extractor.icons = {{icon = icons .. "pumpjack.png", icon_size = 64, tint = yellow}}
extractor.minable = {mining_time = 0.5, result = "ttc-gas-extractor"}
extractor.resource_categories = {"ttc-gas"}
extractor.fast_replaceable_group = nil
extractor.next_upgrade = nil

data:extend({
  {type = "resource-category", name = "ttc-gas"},
  tap,
  fissure,
  extractor,
  {
    type = "item",
    name = "ttc-magma-tap",
    icons = tap.icons,
    subgroup = "energy",
    order = "f[nuclear-energy]-z[ttc-magma-tap]",
    place_result = "ttc-magma-tap",
    stack_size = 10
  },
  {
    type = "item",
    name = "ttc-gas-extractor",
    icons = extractor.icons,
    subgroup = "extraction-machine",
    order = "b[fluids]-z[ttc-gas-extractor]",
    place_result = "ttc-gas-extractor",
    stack_size = 20
  },
  {
    type = "recipe",
    name = "ttc-magma-tap",
    enabled = false,
    energy_required = 10,
    ingredients = {
      {type = "item", name = "steel-plate", amount = 50},
      {type = "item", name = "heat-pipe", amount = 10},
      {type = "item", name = "concrete", amount = 50},
      {type = "item", name = "processing-unit", amount = 10}
    },
    results = {{type = "item", name = "ttc-magma-tap", amount = 1}}
  },
  {
    type = "recipe",
    name = "ttc-gas-extractor",
    enabled = false,
    energy_required = 5,
    ingredients = {
      {type = "item", name = "steel-plate", amount = 10},
      {type = "item", name = "iron-gear-wheel", amount = 10},
      {type = "item", name = "advanced-circuit", amount = 5},
      {type = "item", name = "pipe", amount = 10}
    },
    results = {{type = "item", name = "ttc-gas-extractor", amount = 1}}
  }
})
