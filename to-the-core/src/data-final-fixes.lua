require("prototypes.progression")
require("prototypes.undergrounds")
require("prototypes.power")
require("prototypes.void_edges")
-- Underground absorbs no pollution (prototypes/underground.lua): the rock,
-- and mobile floor wherever it goes.
for _, name in ipairs({"out-of-map", "ttc-mobile-floor"}) do
  if data.raw.tile[name] then
    data.raw.tile[name].absorptions_per_second = {pollution = 0}
  end
end
-- Flippable (F, G), like almost everything in the base game: what has pipe
-- connections swaps their sides; bores flip to no effect rather than
-- refusing. Grinders and the winnower
-- have no direction, so, like a stone furnace, nothing to flip.
for type_name, names in pairs({
  ["assembling-machine"] = {"ttc-air-pump", "ttc-air-exchanger", "ttc-oil-separator"},
  furnace = {"ttc-core-drill", "ttc-mk1-bore", "ttc-mk2-bore", "ttc-mk3-bore"}
}) do
  for _, name in ipairs(names) do
    local prototype = data.raw[type_name][name]
    if prototype then
      prototype.use_mirroring = true
    end
  end
end
-- Most buildings off the surface: once every entity is known.
require("prototypes.surface")
-- Only belts, inserters and pipes on low pipes: once every building is known.
require("prototypes.low_pipe_on_top")
-- Fluid handling comes on floor 3; floor 4's fluids are barrelled from the
-- technology that first makes each of them (the barrel recipes are made in
-- the base game's data-updates).
do
  local barrelled_by = {
    ["crude-oil"] = "oil-gathering",
    ["petroleum-gas"] = "oil-processing",
    ["ttc-coolant"] = "oil-processing",
    ["heavy-oil"] = "advanced-oil-processing",
    ["light-oil"] = "advanced-oil-processing",
    ["lubricant"] = "lubricant",
    ["sulfuric-acid"] = "sulfur-processing"
  }
  local fluid_handling = data.raw.technology["fluid-handling"]
  local effects = fluid_handling and fluid_handling.effects or {}
  local kept = {}
  for _, effect in ipairs(effects) do
    local recipe = effect.recipe or ""
    local fluid = recipe:match("^empty%-(.+)%-barrel$") or recipe:match("^(.+)%-barrel$")
    local technology = fluid and data.raw.technology[barrelled_by[fluid]]
    if technology then
      technology.effects = technology.effects or {}
      table.insert(technology.effects, effect)
    else
      table.insert(kept, effect)
    end
  end
  if fluid_handling then
    fluid_handling.effects = kept
  end
end
-- A technology lists only what can be had: no recipe hidden here or by the
-- base game (the lab, which electronics unlocked).
for _, technology in pairs(data.raw.technology) do
  local effects = technology.effects or {}
  for index = #effects, 1, -1 do
    local recipe = effects[index].type == "unlock-recipe" and data.raw.recipe[effects[index].recipe]
    if recipe and recipe.hidden then
      table.remove(effects, index)
    end
  end
end
-- Last: turns the milestone technologies into ones to select.
require("prototypes.milestones")
