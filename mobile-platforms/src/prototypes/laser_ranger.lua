-- The laser ranger (shared/laser_ranger.lua): a constant combinator, turned
-- the way it looks, that the script keeps set to the distance it measures.
-- Nothing to set by hand: it opens no window (runtime/laser_ranger.lua).
local config = require("shared.laser_ranger")
local pusher = require("shared.pusher")

local tint = {r = 1, g = 0.55, b = 0.5}

local function tint_layers(sprite)
  if type(sprite) ~= "table" then
    return
  end
  if sprite.filename and not sprite.draw_as_shadow then
    sprite.tint = tint
  end
  for _, value in pairs(sprite) do
    if type(value) == "table" then
      tint_layers(value)
    end
  end
end

local ranger = table.deepcopy(data.raw["constant-combinator"]["constant-combinator"])
ranger.name = config.name
ranger.minable = {mining_time = 0.1, result = config.name}
ranger.fast_replaceable_group = nil
ranger.next_upgrade = nil
ranger.icons = {{icon = ranger.icon, icon_size = ranger.icon_size or 64, tint = tint}}
ranger.icon = nil
tint_layers(ranger.sprites)

local item = table.deepcopy(data.raw.item["constant-combinator"])
item.name = config.name
item.place_result = config.name
item.icons = {{icon = item.icon, icon_size = item.icon_size or 64, tint = tint}}
item.icon = nil
item.subgroup = pusher.subgroup
item.order = "b[pusher]-z[laser-ranger]"

data:extend({
  ranger,
  item,
  {
    type = "recipe",
    name = config.name,
    enabled = false,
    energy_required = 2,
    ingredients = {
      {type = "item", name = "electronic-circuit", amount = 5},
      {type = "item", name = "iron-plate", amount = 5},
      {type = "item", name = "copper-cable", amount = 5}
    },
    results = {{type = "item", name = config.name, amount = 1}}
  }
})
