-- The pollution monitor (runtime/pollution.lua): a constant combinator the
-- script keeps set to its chunk's pollution, as one signal (the "Pollution"
-- signal unless set otherwise), dressed as a display panel that shows the
-- value where a panel shows its icon. Its window is the script's own: the
-- pollution in its chunk, and the signal to put it out on (a key bound to
-- the game's "open" opens it; the combinator's own never does).
-- Comes on floor 2, before copper: no circuits in it, and it shows its value
-- even before there are wires to read it with.
local graphics = "__to-the-core__/graphics/"
local tint = {r = 0.78, g = 0.66, b = 0.45}

local panel = data.raw["display-panel"]["display-panel"]

local monitor = table.deepcopy(data.raw["constant-combinator"]["constant-combinator"])
monitor.name = "ttc-pollution-monitor"
monitor.minable = {mining_time = 0.1, result = "ttc-pollution-monitor"}
monitor.fast_replaceable_group = nil
monitor.next_upgrade = nil
monitor.icons = {{icon = panel.icon, icon_size = panel.icon_size or 64, tint = tint}}
monitor.icon = nil
monitor.collision_box = table.deepcopy(panel.collision_box)
monitor.selection_box = table.deepcopy(panel.selection_box)
monitor.corpse = panel.corpse
monitor.dying_explosion = panel.dying_explosion
monitor.max_health = panel.max_health
monitor.sprites = table.deepcopy(panel.sprites)
monitor.activity_led_sprites = nil
monitor.activity_led_light = nil
monitor.activity_led_light_offsets = {{0, 0}, {0, 0}, {0, 0}, {0, 0}}
monitor.circuit_wire_connection_points = {}
for index, connector in ipairs(panel.circuit_connector) do
  monitor.circuit_wire_connection_points[index] = table.deepcopy(connector.points)
end
monitor.circuit_wire_max_distance = panel.circuit_wire_max_distance
monitor.water_reflection = table.deepcopy(panel.water_reflection)
-- No alt-mode icon of its signal: the face shows only the number.
monitor.icon_draw_specification = {scale = 0, scale_for_many = 0}

local item = table.deepcopy(data.raw.item["constant-combinator"])
item.name = "ttc-pollution-monitor"
item.place_result = "ttc-pollution-monitor"
item.icons = {{icon = panel.icon, icon_size = panel.icon_size or 64, tint = tint}}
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
  },
  -- Opening a monitor (the game's own "open" control) opens the script's
  -- window for it.
  {
    type = "custom-input",
    name = "ttc-open-pollution-monitor",
    key_sequence = "",
    linked_game_control = "open-gui",
    consuming = "none"
  }
})
