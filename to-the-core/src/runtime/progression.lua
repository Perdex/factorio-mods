-- Milestone technologies (prototypes/milestones.lua): no lab researches
-- them; the script moves the current research's bar towards its goal and
-- finishes it once the goal is met.
--   - Counted goals count only what's produced (or built) while the
--     technology is the current research; switching away keeps what it has.
--   - Steering goals (first of a kind, floors reached, discoveries) count
--     everything so far.
-- Production is read from the force's statistics, summed over its
-- surfaces, so it counts machines as well as hand crafting, and what bores
-- dig (runtime/wear.lua records it).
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
local function total(force, goal)
  local sum = 0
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
    state.progress[state.current] = (state.progress[state.current] or 0) + math.max(0, now - (state.seen or now))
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
  end
  return state.progress[name] or 0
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
  if amount >= goal.count then
    state.progress[name] = nil
    state.current = nil
    research.researched = true
  else
    force.research_progress = math.min(0.999, amount / goal.count)
  end
end

function progression.tick()
  for _, force in pairs(game.forces) do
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
