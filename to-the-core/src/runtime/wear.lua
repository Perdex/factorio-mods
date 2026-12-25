-- Drill head wear in the furnace-type digging machines (tunnel bore, core
-- drill). Inserting a head picks its dig recipe; one craft is one head's
-- whole life, so its hits accrue with the crafting progress. Each whole hit
-- rolls the rock's drops, which wait in `state.pending` until they fit in the
-- machine's output.
local bore_config = require("shared.bore")

local wear = {}

-- The dig recipe in use, or between heads the one last used.
local function recipe_name(entity)
  local recipe = entity.get_recipe()
  if recipe then
    return recipe.name
  end
  local previous = entity.previous_recipe
  local name = previous and previous.name
  -- A recipe ID reads back as its prototype.
  if name and type(name) ~= "string" then
    name = name.name
  end
  return name
end
wear.recipe_name = recipe_name

function wear.new_state(entity)
  return {
    products_finished = entity.products_finished,
    dealt = 0,
    total = 0,
    paid = 0,
    pending = {}
  }
end

-- Advances the hit count from the machine's progress. `recipe_heads` maps
-- dig recipe names to drill heads; `floor` is the floor the machine stands on
-- (0 for the surface), where a head too weak for the rock deals only part of
-- its hits (shared/bore.lua). Returns the hits dealt since the last call
-- (fractional) and how many whole hits that completed.
function wear.update(state, entity, recipe_heads, floor)
  local current = recipe_name(entity)
  local head = recipe_heads[current]
  local finished = entity.products_finished
  local hits = head and head.durability * bore_config.head_factor(head, floor) or 0
  local progress = entity.crafting_progress
  -- Worn-out heads plus the wear on the one in use.
  local dealt = (finished + progress) * hits
  local carried = 0
  if state.recipe_name ~= current then
    -- A new kind of head starts only once the last one is worn out: the
    -- rest of that one's life, since the last call, still counts, at its
    -- own rate. Progress since then belongs to the new head.
    if state.head_hits and state.progress and finished > (state.products_finished or finished) then
      carried = (1 - state.progress) * state.head_hits
    end
    state.recipe_name = current
    state.dealt = finished * hits
  end
  local delta = math.max(0, dealt - state.dealt) + carried
  state.dealt = dealt
  state.products_finished = finished
  state.progress = progress
  state.head_hits = hits

  -- Whole hits, with a little slack: summed fractional progress drifts.
  state.total = state.total + delta
  local whole = math.floor(state.total + 0.001) - state.paid
  state.paid = state.paid + whole
  return delta, whole
end

-- Rolls `hits` hits' worth of drops: {name, chance, minimum, maximum} each.
-- `bonus` (veins: the force's mining productivity) adds that share on top
-- of each drop, the fraction as a chance of one more.
function wear.roll(state, drops, hits, bonus)
  bonus = bonus or 0
  for _ = 1, hits do
    for _, drop in ipairs(drops) do
      if math.random() < drop.chance then
        local amount = math.random(drop.minimum, drop.maximum) * (1 + bonus)
        local count = math.floor(amount)
        if math.random() < amount - count then
          count = count + 1
        end
        state.pending[drop.name] = (state.pending[drop.name] or 0) + count
      end
    end
  end
end

-- What mining productivity adds to a vein's drops, for a force.
function wear.vein_bonus(force)
  return force.mining_drill_productivity_bonus
end

-- Moves pending drops into the output, counting them as produced. Returns
-- whether all of them fit, and whether any were delivered.
function wear.deliver(state, entity)
  local output = entity.get_output_inventory()
  local statistics = entity.force.get_item_production_statistics(entity.surface)
  local all, any = true, false
  for name, count in pairs(state.pending) do
    local inserted = output.insert({name = name, count = count})
    if inserted > 0 then
      statistics.on_flow(name, inserted)
      any = true
    end
    if inserted < count then
      state.pending[name] = count - inserted
      all = false
    else
      state.pending[name] = nil
    end
  end
  return all, any
end

return wear
