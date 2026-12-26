-- Replaces science-pack research with floor progression (shared/progression.lua).
-- Runs in data-final-fixes so the whole tree is known.
local layers = require("shared.layers")
local progression = require("shared.progression")

local removed = {}
for _, name in ipairs(progression.removed) do
  removed[name] = true
  local technology = data.raw.technology[name]
  if technology then
    technology.hidden = true
    technology.enabled = false
  end
end

for _, name in ipairs(progression.removed_items) do
  -- pairs, not ipairs: a pack with no recipe (the space science pack) still
  -- has its item hidden.
  for _, prototype in pairs({recipe = data.raw.recipe[name], item = data.raw.item[name] or data.raw.tool[name]}) do
    if prototype then
      prototype.hidden = true
      if prototype.type == "recipe" then
        prototype.enabled = false
      end
    end
  end
end

local first_packs = {}
for _, name in ipairs(progression.first_packs) do
  first_packs[name] = true
end

-- Read before the loop below rewrites them.
local base_prerequisites = {}
for name, technology in pairs(data.raw.technology) do
  base_prerequisites[name] = technology.prerequisites or {}
end

-- Adds a technology's prerequisites to `kept`, a removed one's own in its place.
local function keep_prerequisites(name, kept)
  for _, prerequisite in ipairs(base_prerequisites[name]) do
    if progression.replaced_by[prerequisite] then
      kept[progression.replaced_by[prerequisite]] = true
    elseif not removed[prerequisite] then
      kept[prerequisite] = true
    elseif not first_packs[prerequisite] then
      keep_prerequisites(prerequisite, kept)
    end
  end
end

-- The floor something is first dug up on, walls or veins.
local function drop_floor(item)
  for index, layer in ipairs(layers) do
    local sources = {layer}
    for _, vein in ipairs(layer.veins or {}) do
      sources[#sources + 1] = vein
    end
    for _, source in ipairs(sources) do
      for _, drop in ipairs(source.drops) do
        if drop.name == item then
          return index
        end
      end
    end
  end
end

-- Dug up by the bores: the game's own craft trigger doesn't see it (the
-- script puts it in the statistics, runtime/wear.lua).
local function dug(item)
  return drop_floor(item) ~= nil
end

local function floor_technology(floor)
  assert(floor <= #layers, "no floor " .. floor)
  return "ttc-reach-floor-" .. floor
end

local function tree_prerequisites(name, technology, trigger)
  -- Set outright, the base game's left out.
  if trigger.prerequisites then
    return trigger.prerequisites
  end
  local kept = {}
  keep_prerequisites(name, kept)
  if trigger.discover then
    -- Researched the moment it's found, whatever else is done.
    kept = {[floor_technology(drop_floor(trigger.discover))] = true}
  elseif trigger.floor then
    kept[floor_technology(trigger.floor)] = true
  end
  for _, prerequisite in ipairs(trigger.after or {}) do
    kept[prerequisite] = true
  end
  local sorted = {}
  for prerequisite in pairs(kept) do
    sorted[#sorted + 1] = prerequisite
  end
  table.sort(sorted)
  return sorted
end

-- What would still cost science (the space science pack's endless levels)
-- has no floor to come with: out of the game.
for name, technology in pairs(data.raw.technology) do
  if technology.unit and not progression.triggers[name] and not removed[name] and name:sub(1, 4) ~= "ttc-" then
    technology.hidden = true
    technology.enabled = false
  end
end

-- Scripted triggers: technology -> what the script waits for.
local goals = {}
for name, technology in pairs(data.raw.technology) do
  local trigger = progression.triggers[name] or {}
  if name:sub(1, 4) ~= "ttc-" then
    technology.prerequisites = tree_prerequisites(name, technology, trigger)
  end

  if trigger.craft or trigger.craft_fluid or trigger.build or trigger.floor or trigger.discover or trigger.kill
    or trigger.craft_all then
    technology.unit = nil
    if trigger.floor then
      technology.research_trigger = {
        type = "scripted",
        trigger_description = {"ttc-trigger.reach-floor", tostring(trigger.floor)},
        icon = "__to-the-core__/graphics/icons/core-drill.png",
        icon_size = 64
      }
      goals[name] = {kind = "floor", floor = trigger.floor, count = 1}
    elseif trigger.craft and dug(trigger.craft) then
      local item = data.raw.item[trigger.craft]
      technology.research_trigger = {
        type = "scripted",
        trigger_description = {"ttc-trigger.produce", tostring(trigger.count), "[item=" .. trigger.craft .. "]"},
        icon = item.icon,
        icon_size = item.icon_size or 64
      }
      goals[name] = {kind = "produce", name = trigger.craft, count = trigger.count}
    elseif trigger.craft then
      technology.research_trigger = {type = "craft-item", item = trigger.craft, count = trigger.count}
    elseif trigger.craft_fluid then
      technology.research_trigger = {type = "craft-fluid", fluid = trigger.craft_fluid, amount = trigger.amount}
    elseif trigger.build then
      technology.research_trigger = {type = "build-entity", entity = trigger.build}
    elseif trigger.kill then
      technology.research_trigger = {
        type = "scripted",
        trigger_description = {"ttc-trigger.kill", tostring(trigger.kill)},
        icon = "__base__/graphics/icons/small-biter.png",
        icon_size = 64
      }
      goals[name] = {kind = "kill", count = trigger.kill}
    elseif trigger.craft_all then
      local first = data.raw.item[trigger.craft_all[1][1]]
      local list
      local goal = {kind = "craft-all", parts = {}, count = 0}
      for _, part in ipairs(trigger.craft_all) do
        local text = part[2] .. " [item=" .. part[1] .. "]"
        list = list and {"ttc-trigger.and", list, text} or text
        goal.parts[#goal.parts + 1] = {name = part[1], count = part[2]}
        goal.count = goal.count + part[2]
      end
      technology.research_trigger = {
        type = "scripted",
        trigger_description = {"ttc-trigger.craft-all", list},
        icon = first.icon,
        icon_size = first.icon_size or 64
      }
      goals[name] = goal
    elseif trigger.discover then
      technology.research_trigger = {
        type = "scripted",
        trigger_description = {"ttc-trigger.discover", "[item=" .. trigger.discover .. "]"},
        icon = data.raw.item[trigger.discover].icon,
        icon_size = 64
      }
      goals[name] = {kind = "discover", name = trigger.discover, count = 1}
    end
  end
end

-- The first of a resource dug up (`unlocks` in shared/layers.lua).
for _, layer in ipairs(layers) do
  for _, unlock in ipairs(layer.unlocks or {}) do
    goals[unlock.technology] = {kind = "discover", name = unlock.item, count = 1}
  end
end

-- The scripted triggers, for the runtime (runtime/progression.lua) and the
-- tests.
data:extend({{type = "mod-data", name = "ttc-triggers", data = {goals = goals}}})
