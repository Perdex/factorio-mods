-- The builder inserter: picks up only what it can build in front of it and
-- builds it (runtime/builder.lua). The base burner inserter (mechanical in this
-- mod, see prototypes/items.lua), tinted, dropping into a hidden 1-slot chest on
-- the tile in front.
local pusher = require("shared.pusher")

local builder = table.deepcopy(data.raw.inserter["burner-inserter"])
local tint = {r = 0.95, g = 0.75, b = 0.35}
builder.name = pusher.builder
builder.minable = {mining_time = 0.1, result = pusher.builder}
builder.fast_replaceable_group = nil
builder.next_upgrade = nil
for _, picture in ipairs({"platform_picture", "hand_base_picture", "hand_closed_picture", "hand_open_picture"}) do
  local sprite = builder[picture]
  if sprite then
    if sprite.sheet then
      sprite.sheet.tint = tint
    else
      sprite.tint = tint
    end
  end
end

local function tinted(item_name)
  local item = data.raw.item[item_name]
  return {{icon = item.icon, icon_size = item.icon_size or 64, tint = tint}}
end

local function item(name, base, order)
  return {
    type = "item",
    name = name,
    icons = tinted(base),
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

data:extend({
  builder,
  item(pusher.builder, "burner-inserter", "b[pusher]-y[builder]"),
  recipe(pusher.builder, {{"burner-inserter", 1}, {"iron-gear-wheel", 3}, {"stone-brick", 2}}),
  {
    type = "container",
    name = pusher.builder_chest,
    icons = tinted("burner-inserter"),
    hidden = true,
    flags = {"not-on-map", "not-blueprintable", "not-deconstructable", "placeable-off-grid"},
    selectable_in_game = false,
    collision_box = {{-0.45, -0.45}, {0.45, 0.45}},
    collision_mask = {layers = {}},
    inventory_size = 1,
    picture = {filename = "__core__/graphics/empty.png", width = 1, height = 1}
  }
})
