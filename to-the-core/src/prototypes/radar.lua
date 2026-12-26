-- Resource radars: one-use capsules that point at the nearest vein not yet
-- found on their own floor (runtime/radar.lua). Each is made of what its
-- floor brings, and dear. Each its own icon (a finder of that floor's
-- materials: tools/blender/resource_radar.py), with the floor's number.
local radar = require("shared.radar")

local function icons(floor)
  return {
    {icon = "__to-the-core__/graphics/icons/resource-radar-" .. floor .. ".png", icon_size = 64},
    {icon = "__base__/graphics/icons/signal/signal_" .. floor .. ".png", icon_size = 64, scale = 0.25,
      shift = {8, 8}}
  }
end

-- What each floor's radar is made of.
local recipes = {
  [1] = {{"stone-brick", 50}, {"ttc-glass", 25}, {"wood", 10}},
  [2] = {{"iron-plate", 80}, {"iron-gear-wheel", 20}, {"ttc-glass", 20}},
  [3] = {{"electronic-circuit", 12}, {"copper-cable", 25}, {"steel-plate", 20}},
  [5] = {{"processing-unit", 10}, {"advanced-circuit", 20}, {"steel-plate", 50}},
  [6] = {{"processing-unit", 20}, {"low-density-structure", 10}, {"steel-plate", 50}}
}

-- Like a fish: eaten, as it were, on use; the script does the rest.
local action = table.deepcopy(data.raw.capsule["raw-fish"].capsule_action)
action.attack_parameters.cooldown = 60
action.attack_parameters.ammo_type.action.action_delivery.target_effects = {
  {type = "play-sound", sound = {filename = "__base__/sound/radar.ogg"}}
}

for _, entry in ipairs(radar.radars) do
  local ingredients = {}
  for _, ingredient in ipairs(recipes[entry.floor]) do
    ingredients[#ingredients + 1] = {type = "item", name = ingredient[1], amount = ingredient[2]}
  end
  data:extend({
    {
      type = "capsule",
      name = entry.item,
      localised_name = {"item-name.ttc-resource-radar", tostring(entry.floor)},
      localised_description = {"item-description.ttc-resource-radar", tostring(entry.floor)},
      icons = icons(entry.floor),
      subgroup = "ttc-resource-radars",
      order = "e[radar]-" .. entry.floor,
      stack_size = 10,
      capsule_action = action
    },
    {
      type = "recipe",
      name = entry.item,
      localised_name = {"item-name.ttc-resource-radar", tostring(entry.floor)},
      categories = {"crafting"},
      enabled = false,
      energy_required = 10,
      ingredients = ingredients,
      results = {{type = "item", name = entry.item, amount = 1}}
    }
  })
end

return {icons = icons}
