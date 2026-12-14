-- Tunnel wall constants shared by the data and control stages.
local tunnel = {
  -- One rock wall entity on each rock tile that touches open ground, also
  -- only at a corner. Its picture is picked by which of the 8 neighbours are
  -- open: bit 0 north, then clockwise (1 north-east, 2 east ... 7 north-west).
  wall_name = "ttc-tunnel-wall",
  -- The sheet rendered by v1/tools/wall_gfx.py; these must match it. Frames
  -- are `width` x `height` px: the tile (`tile` px, scale 0.25), `top` px of
  -- rock rising above it, and `margin` px on the sides and below where the
  -- rock's foot and rubble reach onto open ground; `variants` of each shape
  -- in a row.
  rock_wall = {tile = 128, width = 148, height = 221, top = 83, margin = 10, columns = 8, variants = 4}
}

tunnel.neighbours = {
  {x = 0, y = -1}, {x = 1, y = -1}, {x = 1, y = 0}, {x = 1, y = 1},
  {x = 0, y = 1}, {x = -1, y = 1}, {x = -1, y = 0}, {x = -1, y = -1}
}

-- A diagonal only changes the picture when both sides next to it are rock.
function tunnel.normalise(mask)
  for diagonal = 1, 7, 2 do
    local before, after = 2 ^ ((diagonal - 1) % 8), 2 ^ ((diagonal + 1) % 8)
    if math.floor(mask / before) % 2 == 1 or math.floor(mask / after) % 2 == 1 then
      local bit = 2 ^ diagonal
      if math.floor(mask / bit) % 2 == 1 then
        mask = mask - bit
      end
    end
  end
  return mask
end

-- The distinct shapes (47 less the all-rock one), in the sheet's order, and
-- each normalised mask's index in it.
tunnel.shapes = {}
tunnel.shape_index = {}
for mask = 1, 255 do
  local shape = tunnel.normalise(mask)
  if not tunnel.shape_index[shape] then
    tunnel.shapes[#tunnel.shapes + 1] = shape
    tunnel.shape_index[shape] = #tunnel.shapes
  end
end

-- Ore showing in exposed rock that belongs to a vein (shared/layers.lua).
function tunnel.vein_name(vein_name)
  return "ttc-vein-" .. vein_name
end

tunnel.vein_variations = 16

-- Every vein name used on any floor, and the vein config that defines its
-- look (the first one with that name).
tunnel.vein_names = {}
tunnel.vein_looks = {}
for _, layer in ipairs(require("shared.layers")) do
  for _, vein in ipairs(layer.veins or {}) do
    if not tunnel.vein_looks[vein.name] then
      tunnel.vein_looks[vein.name] = vein
      tunnel.vein_names[#tunnel.vein_names + 1] = vein.name
    end
  end
end

return tunnel
