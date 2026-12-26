-- Pushers (shared/pusher.lua): 1x1 assembling machines whose fixed recipe is
-- one push, which gives them their pace, fuel use and circuit condition. A
-- finished craft makes the script push (runtime/pusher.lua). Art from
-- to-the-core/tools/blender/pusher.py.
local pusher = require("shared.pusher")

local graphics = "__mobile-platforms__/graphics/"

local function sheet(tier, column)
  local function layer(suffix, shadow)
    return {
      filename = graphics .. "entities/" .. tier.sprite .. "-pusher" .. suffix .. ".png",
      width = 128,
      height = 128,
      x = column * 128,
      scale = 0.5,
      frame_count = 1,
      draw_as_shadow = shadow
    }
  end
  return {layers = {layer("", nil), layer("-shadow", true)}}
end

local prototypes = {
  {type = "recipe-category", name = pusher.recipe_category},
  -- What a push "makes", so nothing real shows as its product.
  {
    type = "item",
    name = pusher.push_item,
    icon = graphics .. "icons/burner-pusher.png",
    icon_size = 64,
    hidden = true,
    subgroup = pusher.subgroup,
    stack_size = 1
  }
}
for name, tier in pairs(pusher.tiers) do
  local icon = graphics .. "icons/" .. tier.sprite .. "-pusher.png"
  prototypes[#prototypes + 1] = {
    type = "assembling-machine",
    name = name,
    icon = icon,
    icon_size = 64,
    flags = {"placeable-neutral", "placeable-player", "player-creation"},
    minable = {mining_time = 0.3, result = name},
    -- Tiers build over each other; settings carry over (runtime/entity_settings.lua).
    fast_replaceable_group = "ttc-pusher",
    next_upgrade = tier.upgrade,
    max_health = 200,
    collision_box = {{-0.4, -0.4}, {0.4, 0.4}},
    selection_box = {{-0.5, -0.5}, {0.5, 0.5}},
    crafting_categories = {pusher.recipe_category},
    fixed_recipe = name .. "-push",
    -- The push recipe's icon would sit over the pusher in alt mode.
    show_recipe_icon = false,
    show_recipe_icon_on_map = false,
    crafting_speed = 1,
    energy_usage = tier.energy,
    energy_source = tier.burner and {
      type = "burner",
      fuel_categories = {"chemical"},
      effectivity = 1,
      fuel_inventory_size = 1,
      emissions_per_minute = {pollution = 1}
    } or {type = "electric", usage_priority = "secondary-input", emissions_per_minute = {pollution = 1}},
    graphics_set = {
      animation = {north = sheet(tier, 0), east = sheet(tier, 1), south = sheet(tier, 2), west = sheet(tier, 3)}
    },
    -- Square crafting machines are only rotatable with a fluid box.
    fluid_boxes = {{production_type = "input", volume = 1, pipe_connections = {}}},
    circuit_wire_max_distance = default_circuit_wire_max_distance,
    circuit_connector = circuit_connector_definitions.create_vector(universal_connector_template, {
      {variation = 18, main_offset = util.by_pixel(0, 4), shadow_offset = util.by_pixel(4, 6), show_shadow = true},
      {variation = 18, main_offset = util.by_pixel(0, 4), shadow_offset = util.by_pixel(4, 6), show_shadow = true},
      {variation = 18, main_offset = util.by_pixel(0, 4), shadow_offset = util.by_pixel(4, 6), show_shadow = true},
      {variation = 18, main_offset = util.by_pixel(0, 4), shadow_offset = util.by_pixel(4, 6), show_shadow = true}
    }),
    module_slots = 0,
    allowed_effects = {},
    impact_category = "metal"
  }
  prototypes[#prototypes + 1] = {
    type = "item",
    name = name,
    icon = icon,
    icon_size = 64,
    subgroup = pusher.subgroup,
    order = "b[pusher]-" .. tier.sprite,
    place_result = name,
    stack_size = 20
  }
  -- One push: nothing goes in or comes out (the amount-0 hidden product makes the
  -- machine count finished crafts).
  prototypes[#prototypes + 1] = {
    type = "recipe",
    name = name .. "-push",
    icon = icon,
    icon_size = 64,
    subgroup = pusher.subgroup,
    order = "b[pusher]-push-" .. tier.sprite,
    categories = {pusher.recipe_category},
    enabled = true,
    hide_from_player_crafting = true,
    allow_decomposition = false,
    energy_required = tier.push_time,
    ingredients = {},
    results = {{type = "item", name = pusher.push_item, amount = 0}}
  }
end

local function recipe(name, ingredients)
  local result = {
    type = "recipe",
    name = name,
    categories = {"crafting"},
    enabled = false,
    energy_required = 3,
    ingredients = {},
    results = {{type = "item", name = name, amount = 1}}
  }
  for _, ingredient in ipairs(ingredients) do
    result.ingredients[#result.ingredients + 1] = {type = "item", name = ingredient[1], amount = ingredient[2]}
  end
  return result
end

prototypes[#prototypes + 1] = recipe("ttc-burner-pusher", {{"wood", 5}, {"stone-brick", 5}})
-- No burner pusher (wood) inside: bricks for its frame.
prototypes[#prototypes + 1] = recipe("ttc-electric-pusher",
  {{"stone-brick", 5}, {"electronic-circuit", 3}, {"iron-gear-wheel", 5}})

data:extend(prototypes)
