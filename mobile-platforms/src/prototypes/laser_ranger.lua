-- The laser ranger (shared/laser_ranger.lua): a constant combinator, turned
-- the way it looks, that the script keeps set to the distance it measures.
-- Nothing to set by hand: it opens no window (runtime/laser_ranger.lua). Art
-- from to-the-core/tools/blender/laser_ranger.py.
local config = require("shared.laser_ranger")
local pusher = require("shared.pusher")

local graphics = "__mobile-platforms__/graphics/"
local icon = graphics .. "icons/laser-ranger.png"
local directions = {"north", "east", "south", "west"}

-- The wire terminals' tops, built facing east (x forward, y to the right, z
-- up, in tiles): laser_ranger.py's TERMINALS.
local terminals = {red = {-0.3, -0.13, 0.3}, green = {-0.3, 0.13, 0.3}}
-- (forward, right) on the ground for each direction.
local axes = {
  north = {{0, -1}, {1, 0}},
  east = {{1, 0}, {0, 1}},
  south = {{0, 1}, {-1, 0}},
  west = {{-1, 0}, {0, -1}}
}
-- Height lifts a point 0.7 tiles up the screen a tile; the sun in the west
-- throws its shadow 0.65 tiles east a tile.
local rise, throw = 0.7, 0.5 / 0.77

local function connection_points(direction)
  local forward, right = axes[direction][1], axes[direction][2]
  local points = {wire = {}, shadow = {}}
  for colour, point in pairs(terminals) do
    local x = point[1] * forward[1] + point[2] * right[1]
    local y = point[1] * forward[2] + point[2] * right[2]
    points.wire[colour] = {x, y - point[3] * rise}
    points.shadow[colour] = {x + point[3] * throw, y}
  end
  return points
end

local function sheet(column)
  local function layer(suffix, shadow)
    return {
      filename = graphics .. "entities/laser-ranger" .. suffix .. ".png",
      width = 128,
      height = 128,
      x = column * 128,
      scale = 0.5,
      draw_as_shadow = shadow
    }
  end
  return {layers = {layer("", nil), layer("-shadow", true)}}
end

local ranger = table.deepcopy(data.raw["constant-combinator"]["constant-combinator"])
ranger.name = config.name
ranger.icon = icon
ranger.icon_size = 64
ranger.icons = nil
ranger.minable = {mining_time = 0.1, result = config.name}
ranger.fast_replaceable_group = nil
ranger.next_upgrade = nil
ranger.sprites = {}
ranger.circuit_wire_connection_points = {}
for column, direction in ipairs(directions) do
  ranger.sprites[direction] = sheet(column - 1)
  ranger.circuit_wire_connection_points[column] = connection_points(direction)
end
-- Its laser glows in the sprite; the combinator's activity lamp sits
-- elsewhere.
ranger.activity_led_sprites = nil

local item = table.deepcopy(data.raw.item["constant-combinator"])
item.name = config.name
item.place_result = config.name
item.icon = icon
item.icon_size = 64
item.icons = nil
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
