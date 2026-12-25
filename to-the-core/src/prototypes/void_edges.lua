-- No ground edges over the void, but over holes. Every ground tile next to
-- out-of-map draws the side of the ground under it, hanging two tiles down
-- over the void south of it. Underground that's every tunnel's edge, and the
-- rock walls (one tile tall) left its lower half showing; the walls edge the
-- tunnels instead. On the surface the void is only past a finite map's edge.
-- Next to a hole (prototypes/holes.lua) that edge is just right: the ground's
-- side going down into it. So the ground's transitions to the void go to
-- holes instead, and out-of-map gets none. (Where two grounds that both edge
-- a hole meet, base's transitions between them still apply: with out-of-map
-- out of the void group they only ever show beside holes.)
local hole = require("shared.holes").tile
local group = out_of_map_transition_group_id or 2

local function to_void(transition)
  if transition.transition_group == group then
    return true
  end
  for _, name in ipairs(transition.to_tiles or {}) do
    if name == "out-of-map" then
      return true
    end
  end
  return false
end

for _, tile in pairs(data.raw.tile) do
  if tile.name ~= hole then
    for _, transition in ipairs(tile.transitions or {}) do
      if to_void(transition) then
        -- A list of its own: base shares one list of void tiles between all
        -- its tiles.
        transition.to_tiles = {hole}
      end
    end
  end
end
