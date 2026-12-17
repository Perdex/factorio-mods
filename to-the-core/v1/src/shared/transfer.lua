-- Links between a floor and the one below it, shared by the data and control
-- stages. Placing a link's top end creates its bottom end directly below on
-- the next floor. Belts and power only go one way: down, or for the `up`
-- kinds from the bottom end up to the top one. The pipe evens out both ways.
local transfer = {
  -- The base game's underground belts are replaced by a down and an up end
  -- each, and pipes-to-ground by one pipe between floors, so going under
  -- something means routing it through the floor below. Tiers missing from
  -- the game are skipped.
  undergrounds = {"underground-belt", "fast-underground-belt", "express-underground-belt", "turbo-underground-belt"},
  kinds = {
    -- Fluid goes whichever way evens the two ends out, as in a pipe. Named
    -- after the pipe down it grew out of, so old saves' pipes stay as built.
    pipe = {
      item = "ttc-pipe-down",
      top = "ttc-pipe-down",
      bottom = "ttc-pipe-down-outlet",
      -- Most fluid moved per transfer tick (every 10 ticks): 1200/s.
      flow = 200
    },
    -- Electric poles, a top and a bottom one. A hidden buffer under each, like
    -- an accumulator, charges from what its network can spare and gives what
    -- it runs short of; the fuller buffer tops up the emptier, so power goes
    -- either way. (Named from when it only went down, so old saves keep them.)
    power = {
      item = "ttc-power-connector",
      top = "ttc-power-connector",
      bottom = "ttc-power-connector-outlet",
      top_buffer = "ttc-power-connector-sink",
      bottom_buffer = "ttc-power-connector-source",
      -- Most power carried: each buffer holds 10 ticks' worth.
      power = "10MW",
      buffer = "2MJ"
    }
  }
}

-- Linked belts, one pair per underground belt tier: items keep their lane.
-- `belt` names the underground belt a kind replaces.
for _, underground in ipairs(transfer.undergrounds) do
  for _, way in ipairs({"down", "up"}) do
    local name = "ttc-" .. underground .. "-" .. way
    transfer.kinds[underground .. "-" .. way] = {
      item = name,
      top = name,
      bottom = name .. (way == "down" and "-outlet" or "-inlet"),
      belt = underground,
      up = way == "up"
    }
  end
end

-- The items that replace each base game item: a down and an up end, or the
-- one pipe.
transfer.replaced = {["pipe-to-ground"] = {"ttc-pipe-down"}}
for _, underground in ipairs(transfer.undergrounds) do
  transfer.replaced[underground] = {"ttc-" .. underground .. "-down", "ttc-" .. underground .. "-up"}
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

return transfer
