-- The resource radar: a one-use capsule that points at the nearest vein not
-- yet found on the floor it's used on (runtime/radar.lua). The base radar's
-- icon, tinted.
local radar = require("shared.radar")

local base_icon = data.raw.item["radar"]
local icons = {{icon = base_icon.icon, icon_size = base_icon.icon_size or 64, tint = {r = 1, g = 0.75, b = 0.45}}}

-- Like a fish: eaten, as it were, on use; the script does the rest.
local action = table.deepcopy(data.raw.capsule["raw-fish"].capsule_action)
action.attack_parameters.cooldown = 60
action.attack_parameters.ammo_type.action.action_delivery.target_effects = {
  {type = "play-sound", sound = {filename = "__base__/sound/radar.ogg"}}
}

data:extend({
  {
    type = "capsule",
    name = radar.item,
    icons = icons,
    subgroup = "ttc-boring",
    order = "e[radar]",
    stack_size = 10,
    capsule_action = action
  },
  {
    type = "recipe",
    name = radar.item,
    categories = {"crafting"},
    enabled = false,
    energy_required = 5,
    ingredients = {
      {type = "item", name = "advanced-circuit", amount = 5},
      {type = "item", name = "copper-cable", amount = 20},
      {type = "item", name = "steel-plate", amount = 5}
    },
    results = {{type = "item", name = radar.item, amount = 1}}
  }
})

return {icons = icons}
