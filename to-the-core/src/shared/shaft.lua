-- Core drill and shaft constants shared by the data and control stages.
local shaft = {
  drill_name = "ttc-core-drill",
  -- The same drill on the deepest floor, where it has nothing left to dig:
  -- not fixed in place, so a platform can push it aside (out of the rocket
  -- silo's way, say). It's still too heavy to pick up (runtime/shaft.lua).
  idle_drill_name = "ttc-core-drill-idle",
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
-- Fences round a pit's open hole (runtime/shaft.lua): along the inner side
-- of each stairs and its corners (5 long, "ns" running east-west), so the
-- stairs don't lead into it; and on a floor across the other two sides too (3
-- long), which on the surface stay open to jump in.
function shaft.fence_name(axis)
  return "ttc-shaft-fence-" .. axis
end

function shaft.short_fence_name(axis)
  return "ttc-shaft-fence-short-" .. axis
end

-- Every fence, of both kinds and axes: each one goes with the stairs it
-- stands behind (runtime/stairs.lua).
shaft.fence_names = {}
for _, axis in ipairs(shaft.axes) do
  shaft.fence_names[#shaft.fence_names + 1] = shaft.fence_name(axis)
  shaft.fence_names[#shaft.fence_names + 1] = shaft.short_fence_name(axis)
end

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
