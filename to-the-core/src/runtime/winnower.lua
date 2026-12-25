-- Winnowers hand dust on like labs hand on science packs: an inserter taking
-- from one winnower and putting into another takes dust out of the first
-- one's input when it has more than the other, so a row of winnowers shares
-- one supply. The game only does this for labs, so here an idle inserter
-- between two winnowers is handed the dust, and swings it over as usual.
local winnower = {}

-- Winnowers and electric dusters alike.
local names = {["ttc-winnower"] = true, ["ttc-electric-duster"] = true}
local name_list = {"ttc-winnower", "ttc-electric-duster"}
local dust = "ttc-dust"
-- An inserter reaches at most this far past the winnower's edge.
local reach = 3

-- Inserters within reach of a winnower, by unit number; nil when a build,
-- removal or turn may have changed them. Their targets are checked as they
-- are used: a new inserter only finds its targets once it has run.
local function passers()
  if storage.ttc.winnower_passers then
    return storage.ttc.winnower_passers
  end
  local found = {}
  for _, surface in pairs(game.surfaces) do
    for _, source in pairs(surface.find_entities_filtered({name = name_list})) do
      local box = source.bounding_box
      local area = {{box.left_top.x - reach, box.left_top.y - reach}, {box.right_bottom.x + reach, box.right_bottom.y + reach}}
      for _, inserter in pairs(surface.find_entities_filtered({type = "inserter", area = area})) do
        found[inserter.unit_number] = inserter
      end
    end
  end
  storage.ttc.winnower_passers = found
  return found
end

-- An inserter or winnower came, went or turned.
function winnower.on_changed(entity)
  if entity.type == "inserter" or names[entity.name] then
    storage.ttc.winnower_passers = nil
  end
end

local function dust_in(entity)
  return entity.get_inventory(defines.inventory.crafter_input)
end

function winnower.tick()
  for number, inserter in pairs(passers()) do
    if not inserter.valid then
      passers()[number] = nil
    else
      local source, target = inserter.pickup_target, inserter.drop_target
      local hand = inserter.held_stack
      if source and source.valid and target and target.valid and names[source.name] and names[target.name]
        and not hand.valid_for_read then
        local from, to = dust_in(source), dust_in(target)
        local have, want = from.get_item_count(dust), to.get_item_count(dust)
        -- Half the difference, so the two end up even; as much as fits in hand.
        local count = math.min(math.ceil((have - want) / 2), math.max(1, inserter.inserter_target_pickup_count))        if count > 0 then
          local taken = from.remove({name = dust, count = count})
          if taken > 0 then
            hand.set_stack({name = dust, count = taken})
          end
        end
      end
    end
  end
end

return winnower
