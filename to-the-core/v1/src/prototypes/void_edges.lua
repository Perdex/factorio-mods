-- No ground edges over the void. Every ground tile next to out-of-map draws the
-- side of the ground under it, hanging two tiles down over the void south of
-- it. Underground that's every tunnel's edge, and the rock walls (one tile
-- tall) left its lower half showing; the walls edge the tunnels instead. On
-- the surface the void is only past a finite map's edge.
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

local function between_void(transition)
  return transition.transition_group1 == group or transition.transition_group2 == group
end

local function without(list, drop)
  if not list then
    return nil
  end
  local kept = {}
  for _, transition in ipairs(list) do
    if not drop(transition) then
      kept[#kept + 1] = transition
    end
  end
  -- An empty table would read as a dictionary, not a list.
  return #kept > 0 and kept or nil
end

for _, tile in pairs(data.raw.tile) do
  tile.transitions = without(tile.transitions, to_void)
  tile.transitions_between_transitions = without(tile.transitions_between_transitions, between_void)
end
