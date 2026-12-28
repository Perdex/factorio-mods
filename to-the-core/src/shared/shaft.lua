-- Core drill and shaft constants shared by the data and control stages.
local shaft = {
  drill_name = "ttc-core-drill",
  recipe_category = "ttc-shaft",
  -- Each shaft leaves a top (a pit with stairs going down along two opposite
  -- rims) on the layer it was dug from and a bottom (a landing where the same
  -- stairs arrive) on the layer it reaches. Shafts alternate the rims their
  -- stairs use, so a layer's landing and its next pit never overlap: shafts
  -- into odd layers use "ns" (north and south rims), even layers "we".
  axes = {"ns", "we"},
  -- Both are pictured 7x7 around the 5x5 drill, but only the 5x5 is cleared
  -- (runtime/shaft.lua). The landing below opens only the
  -- drill's spot and, on the stairs' sides, the stairs' row and
  -- `platform_margin` rows beyond, as wide as the drill: room for a 2x2
  -- tunnel bore.
  size = 7,
  platform_margin = 2,
  -- Module slots (the bores' `module_effects`, shared/bore.lua).
  module_slots = 4
}

function shaft.top_name(axis)
  return "ttc-shaft-top-" .. axis
end

function shaft.bottom_name(axis)
  return "ttc-shaft-bottom-" .. axis
end

-- Axis of the shaft that reaches layer `layer_index`.
function shaft.axis(layer_index)
  return layer_index % 2 == 1 and "ns" or "we"
end

-- The tiles a shaft is dug through, in turn (tile offsets from its centre
-- tile): the pit's plus, the 5x5 but for its corners, which stay rock. A
-- spiral out from the middle, clockwise from north: the drill digs one tile
-- at a time, each a hole once through (runtime/shaft.lua), and a hole drill
-- may dig any of them (shared/hole_drill.lua: a tile is a 21st of the shaft).
shaft.dig_order = {{x = 0, y = 0}}
for _, ring in ipairs({1, 2}) do
  local steps = {}
  for x = -ring + 1, ring do steps[#steps + 1] = {x = x, y = -ring} end
  for y = -ring + 1, ring do steps[#steps + 1] = {x = ring, y = y} end
  for x = ring - 1, -ring, -1 do steps[#steps + 1] = {x = x, y = ring} end
  for y = ring - 1, -ring, -1 do steps[#steps + 1] = {x = -ring, y = y} end
  -- From north round, the corner last: (0, -ring) first.
  local start
  for index, step in ipairs(steps) do
    if step.x == 0 then start = start or index end
  end
  for offset = 0, #steps - 1 do
    local step = steps[(start - 1 + offset) % #steps + 1]
    if not (ring == 2 and math.abs(step.x) == 2 and math.abs(step.y) == 2) then
      shaft.dig_order[#shaft.dig_order + 1] = step
    end
  end
end

-- Stairs in shaft-local tile centres: walking from `high` to `low` descends,
-- the rest of the pit's hole on the right. They stand on the pit's own edge
-- rows (between its corners, which stay solid); their partner up on the
-- landing below is one row further out, clear of the drill. "we" is "ns"
-- turned a quarter clockwise. Each is a pair of stairs entities (3x1,
-- runtime/stairs.lua).
shaft.stairs = {
  ns = {
    {high = {x = -1, y = -2}, low = {x = 1, y = -2}},
    {high = {x = 1, y = 2}, low = {x = -1, y = 2}}
  },
  we = {
    {high = {x = 2, y = -1}, low = {x = 2, y = 1}},
    {high = {x = -2, y = 1}, low = {x = -2, y = -1}}
  }
}

-- Stairs: the flight down (an item: built beside three holes) and its
-- partner up on the floor below.
shaft.stairs_name = "ttc-stairs"
shaft.stairs_up_name = "ttc-stairs-up"
-- Each one's picture among the buildings, at its top edge (runtime/stairs.lua).
shaft.stairs_art_names = {
  [shaft.stairs_name] = "ttc-stairs-art",
  [shaft.stairs_up_name] = "ttc-stairs-up-art"
}

-- The core drill is a furnace that takes the same drill heads as the tunnel
-- bore (shared/bore.lua): one shaft dig recipe per head, any floor.
-- Rails: unseen, a tile long, on each edge of stairs that borders a hole
-- (runtime/stairs.lua): they keep anyone on the stairs from walking off
-- into it. "h" lies along a row (between a tile and the one north or south
-- of it), "v" along a column.
shaft.rail_names = {h = "ttc-stairs-rail-h", v = "ttc-stairs-rail-v"}

function shaft.recipe_name(head_name)
  return "ttc-shaft-" .. head_name
end

-- Dig recipe -> its head. A head lasts its stated hits here too, so a shaft's
-- `hits` over a head's hits is how many heads it takes.
shaft.recipe_heads = {}
for head_name, head in pairs(require("shared.bore").heads) do
  shaft.recipe_heads[shaft.recipe_name(head_name)] = head
end

return shaft
