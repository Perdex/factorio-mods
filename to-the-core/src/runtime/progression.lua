-- Milestone technologies (prototypes/milestones.lua): no lab researches
-- them; the script moves the current research's bar towards its goal and
-- finishes it once the goal is met.
--   - Counted goals (milestones) count only what's produced (or built)
--     while the technology is the current research; switching away keeps
--     what it has.
--   - Steering goals (trigger technologies: first of a kind, floors
--     reached, discoveries) count everything so far, and finish by
--     themselves once met and their prerequisites are done: the moment for
--     one can pass (the core drill leaves the floor that gave it), and a
--     tree waiting on it would stay locked.
-- Production is read from the force's statistics, summed over its
-- surfaces, so it counts machines as well as hand crafting, and what bores
-- dig (runtime/wear.lua records it). Kills too: enemies only (biters,
-- spitters, nests and worms), by turrets as well as by hand.
local progression = {}

local goals = prototypes.mod_data["ttc-milestones"].data.goals

-- How often the bars move, in ticks.
progression.interval = 60

local function milestones(force)
  storage.ttc.milestones = storage.ttc.milestones or {}
  local all = storage.ttc.milestones
  all[force.index] = all[force.index] or {progress = {}}
  return all[force.index]
end

-- All of something the force has produced (or built), on every surface.
local enemy_types = {["unit"] = true, ["unit-spawner"] = true, ["turret"] = true, ["segmented-unit"] = true,
  ["spider-unit"] = true}

local total

local function enemies_killed(statistics)
  local sum = 0
  for name, count in pairs(statistics.input_counts) do
    local prototype = prototypes.entity[name]
    if prototype and enemy_types[prototype.type] then
      sum = sum + count
    end
  end
  return sum
end

function total(force, goal)
  local sum = 0
  -- So many of each of a few items: their totals, by name.
  if goal.parts then
    local sums = {}
    for _, part in ipairs(goal.parts) do
      sums[part.name] = total(force, {kind = "craft", name = part.name})
    end
    return sums
  end
  if goal.kind == "kill" then
    for _, surface in pairs(game.surfaces) do
      sum = sum + enemies_killed(force.get_kill_count_statistics(surface))
    end
    return sum
  end
  for _, surface in pairs(game.surfaces) do
    local statistics
    if goal.kind == "fluid" then
      statistics = force.get_fluid_production_statistics(surface)
    elseif goal.kind == "build" then
      statistics = force.get_entity_build_count_statistics(surface)
    else
      statistics = force.get_item_production_statistics(surface)
    end
    sum = sum + statistics.get_input_count(goal.name)
  end
  return sum
end

-- Credits what the force made since last time to the research it was on.
local function credit(force, state)
  local goal = state.current and goals[state.current]
  if goal and not goal.steer then
    local now = total(force, goal)
    if goal.parts then
      local seen = type(state.seen) == "table" and state.seen or now
      local progress = state.progress[state.current] or {}
      for item, count in pairs(now) do
        progress[item] = (progress[item] or 0) + math.max(0, count - (seen[item] or count))
      end
      state.progress[state.current] = progress
    else
      state.progress[state.current] = (state.progress[state.current] or 0) + math.max(0, now - (state.seen or now))
    end
    state.seen = now
  end
end

-- How far the technology is towards its goal, as an amount of the goal's
-- count.
local function reached(force, state, name, goal)
  if goal.kind == "floor" then
    local floor = force.technologies[goal.technology]
    return floor and floor.researched and 1 or 0
  elseif goal.steer then
    return total(force, goal)
  elseif goal.parts then
    -- Each part counts up to its own count, no further.
    local progress = state.progress[name] or {}
    local sum = 0
    for _, part in ipairs(goal.parts) do
      sum = sum + math.min(part.count, progress[part.name] or 0)
    end
    return sum
  end
  return state.progress[name] or 0
end

-- The goal's count for the level being researched: an endless
-- technology's doubles each level.
local function count_of(technology, goal)
  if goal.doubling then
    return goal.count * 2 ^ (technology.level - goal.level)
  end
  return goal.count
end

-- Moves the force's current research on: credits the one it was on, starts
-- counting for a new one, and finishes it once its goal is met.
function progression.update(force)
  local state = milestones(force)
  local research = force.current_research
  local name = research and research.name
  credit(force, state)
  if state.current ~= name then
    state.current = name
    local goal = name and goals[name]
    state.seen = goal and not goal.steer and total(force, goal) or nil
  end
  local goal = name and goals[name]
  if not goal then
    return
  end
  local amount = reached(force, state, name, goal)
  local count = count_of(research, goal)
  if amount >= count then
    state.progress[name] = nil
    state.current = nil
    research.researched = true
  else
    force.research_progress = math.min(0.999, amount / count)
  end
end

-- Steering goals, met and ready: researched without being chosen.
local steering = {}
for name, goal in pairs(goals) do
  if goal.steer then
    steering[#steering + 1] = name
  end
end
table.sort(steering)

local function ready(technology)
  for _, prerequisite in pairs(technology.prerequisites) do
    if not prerequisite.researched then
      return false
    end
  end
  return true
end

function progression.finish_met(force)
  local state = milestones(force)
  -- One pass can make others ready: go round until nothing changes.
  local changed = true
  while changed do
    changed = false
    for _, name in ipairs(steering) do
      local technology = force.technologies[name]
      if technology and technology.enabled and not technology.researched and ready(technology) then
        local goal = goals[name]
        if reached(force, state, name, goal) >= goal.count then
          if state.current == name then
            state.current = nil
          end
          technology.researched = true
          changed = true
        end
      end
    end
  end
end

function progression.tick()
  for _, force in pairs(game.forces) do
    progression.finish_met(force)
    if force.current_research then
      progression.update(force)
    end
  end
end

-- Choosing, cancelling or finishing a research: the one it was on keeps
-- what it made up to now, and a steering goal already met finishes at once.
function progression.on_research_changed(event)
  local force = event.force or (event.research and event.research.object_name == "LuaTechnology"
    and event.research.force)
  if force and force.valid then
    progression.update(force)
  end
end

-- What a technology's goal is (for the tests): {kind, name, count, steer,
-- floor}.
function progression.goal(name)
  return goals[name]
end

-- How far a force is towards a technology's goal, in the goal's count.
function progression.progress(force, name)
  local goal = goals[name]
  return goal and reached(force, milestones(force), name, goal) or nil
end

return progression
