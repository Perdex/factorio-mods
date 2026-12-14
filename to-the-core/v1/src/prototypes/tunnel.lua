-- Rock walls that edge the tunnels on underground floors: one picture per
-- rock tile that touches open ground, picked by which neighbours are open
-- (shared/tunnel.lua). Rendered by v1/tools/wall_gfx.py; the void itself
-- blocks movement.
local tunnel = require("shared.tunnel")

local sheet = tunnel.rock_wall
local pictures = {}
for index = 0, #tunnel.shapes * sheet.variants - 1 do
  pictures[#pictures + 1] = {
    filename = "__to-the-core__/graphics/entities/rock-wall.png",
    x = index % sheet.columns * sheet.width,
    y = math.floor(index / sheet.columns) * sheet.height,
    width = sheet.width,
    height = sheet.height,
    -- 128 px a tile: twice the detail of the game's usual 64 px at scale 0.5.
    scale = 0.25,
    -- The tile is near the frame's bottom; the rock rises above it.
    shift = {0, (sheet.height - 2 * sheet.top - sheet.tile) / (2 * sheet.tile)}
  }
end

data:extend({
  {
    type = "simple-entity",
    name = tunnel.wall_name,
    icon = "__base__/graphics/icons/cliff.png",
    icon_size = 64,
    hidden = true,
    flags = {"placeable-neutral", "not-blueprintable", "not-deconstructable", "not-flammable"},
    selectable_in_game = false,
    collision_box = {{-0.4, -0.4}, {0.4, 0.4}},
    collision_mask = {layers = {}},
    -- Below objects, so the bore's cutter head draws over the wall it digs.
    render_layer = "lower-object",
    pictures = pictures,
    map_color = {r = 0.32, g = 0.28, b = 0.24}
  }
})

-- Ore showing in exposed vein rock, from the base game's resource sprites
-- (8 variations x 8 richness stages of 128 px; the two richest stages).
for _, vein_name in ipairs(tunnel.vein_names) do
  local look = tunnel.vein_looks[vein_name]
  local sprite = look.sprite or vein_name
  local resource = data.raw.resource[sprite]
  local pictures = {}
  for index = 0, tunnel.vein_variations - 1 do
    pictures[#pictures + 1] = {
      filename = "__base__/graphics/entity/" .. sprite .. "/" .. sprite .. ".png",
      x = index % 8 * 128,
      y = math.floor(index / 8) * 128,
      width = 128,
      height = 128,
      scale = 0.5,
      tint = look.tint
    }
  end
  data:extend({
    {
      type = "simple-entity",
      name = tunnel.vein_name(vein_name),
      localised_name = {"ttc-vein-name." .. vein_name},
      icon = resource and resource.icon or "__base__/graphics/icons/stone.png",
      icon_size = 64,
      hidden = true,
      flags = {"placeable-neutral", "not-blueprintable", "not-deconstructable", "not-flammable"},
      selectable_in_game = false,
      collision_box = {{-0.4, -0.4}, {0.4, 0.4}},
      collision_mask = {layers = {}},
      -- Over the rock wall, which covers its tile.
      render_layer = "lower-object-above-shadow",
      pictures = pictures,
      map_color = resource and resource.map_color or {r = 0.5, g = 0.5, b = 0.5}
    }
  })
end
