-- The air vent (runtime/pollution.lua): a hole in the ceiling to the floor
-- below, under a steel bunker whose air path is convoluted enough to keep
-- the surface's radiation out. It evens out the pollution of its chunk and
-- the one below. Art from tools/air_vent_gfx.py.
local graphics = "__to-the-core__/graphics/"

data:extend({
  {
    type = "simple-entity-with-owner",
    name = "ttc-air-vent",
    icon = graphics .. "icons/air-vent.png",
    icon_size = 64,
    flags = {"placeable-neutral", "placeable-player", "player-creation"},
    minable = {mining_time = 0.5, result = "ttc-air-vent"},
    max_health = 300,
    corpse = "small-remnants",
    collision_box = {{-0.9, -0.9}, {0.9, 0.9}},
    selection_box = {{-1, -1}, {1, 1}},
    render_layer = "object",
    impact_category = "metal",
    picture = {
      layers = {
        {
          filename = graphics .. "entities/air-vent.png",
          width = 192,
          height = 192,
          shift = {0, -0.5},
          scale = 0.5
        },
        {
          filename = graphics .. "entities/air-vent-shadow.png",
          width = 256,
          height = 192,
          shift = {0, -0.5},
          scale = 0.5,
          draw_as_shadow = true
        }
      }
    }
  },
  {
    type = "item",
    name = "ttc-air-vent",
    icon = graphics .. "icons/air-vent.png",
    icon_size = 64,
    subgroup = "ttc-boring",
    order = "f[grinding]-e[air-vent]",
    place_result = "ttc-air-vent",
    stack_size = 10
  },
  {
    type = "recipe",
    name = "ttc-air-vent",
    enabled = false,
    energy_required = 5,
    ingredients = {
      {type = "item", name = "iron-plate", amount = 20},
      {type = "item", name = "stone-brick", amount = 20},
      {type = "item", name = "iron-gear-wheel", amount = 5}
    },
    results = {{type = "item", name = "ttc-air-vent", amount = 1}}
  },
  -- Pollution's own damage, and the haze over polluted ground.
  {type = "damage-type", name = "ttc-pollution"}
})

local haze = table.deepcopy(data.raw["trivial-smoke"]["smoke-fast"])
haze.name = "ttc-pollution-haze"
haze.localised_name = {"entity-name.ttc-pollution-haze"}
haze.color = {r = 0.42, g = 0.36, b = 0.24, a = 0.45}
haze.duration = 300
haze.fade_in_duration = 60
haze.fade_away_duration = 120
haze.start_scale = 1.5
haze.end_scale = 3
haze.spread_duration = 300
haze.affected_by_wind = false
haze.movement_slow_down_factor = 0.95
data:extend({haze})
