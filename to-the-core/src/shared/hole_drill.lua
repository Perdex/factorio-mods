-- The hole drill (SILO.md): breaks through the floor under one tile, the one
-- under the front of its 1x2 body, leaving a hole (runtime/holes.lua). Shared
-- by the data and control stages.
local hole_drill = {
  name = "ttc-hole-drill",
  recipe_category = "ttc-hole-dig",
  -- A tile is this share of the shaft dug from the same floor (the core
  -- drill digs the 21 tiles of its pit's plus, shared/shaft.lua `dig_order`):
  -- its hits, drops and fluid, per tile.
  tiles_per_shaft = 21,
  -- Hits five times as fast as a burner bore with the same head (the large
  -- bore's pace).
  crafting_speed = 5,
  energy = "200kW"
}

function hole_drill.recipe_name(head_name)
  return "ttc-hole-dig-" .. head_name
end

hole_drill.recipe_heads = {}
for head_name, head in pairs(require("shared.bore").heads) do
  hole_drill.recipe_heads[hole_drill.recipe_name(head_name)] = head
end

-- Hits to break one tile of the floor of `layer`'s shaft (the shaft dug from
-- the floor above into `layer`), rounded up to whole hits.
function hole_drill.tile_hits(layer)
  return math.ceil(layer.shaft.hits / hole_drill.tiles_per_shaft)
end

-- Hits to dig the whole shaft into `layer` with the core drill: its tiles'
-- (a few more than the layer's stated `shaft.hits`, by the rounding).
function hole_drill.shaft_hits(layer)
  return hole_drill.tile_hits(layer) * hole_drill.tiles_per_shaft
end

return hole_drill
