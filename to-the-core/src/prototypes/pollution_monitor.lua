-- The pollution monitor (runtime/pollution.lua): a constant combinator the
-- script keeps set to its chunk's pollution, as the "Pollution" signal, and
-- whose value it shows above it. Its own on/off switch turns the output off.
-- Comes on floor 2, before copper: no circuits in it, and it shows its value
-- even before there are wires to read it with.
local graphics = "__to-the-core__/graphics/"
local tint = {r = 0.78, g = 0.66, b = 0.45}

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

local monitor = table.deepcopy(data.raw["constant-combinator"]["constant-combinator"])
monitor.name = "ttc-pollution-monitor"
monitor.minable = {mining_time = 0.1, result = "ttc-pollution-monitor"}
monitor.fast_replaceable_group = nil
monitor.next_upgrade = nil
monitor.icons = {{icon = monitor.icon, icon_size = monitor.icon_size or 64, tint = tint}}
monitor.icon = nil
tint_layers(monitor.sprites)

local item = table.deepcopy(data.raw.item["constant-combinator"])
item.name = "ttc-pollution-monitor"
item.place_result = "ttc-pollution-monitor"
item.icons = {{icon = item.icon, icon_size = item.icon_size or 64, tint = tint}}
item.icon = nil
item.order = (item.order or "") .. "-ttc-pollution-monitor"

data:extend({
  monitor,
  item,
  {
    type = "recipe",
    name = "ttc-pollution-monitor",
    enabled = false,
    energy_required = 2,
    ingredients = {
      {type = "item", name = "iron-plate", amount = 5},
      {type = "item", name = "ttc-glass", amount = 2},
      {type = "item", name = "stone-brick", amount = 2}
    },
    results = {{type = "item", name = "ttc-pollution-monitor", amount = 1}}
  },
  {
    type = "virtual-signal",
    name = "ttc-pollution",
    icon = graphics .. "icons/air-vent.png",
    icon_size = 64,
    subgroup = "virtual-signal",
    order = "z[ttc]-pollution"
  }
})
