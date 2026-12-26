-- The hole drill (runtime/hole_drill.lua, shared/hole_drill.lua): a 1x2
-- electric furnace whose bit is its front tile. Like the core drill, any
-- drill head picks its dig recipe (one craft is one head's life), and the
-- floor's drops come out per hit; the fluid the shaft took is piped in at
-- its back.
local layers = require("shared.layers")
local drill_config = require("shared.hole_drill")

local graphics = "__to-the-core__/graphics/"
local icon = {{icon = graphics .. "icons/hole-drill.png", icon_size = 64}}

-- Rendered by tools/silo_gfx.py: 8 frames of 4x4 tiles, centred on the body,
-- the auger turning; a shadow per direction.
local function sheet(direction)
  return {
    layers = {
      {filename = graphics .. "entities/hole-drill-" .. direction .. ".png", width = 256, height = 256,
        frame_count = 8, line_length = 8, animation_speed = 0.5, scale = 0.5},
      {filename = graphics .. "entities/hole-drill-" .. direction .. "-shadow.png", width = 256, height = 256,
        frame_count = 1, repeat_count = 8, scale = 0.5, draw_as_shadow = true}
    }
  }
end

local pump = data.raw.pump["pump"]

-- Every drop any shaft gives, as products the game never makes itself
-- (amount 0), so the output slots take them; hardened stone, which doesn't
-- stack, gets a few.
local output_slots, seen = {}, {}
for _, layer in ipairs(layers) do
  for _, drop in ipairs(layer.shaft.drops) do
    if not seen[drop.name] then
      seen[drop.name] = true
      for _ = 1, drop.name == "ttc-hardened-stone" and 6 or 1 do
        output_slots[#output_slots + 1] = {type = "item", name = drop.name, amount = 0}
      end
    end
  end
end

data:extend({
  {
    type = "recipe-category",
    name = drill_config.recipe_category
  },
  {
    type = "furnace",
    name = drill_config.name,
    icons = icon,
    flags = {"placeable-neutral", "placeable-player", "player-creation"},
    minable = {mining_time = 0.5, result = drill_config.name},
    max_health = 300,
    corpse = "pump-remnants",
    dying_explosion = "pump-explosion",
    collision_box = {{-0.35, -0.9}, {0.35, 0.9}},
    selection_box = {{-0.5, -1}, {0.5, 1}},
    crafting_categories = {drill_config.recipe_category},
    source_inventory_size = 1,
    result_inventory_size = #output_slots,
    cant_insert_at_source_message_key = "ttc.core-drill-needs-drill-head",
    crafting_speed = drill_config.crafting_speed,
    energy_usage = drill_config.energy,
    energy_source = {
      type = "electric",
      usage_priority = "secondary-input",
      emissions_per_minute = {pollution = 4}
    },
    graphics_set = {animation = {north = sheet("north"), east = sheet("east"), south = sheet("south"),
      west = sheet("west")}},
    -- The shaft's fluid, drawn by the script per hit, piped in at the back.
    fluid_boxes = {
      {
        production_type = "input",
        volume = 200,
        pipe_covers = pipecoverspictures(),
        pipe_connections = {{flow_direction = "input", direction = defines.direction.south, position = {0, 0.5}}}
      }
    },
    return_ingredients_on_change = true,
    -- Wires as a pump's (also 1x2, turned the same ways): the furnace's own
    -- circuit settings (enable condition, contents), and the panel's hits
    -- on the tile under the bit (runtime/hole_drill.lua).
    circuit_wire_max_distance = default_circuit_wire_max_distance,
    circuit_connector = circuit_connector_definitions["pump"],
    module_slots = 0,
    allowed_effects = {},
    working_sound = pump.working_sound,
    impact_category = "metal"
  },
  {
    type = "item",
    name = drill_config.name,
    icons = icon,
    subgroup = "ttc-boring",
    order = "e[transfer]-d[drill_config-drill]",
    place_result = drill_config.name,
    stack_size = 20
  },
  {
    type = "recipe",
    name = drill_config.name,
    categories = {"crafting"},
    enabled = false,
    energy_required = 5,
    ingredients = {
      {type = "item", name = "steel-plate", amount = 10},
      {type = "item", name = "iron-gear-wheel", amount = 10},
      {type = "item", name = "electronic-circuit", amount = 5},
      {type = "item", name = "pipe", amount = 2}
    },
    results = {{type = "item", name = drill_config.name, amount = 1}}
  }
})

for head_name in pairs(require("shared.bore").heads) do
  local head = drill_config.recipe_heads[drill_config.recipe_name(head_name)]
  local item = data.raw.item[head.item]
  data:extend({
    {
      type = "recipe",
      name = drill_config.recipe_name(head_name),
      localised_name = {"ttc.hole-recipe-name", {"item-name." .. head.item}},
      localised_description = {"ttc.shaft-recipe-description", tostring(head.durability)},
      icons = item.icons or {{icon = item.icon, icon_size = item.icon_size or 64}},
      subgroup = "ttc-boring",
      order = "d[hole-drill]-" .. head.durability,
      categories = {drill_config.recipe_category},
      enabled = true,
      hide_from_player_crafting = true,
      allow_decomposition = false,
      allow_productivity = false,
      energy_required = head.durability * head.hit_time,
      ingredients = {{type = "item", name = head.item, amount = 1}},
      results = output_slots
    }
  })
end
