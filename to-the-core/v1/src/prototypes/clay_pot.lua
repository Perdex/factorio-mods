-- Large clay pots: chests of fired clay, shaped by hand from 8 clay and fired
-- in a furnace. They hold more than a wooden chest and less than an iron one,
-- so floor 1's clay can store floor 1's spoils before there is iron.
-- Sprites from v1/tools/clay_pot_gfx.py.
local graphics = "__to-the-core__/graphics/"
local pot = table.deepcopy(data.raw["container"]["wooden-chest"])
pot.name = "ttc-clay-pot"
pot.icon = graphics .. "icons/clay-pot.png"
pot.icon_size = 64
pot.minable = {mining_time = 0.2, result = "ttc-clay-pot"}
-- Between the wooden chest's (16 slots, 100 health) and the iron chest's
-- (32, 200).
pot.inventory_size = 24
pot.max_health = 150
pot.corpse = "small-remnants"
pot.dying_explosion = "stone-furnace-explosion"
pot.impact_category = "stone"
pot.next_upgrade = nil
pot.picture = {
  layers = {
    {
      filename = graphics .. "entities/clay-pot.png",
      width = 128,
      height = 192,
      scale = 0.5,
      shift = {0, 0.2}
    },
    {
      filename = graphics .. "entities/clay-pot-shadow.png",
      width = 128,
      height = 192,
      scale = 0.5,
      shift = {0, 0.2},
      draw_as_shadow = true
    }
  }
}

local wooden_item = data.raw.item["wooden-chest"]
data:extend({
  pot,
  {
    type = "item",
    name = "ttc-unfired-clay-pot",
    icon = graphics .. "icons/unfired-clay-pot.png",
    icon_size = 64,
    subgroup = wooden_item.subgroup,
    order = wooden_item.order .. "-a[ttc-unfired-clay-pot]",
    stack_size = 50
  },
  {
    type = "item",
    name = "ttc-clay-pot",
    icon = graphics .. "icons/clay-pot.png",
    icon_size = 64,
    subgroup = wooden_item.subgroup,
    order = wooden_item.order .. "-b[ttc-clay-pot]",
    place_result = "ttc-clay-pot",
    stack_size = 50
  },
  {
    type = "recipe",
    name = "ttc-unfired-clay-pot",
    enabled = false,
    energy_required = 1,
    ingredients = {{type = "item", name = "ttc-clay", amount = 8}},
    results = {{type = "item", name = "ttc-unfired-clay-pot", amount = 1}}
  },
  {
    type = "recipe",
    name = "ttc-clay-pot",
    categories = {"smelting"},
    enabled = false,
    energy_required = 6.4,
    ingredients = {{type = "item", name = "ttc-unfired-clay-pot", amount = 1}},
    results = {{type = "item", name = "ttc-clay-pot", amount = 1}}
  }
})
