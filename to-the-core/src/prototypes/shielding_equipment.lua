-- Radiation shielding for an armor's grid (shared/radiation.lua,
-- runtime/radiation.lua): passive plates that add to the armor's shielding
-- and slow its wear, and an active shield that keeps it all off while
-- powered. Rendered by tools/blender/radiation_shielding.py.
local radiation = require("shared.radiation")

local passive = radiation.passive_equipment
local active = radiation.active_equipment
local graphics = "__to-the-core__/graphics/"

local function percent(share)
  return tostring(math.floor(share * 100 + 0.5))
end

-- `look`: the graphics' name, passive- or active-radiation-shielding.
local function equipment(name, look, energy_source)
  return {
    -- No inventory bonus: just something the script finds in the grid.
    type = "inventory-bonus-equipment",
    name = name,
    sprite = {
      filename = graphics .. "equipment/" .. look .. ".png",
      width = 128,
      height = 128,
      priority = "medium",
      scale = 0.5
    },
    shape = {width = 2, height = 2, type = "full"},
    energy_source = energy_source,
    categories = {"armor"},
    inventory_size_bonus = 0
  }
end

local function item(name, look, order, description)
  return {
    type = "item",
    name = name,
    localised_description = description,
    icon = graphics .. "icons/" .. look .. ".png",
    icon_size = 64,
    place_as_equipment_result = name,
    subgroup = "utility-equipment",
    order = order,
    stack_size = 20
  }
end

local kw = active.power / 1000
data:extend({
  equipment(passive.name, "passive-radiation-shielding"),
  -- Its buffer holds two intervals' draw; the grid tops it up.
  equipment(active.name, "active-radiation-shielding", {
    type = "electric",
    buffer_capacity = string.format("%gkJ", kw * radiation.interval / 60 * 2),
    input_flow_limit = string.format("%gkW", kw * 2),
    usage_priority = "secondary-input"
  }),
  item(passive.name, "passive-radiation-shielding", "a[shield]-0[radiation]-a[passive]",
    {"item-description." .. passive.name, percent(passive.player), percent(passive.wear),
      tostring(math.ceil(1 / passive.wear - 1e-9))}),
  item(active.name, "active-radiation-shielding", "a[shield]-0[radiation]-b[active]",
    {"item-description." .. active.name, string.format("%g", kw)}),
  {
    type = "recipe",
    name = passive.name,
    enabled = false,
    energy_required = 10,
    ingredients = {
      {type = "item", name = "steel-plate", amount = 20},
      {type = "item", name = "low-density-structure", amount = 5}
    },
    results = {{type = "item", name = passive.name, amount = 1}}
  },
  {
    type = "recipe",
    name = active.name,
    enabled = false,
    energy_required = 20,
    ingredients = {
      {type = "item", name = passive.name, amount = 5},
      {type = "item", name = "processing-unit", amount = 20}
    },
    results = {{type = "item", name = active.name, amount = 1}}
  }
})
