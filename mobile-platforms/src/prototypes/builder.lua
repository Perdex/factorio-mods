-- The builder inserter: picks up only what it can build in front of it and
-- builds it (runtime/builder.lua). The base burner inserter, tinted, dropping
-- into a hidden 1-slot chest on the tile in front.
-- And its opposite, the deconstructor inserter: takes apart the building at
-- its pickup spot, emptying it first (runtime/deconstructor.lua). The base
-- burner inserter tinted red.
local pusher = require("shared.pusher")

local tint = {r = 0.95, g = 0.75, b = 0.35}
local deconstructor_tint = {r = 0.95, g = 0.4, b = 0.35}

local function tinted_inserter(name, colour)
  local inserter = table.deepcopy(data.raw.inserter["burner-inserter"])
  inserter.name = name
  inserter.minable = {mining_time = 0.1, result = name}
  inserter.fast_replaceable_group = nil
  inserter.next_upgrade = nil
  for _, picture in ipairs({"platform_picture", "hand_base_picture", "hand_closed_picture", "hand_open_picture"}) do
    local sprite = inserter[picture]
    if sprite then
      if sprite.sheet then
        sprite.sheet.tint = colour
      else
        sprite.tint = colour
      end
    end
  end
  return inserter
end

local builder = tinted_inserter(pusher.builder, tint)
local deconstructor = tinted_inserter(pusher.deconstructor, deconstructor_tint)
-- Its fuel is its own: it doesn't help itself to the building it empties.
deconstructor.allow_burner_leech = false

local function tinted(item_name, colour)
  local item = data.raw.item[item_name]
  return {{icon = item.icon, icon_size = item.icon_size or 64, tint = colour or tint}}
end

local function item(name, base, order, colour)
  return {
    type = "item",
    name = name,
    icons = tinted(base, colour),
    subgroup = pusher.subgroup,
    order = order,
    place_result = name,
    stack_size = 50
  }
end

local function recipe(name, ingredients)
  local result = {
    type = "recipe",
    name = name,
    categories = {"crafting"},
    enabled = false,
    energy_required = 1,
    ingredients = {},
    results = {{type = "item", name = name, amount = 1}}
  }
  for _, ingredient in ipairs(ingredients) do
    result.ingredients[#result.ingredients + 1] = {type = "item", name = ingredient[1], amount = ingredient[2]}
  end
  return result
end

-- A hidden 1-slot chest that collides with nothing: the builder drops into
-- one; the deconstructor's pickup target is one, kept empty.
local function hidden_chest(name, colour)
  return {
    type = "container",
    name = name,
    icons = tinted("burner-inserter", colour),
    hidden = true,
    flags = {"not-on-map", "not-blueprintable", "not-deconstructable", "placeable-off-grid"},
    selectable_in_game = false,
    collision_box = {{-0.45, -0.45}, {0.45, 0.45}},
    collision_mask = {layers = {}},
    inventory_size = 1,
    picture = {filename = "__core__/graphics/empty.png", width = 1, height = 1}
  }
end

data:extend({
  builder,
  item(pusher.builder, "burner-inserter", "b[pusher]-y[builder]"),
  recipe(pusher.builder, {{"burner-inserter", 1}, {"iron-gear-wheel", 3}, {"stone-brick", 2}}),
  deconstructor,
  item(pusher.deconstructor, "burner-inserter", "b[pusher]-z[deconstructor]", deconstructor_tint),
  recipe(pusher.deconstructor, {{"burner-inserter", 1}, {"iron-gear-wheel", 3}, {"stone-brick", 2}}),
  {
    type = "item",
    name = pusher.deconstructor_nothing,
    icons = tinted("burner-inserter", deconstructor_tint),
    hidden = true,
    stack_size = 1
  },
  hidden_chest(pusher.builder_chest, tint),
  hidden_chest(pusher.deconstructor_chest, deconstructor_tint)
})
