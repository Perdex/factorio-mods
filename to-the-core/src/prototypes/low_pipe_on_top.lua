-- What can stand on a low pipe (prototypes/low_pipe.lua): belts and what
-- moves items along them, inserters, normal pipes and pumps, power poles,
-- lamps and circuitry. Every other building collides with low pipes, so neither goes
-- where the other is. Runs in data-final-fixes, once every mod's buildings
-- are known.
local collision_mask_util = require("collision-mask-util")

local layer = "ttc_low_pipe"

local allowed = {
  ["transport-belt"] = true,
  ["underground-belt"] = true,
  ["splitter"] = true,
  ["lane-splitter"] = true,
  ["loader"] = true,
  ["loader-1x1"] = true,
  ["linked-belt"] = true,
  ["inserter"] = true,
  ["pipe"] = true,
  ["pipe-to-ground"] = true,
  ["infinity-pipe"] = true,
  ["pump"] = true,
  ["electric-pole"] = true,
  ["lamp"] = true,
  ["arithmetic-combinator"] = true,
  ["decider-combinator"] = true,
  ["selector-combinator"] = true,
  ["constant-combinator"] = true,
  ["power-switch"] = true,
  ["programmable-speaker"] = true,
  ["display-panel"] = true,
  -- Vehicles drive over them, as characters walk over them.
  ["car"] = true,
  ["spider-vehicle"] = true
}

-- Buildings: entities an item places.
local placed = {}
for item_type in pairs(defines.prototypes.item) do
  for _, item in pairs(data.raw[item_type] or {}) do
    if item.place_result then
      placed[item.place_result] = true
    end
  end
end

for entity_type in pairs(defines.prototypes.entity) do
  if not allowed[entity_type] then
    for name, entity in pairs(data.raw[entity_type] or {}) do
      if placed[name] or entity.placeable_by then
        local mask = collision_mask_util.get_mask(entity)
        -- What collides with nothing stays so.
        if next(mask.layers) and not mask.layers[layer] then
          mask = table.deepcopy(mask)
          mask.layers[layer] = true
          entity.collision_mask = mask
        end
      end
    end
  end
end
