-- Technologies are chosen, not stumbled on: every technology that unlocks by
-- a milestone (a craft, a build, a fluid, enemies killed, a discovery,
-- reaching a floor)
-- becomes one to select in the research screen, costing one "milestone",
-- which no lab makes. The script moves its bar towards the goal
-- (runtime/progression.lua):
--   - counted goals (produce, build or kill so many, or so many of each of
--     a few things) count only while the technology is the current research;
--   - first-of-a-kind goals (a count of 1: the first bore, grinder, iron
--     plate, steam engine) and conditions (a floor reached, a discovery)
--     count everything so far, and finish by themselves once met (and their
--     prerequisites are done), chosen or not: choosing one only shows the
--     way.
-- Floor arrivals and halfway-down-a-shaft unlocks stay automatic, as they
-- come with an event of their own.
-- The goals go into mod-data "ttc-milestones" for the runtime and tests.
-- Runs last in data-final-fixes, after prototypes/progression.lua has set
-- the triggers.
local layers = require("shared.layers")
local progression = require("shared.progression")

local function floor_technology(floor)
  return "ttc-reach-floor-" .. floor
end

-- Scripted triggers this pass knows: technology -> {floor} or {discover}.
local scripted = {}
for name, trigger in pairs(progression.triggers) do
  if trigger.floor then
    scripted[name] = {kind = "floor", floor = trigger.floor}
  elseif trigger.discover then
    scripted[name] = {kind = "discover", name = trigger.discover}
  elseif trigger.kill then
    scripted[name] = {kind = "kill", count = trigger.kill}
  elseif trigger.craft_all then
    scripted[name] = {kind = "craft-all", parts = trigger.craft_all}
  end
end
for _, layer in ipairs(layers) do
  for _, unlock in ipairs(layer.unlocks or {}) do
    scripted[unlock.technology] = {kind = "discover", name = unlock.item}
  end
end

local function id(value)
  return type(value) == "table" and value.name or value
end

-- The goal a technology's research trigger stands for, if it's a milestone.
local function goal_of(name, trigger)
  local kind = trigger.type
  if kind == "craft-item" then
    return {kind = "craft", name = id(trigger.item), count = trigger.count or 1}
  elseif kind == "craft-fluid" then
    return {kind = "fluid", name = id(trigger.fluid), count = trigger.amount or 1}
  elseif kind == "build-entity" then
    return {kind = "build", name = id(trigger.entity), count = trigger.count or 1}
  elseif kind == "scripted" and scripted[name] then
    local known = scripted[name]
    if known.kind == "floor" then
      return {kind = "floor", floor = known.floor, technology = floor_technology(known.floor), count = 1}
    elseif known.kind == "kill" then
      return {kind = "kill", count = known.count}
    elseif known.kind == "craft-all" then
      -- Done once every part is: the count is all of theirs together.
      local goal = {kind = "craft-all", parts = {}, count = 0}
      for _, part in ipairs(known.parts) do
        goal.parts[#goal.parts + 1] = {name = part[1], count = part[2]}
        goal.count = goal.count + part[2]
      end
      return goal
    end
    return {kind = "discover", name = known.name, count = 1}
  end
end

-- The goal as the technology's description shows it.
local function goal_text(goal)
  if goal.kind == "floor" then
    return {"ttc-goal.floor", tostring(goal.floor)}
  elseif goal.kind == "discover" then
    return {"ttc-goal.discover", "[item=" .. goal.name .. "]"}
  elseif goal.kind == "kill" then
    return {"ttc-goal.kill", tostring(goal.count)}
  elseif goal.kind == "craft-all" then
    local list
    for _, part in ipairs(goal.parts) do
      local text = part.count .. " [item=" .. part.name .. "]"
      list = list and {"ttc-goal.and", list, text} or text
    end
    return {"ttc-goal.produce-all", list}
  end
  local icon = goal.kind == "fluid" and "[fluid=" .. goal.name .. "]"
    or goal.kind == "build" and "[entity=" .. goal.name .. "]"
    or "[item=" .. goal.name .. "]"
  local verb = goal.kind == "build" and "build" or "produce"
  if goal.steer then
    return {"ttc-goal.first-" .. verb, icon}
  end
  return {"ttc-goal." .. verb, tostring(goal.count), icon}
end

-- The base game's description key, which for a level in a series (name-2)
-- is the series' own.
local function base_description(name)
  return {"?", {"technology-description." .. name}, {"technology-description." .. name:gsub("%-%d+$", "")}, ""}
end

local goals = {}
for name, technology in pairs(data.raw.technology) do
  local trigger = technology.research_trigger
  local goal = trigger and not technology.hidden and technology.enabled ~= false and goal_of(name, trigger)
  if goal then
    -- First of a kind, or a condition: counts all along.
    goal.steer = goal.kind == "floor" or goal.kind == "discover" or (goal.kind ~= "fluid" and goal.count == 1)
    goals[name] = goal
    technology.research_trigger = nil
    technology.unit = {count = 1, time = 1, ingredients = {{"ttc-milestone", 1}}}
    -- The goal first: it's what the player is after.
    technology.localised_description = {"", goal_text(goal), "\n\n",
      technology.localised_description or base_description(name)}
  end
end

-- The game wants a lab for every science pack: one that's never built.
local lab = table.deepcopy(data.raw.lab["lab"])
lab.name = "ttc-milestone-lab"
lab.inputs = {"ttc-milestone"}
lab.hidden = true
lab.minable = nil
lab.next_upgrade = nil
lab.fast_replaceable_group = nil

data:extend({
  lab,
  {
    type = "tool",
    name = "ttc-milestone",
    icon = "__to-the-core__/graphics/icons/milestone.png",
    icon_size = 64,
    subgroup = "science-pack",
    order = "z[ttc-milestone]",
    stack_size = 1,
    durability = 1
  },
  {
    type = "mod-data",
    name = "ttc-milestones",
    data = {goals = goals}
  }
})
