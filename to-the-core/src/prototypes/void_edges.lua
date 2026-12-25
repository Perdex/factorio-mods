-- No ground edges over the void, but over holes. Every ground tile next to
-- out-of-map draws the side of the ground under it, hanging two tiles down
-- over the void south of it. Underground that's every tunnel's edge, and the
-- rock walls (one tile tall) left its lower half showing; the walls edge the
-- tunnels instead. On the surface the void is only past a finite map's edge.
-- So out-of-map gets no edges, and holes (prototypes/holes.lua) get edges of
-- their own instead: the ground's transition to the void goes to holes, drawn
-- from tools/hole_edge_gfx.py's sheet: the base game's edge, its lips pulled
-- in and its cliff shortened, and lone holes and ends made of its sides, so
-- even a lone hole or a one-wide one stays open enough to jump into.
local hole = require("shared.holes").tile
local layouts = require("__base__/prototypes/tile/tile-graphics").tile_spritesheet_layout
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

local function to_hole()
  return {
    to_tiles = {hole},
    transition_group = group,
    background_layer_offset = 1,
    background_layer_group = "zero",
    offset_background_layer_by_tile_layer = true,
    spritesheet = "__to-the-core__/graphics/terrain/hole-edges.png",
    layout = table.deepcopy(layouts.transition_4_4_8_1_1),
    overlay_enabled = false
  }
end

for _, tile in pairs(data.raw.tile) do
  if tile.name ~= hole then
    for index, transition in ipairs(tile.transitions or {}) do
      if to_void(transition) then
        tile.transitions[index] = to_hole()
      end
    end
    -- Where two grounds both edge a hole, base would draw its cliffs; ours
    -- just meet.
    if tile.transitions_between_transitions then
      local kept = {}
      for _, transition in ipairs(tile.transitions_between_transitions) do
        if not between_void(transition) then
          kept[#kept + 1] = transition
        end
      end
      tile.transitions_between_transitions = #kept > 0 and kept or nil
    end
  end
end
