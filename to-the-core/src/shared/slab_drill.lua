-- The slab drill (SILO.md): breaks through the floor under one tile, the one
-- under the front of its 1x2 body, leaving a hole (runtime/holes.lua). Shared
-- by the data and control stages.
local slab = {
  name = "ttc-slab-drill",
  recipe_category = "ttc-slab",
  -- A tile is this share of the shaft dug from the same floor (the core
  -- drill's shaft is 5x5): its hits, drops and fluid, per tile.
  tiles_per_shaft = 25,
  -- Hits five times as fast as a burner bore with the same head (the large
  -- bore's pace).
  crafting_speed = 5,
  energy = "200kW"
}

function slab.recipe_name(head_name)
  return "ttc-slab-" .. head_name
end

slab.recipe_heads = {}
for head_name, head in pairs(require("shared.bore").heads) do
  slab.recipe_heads[slab.recipe_name(head_name)] = head
end

-- Hits to break one tile of the floor of `layer`'s shaft (the shaft dug from
-- the floor above into `layer`).
function slab.tile_hits(layer)
  return layer.shaft.hits / slab.tiles_per_shaft
end

return slab
