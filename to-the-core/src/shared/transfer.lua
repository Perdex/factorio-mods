-- Links between a floor and the one below it, shared by the data and control
-- stages. Placing a link's top end creates its bottom end directly below on
-- the next floor. Belts and power only go one way: down, or for the `up`
-- kinds from the bottom end up to the top one. The pipe's two ends are one
-- pipe, fluid going either way.
local transfer = {
  -- The base game's underground belts are replaced by a down and an up end
  -- each, and pipes-to-ground by one pipe between floors, so going under
  -- something means routing it through the floor below. Tiers missing from
  -- the game are skipped.
  undergrounds = {"underground-belt", "fast-underground-belt", "express-underground-belt", "turbo-underground-belt"},
  kinds = {
    -- The two ends, a linked fluidbox connection between them, are one pipe:
    -- the pipes on both floors one fluid network, fluid going either way.
    -- Named after the pipe down it grew out of, so old saves' pipes stay as
    -- built.
    pipe = {
      item = "ttc-pipe-down",
      top = "ttc-pipe-down",
      bottom = "ttc-pipe-down-outlet",
      fluid = true
    },
    -- Electric poles, a top and a bottom one, joined by a hidden copper wire
    -- across the floors: one power network, power going either way, its
    -- statistics showing both floors.
    power = {
      item = "ttc-power-connector",
      top = "ttc-power-connector",
      bottom = "ttc-power-connector-outlet",
      wired = true
    }
  }
}

-- Linked belts, one pair per underground belt tier: items keep their lane.
-- `belt` names the underground belt a kind replaces. Both ways are built
-- with one item, the down end's: it places a down end, and R on a placed
-- end (or its ghost) turns it into the other way's (runtime/transfer.lua).
for _, underground in ipairs(transfer.undergrounds) do
  for _, way in ipairs({"down", "up"}) do
    local name = "ttc-" .. underground .. "-" .. way
    transfer.kinds[underground .. "-" .. way] = {
      item = "ttc-" .. underground .. "-down",
      top = name,
      bottom = name .. (way == "down" and "-outlet" or "-inlet"),
      belt = underground,
      up = way == "up"
    }
  end
end

-- The item that replaces each base game item: a belt end going either way,
-- or the one pipe.
transfer.replaced = {["pipe-to-ground"] = {"ttc-pipe-down"}}
for _, underground in ipairs(transfer.undergrounds) do
  transfer.replaced[underground] = {"ttc-" .. underground .. "-down"}
end

-- A belt kind's other way, of the same tier.
function transfer.other_way(kind)
  return kind.belt and transfer.kinds[kind.belt .. (kind.up and "-down" or "-up")]
end

-- A top end's ghost shows its bottom end as a ghost below: of a planned copy
-- of the bottom end, placed only by a hidden item nobody has, so nobody (and
-- no robot) builds it on its own. Building the top end replaces it.
transfer.plan_item = "ttc-transfer-plan"

function transfer.plan_name(bottom)
  return bottom .. "-plan"
end

-- The hotkey and shortcut that switch a player to building these from below:
-- what they place becomes the bottom end, the top end going on the floor above.
transfer.build_from_below = "ttc-build-from-below"

-- Building from below, the item in hand is swapped for a hidden twin that
-- places a hidden copy of the bottom end (same name, an item and an entity),
-- so what the player sees in hand is the bottom end, as it will be built.
-- Placing it builds the top end above, and so the bottom end where it was.
function transfer.from_below_name(item)
  return item .. "-from-below"
end

return transfer
