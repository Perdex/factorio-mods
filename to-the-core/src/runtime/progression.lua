-- Scripted trigger technologies (prototypes/progression.lua): the game
-- researches the others by their own triggers; these the script researches
-- once their trigger is met and their prerequisites are done. Like the
-- game's own triggers they can't be queued, and need no choosing.
--   - Conditions (a floor reached, a discovery) count everything so far.
--   - Counts (enemies killed, so many of each of a few items, items dug
--     up) count from when the technology becomes available: its
--     prerequisites done.
-- Production is read from the force's statistics, summed over its
-- surfaces, so it counts machines as well as hand crafting, and what bores
-- dig (runtime/wear.lua records it). Kills too: enemies only (biters,
-- spitters, nests and worms), by turrets as well as by hand.
local progression = {}

local goals = prototypes.mod_data["ttc-triggers"].data.goals

-- How often triggers are checked, in ticks.
progression.interval = 60

-- Per force: where each counted technology's count started.
local function starts(force)
  storage.ttc.trigger_starts = storage.ttc.trigger_starts or {}
  local all = storage.ttc.trigger_starts
  all[force.index] = all[force.index] or {}
  return all[force.index]
end

local enemy_types = {["unit"] = true, ["unit-spawner"] = true, ["turret"] = true, ["segmented-unit"] = true,
  ["spider-unit"] = true}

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

local function produced(force, item)
  local sum = 0
  for _, surface in pairs(game.surfaces) do
    sum = sum + force.get_item_production_statistics(surface).get_input_count(item)
  end
  return sum
end

-- All of what a goal counts the force has done so far: a number, or for
-- several items their totals by name.
local function total(force, goal)
  if goal.kind == "kill" then
    local sum = 0
    for _, surface in pairs(game.surfaces) do
      sum = sum + enemies_killed(force.get_kill_count_statistics(surface))
    end
    return sum
  elseif goal.kind == "craft-all" then
    local sums = {}
    for _, part in ipairs(goal.parts) do
      sums[part.name] = produced(force, part.name)
    end
    return sums
  end
  return produced(force, goal.name)
end

local function counted(goal)
  return goal.kind == "kill" or goal.kind == "craft-all" or goal.kind == "produce"
end

-- How far the technology is: an amount of the goal's count (each part up
-- to its own count). Counts start from `start`.
local function reached(force, goal, start)
  if goal.kind == "floor" then
    -- Its floor is among its prerequisites.
    return goal.count
  end
  local now = total(force, goal)
  if goal.kind == "craft-all" then
    local sum = 0
    for _, part in ipairs(goal.parts) do
      sum = sum + math.min(part.count, now[part.name] - ((start or {})[part.name] or 0))
    end
    return sum
  end
  return now - (counted(goal) and start or 0)
end

local function ready(technology)
  for _, prerequisite in pairs(technology.prerequisites) do
    if not prerequisite.researched then
      return false
    end
  end
  return true
end

local names = {}
for name in pairs(goals) do
  names[#names + 1] = name
end
table.sort(names)

-- Researches every scripted technology that's ready and met; counted ones
-- start counting the moment they're ready.
function progression.check(force)
  local start = starts(force)
  -- One finished can make others ready: go round until nothing changes.
  local changed = true
  while changed do
    changed = false
    for _, name in ipairs(names) do
      local technology = force.technologies[name]
      if technology and technology.enabled and not technology.researched and ready(technology) then
        local goal = goals[name]
        if counted(goal) and start[name] == nil then
          start[name] = total(force, goal)
        end
        if reached(force, goal, start[name]) >= goal.count then
          start[name] = nil
          technology.researched = true
          changed = true
        end
      end
    end
  end
end

function progression.tick()
  for _, force in pairs(game.forces) do
    progression.check(force)
  end
end

-- What a technology's scripted trigger is (for the tests): {kind, name,
-- count, parts}.
function progression.goal(name)
  return goals[name]
end

-- How far a force is towards a scripted technology's goal, in the goal's
-- count; nil until it's available.
function progression.progress(force, name)
  local goal = goals[name]
  local start = starts(force)[name]
  if goal and (start ~= nil or not counted(goal)) then
    return reached(force, goal, start)
  end
end

return progression
