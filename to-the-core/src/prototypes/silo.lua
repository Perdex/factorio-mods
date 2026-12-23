-- The silo survey stake (runtime/silo.lua): marks where the rocket silo goes
-- through the floors. Unlocked with the base game's rocket silo technology.
local silo = require("shared.silo")

local icon = {{icon = "__base__/graphics/icons/rocket-silo.png", icon_size = 64, tint = {r = 1, g = 0.85, b = 0.55}}}

data:extend({
  {
    type = "simple-entity-with-owner",
    name = silo.stake,
    icons = icon,
    flags = {"placeable-neutral", "placeable-player", "player-creation", "not-rotatable"},
    minable = {mining_time = 0.5, result = silo.stake},
    max_health = 100,
    -- On the shaft's middle tile, which is broken through too: nothing
    -- collides with it.
    collision_box = {{-0.3, -0.3}, {0.3, 0.3}},
    collision_mask = {layers = {}},
    selection_box = {{-0.5, -0.5}, {0.5, 0.5}},
    render_layer = "object",
    picture = {
      filename = "__base__/graphics/icons/rocket-silo.png",
      width = 64,
      height = 64,
      scale = 0.4,
      tint = {r = 1, g = 0.85, b = 0.55}
    }
  },
  {
    type = "item",
    name = silo.stake,
    icons = icon,
    subgroup = "ttc-boring",
    order = "f[silo]-a[stake]",
    place_result = silo.stake,
    stack_size = 1
  },
  {
    type = "recipe",
    name = silo.stake,
    categories = {"crafting"},
    enabled = false,
    energy_required = 2,
    ingredients = {
      {type = "item", name = "steel-plate", amount = 5},
      {type = "item", name = "iron-stick", amount = 10}
    },
    results = {{type = "item", name = silo.stake, amount = 1}}
  }
})

local technology = data.raw.technology["rocket-silo"]
if technology then
  technology.effects = technology.effects or {}
  table.insert(technology.effects, 1, {type = "unlock-recipe", recipe = silo.stake})
end
