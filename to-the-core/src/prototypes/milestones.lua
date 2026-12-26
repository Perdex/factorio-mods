-- Two kinds of technology, told apart at a glance:
--   - milestones: counted goals (produce, build or kill so many, any amount
--     of a fluid, so many of each of a few things) are chosen. Each costs
--     one "milestone", which no lab makes; selected in the research screen,
--     its description states the goal, and the script moves its bar
--     counting only what's done while it's the current research
--     (runtime/progression.lua). One at a time, on purpose.
--   - trigger technologies: one thing to happen (the first bore, grinder,
--     iron plate or steam engine, a discovery, a floor reached) keep their
--     trigger, as the base game's first technologies. The script still
--     researches them once met, counting everything so far, as the moment
--     can pass (the core drill leaves the floor that gave it).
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
  if goal.kind == "kill" then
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
  if goal.doubling then
    return {"ttc-goal.produce-doubling", tostring(goal.count), icon}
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
    -- First of a kind, or a condition: counts all along, and stays a
    -- trigger technology.
    goal.steer = goal.kind == "floor" or goal.kind == "discover" or (goal.kind ~= "fluid" and goal.count == 1)
    -- An endless technology: its count doubles each level, from the level
    -- it starts at (the number its name ends in).
    if (progression.triggers[name] or {}).doubling then
      goal.doubling = true
      goal.level = tonumber(name:match("%-(%d+)$")) or 1
    end
    goals[name] = goal
    if not goal.steer then
      technology.research_trigger = nil
      technology.unit = {count = 1, time = 1, ingredients = {{"ttc-milestone", 1}}}
      -- The goal first: it's what the player is after.
      technology.localised_description = {"", goal_text(goal), "\n\n",
        technology.localised_description or base_description(name)}
    end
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
