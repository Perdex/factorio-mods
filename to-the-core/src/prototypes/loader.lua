-- 1x1 loaders at a fast belt's speed and look: the base game's, with a plate
-- over just the half of the tile against the machine, so the belt end shows
-- in the other half. Art from tools/loader_gfx.py.
-- - The bore unloader: built against a tunnel bore, it takes the bore's drops
--   out onto a belt; always an output, and idle against anything but a bore
--   (runtime/unloader.lua).
-- - The core drill's hidden loaders (runtime/shaft.lua).
local bore = require("shared.bore")

local fast_belt = data.raw["transport-belt"]["fast-transport-belt"]
local sheet = "__to-the-core__/graphics/entities/loader-structure.png"
local icon = "__base__/graphics/icons/fast-loader.png"

local loader = table.deepcopy(data.raw["loader-1x1"]["loader-1x1"])
loader.icon, loader.icons, loader.icon_size = icon, nil, 64
loader.speed = fast_belt.speed
loader.belt_animation_set = fast_belt.belt_animation_set
-- Frames are two tiles, the loader's in the middle, so the box can reach as
-- low as the belt beside it.
loader.structure = {
  direction_in = {sheet = {filename = sheet, priority = "extra-high", width = 128, height = 128, scale = 0.5}},
  direction_out = {sheet = {filename = sheet, priority = "extra-high", width = 128, height = 128, y = 128, scale = 0.5}}
}
loader.fast_replaceable_group = nil
loader.next_upgrade = nil

local unloader = table.deepcopy(loader)
unloader.name = bore.unloader_entity
unloader.hidden = nil
unloader.flags = {"placeable-neutral", "placeable-player", "player-creation"}
unloader.minable = {mining_time = 0.1, result = bore.unloader_entity}
unloader.placeable_by = nil

local fast = table.deepcopy(loader)
fast.name = bore.fast_loader_entity
fast.flags = {"placeable-neutral", "not-blueprintable", "not-deconstructable"}
fast.minable = nil

data:extend({
  unloader,
  fast,
  {
    type = "item",
    name = bore.unloader_entity,
    icon = icon,
    icon_size = 64,
    subgroup = "ttc-boring",
    order = "b[bore]-u[unloader]",
    place_result = bore.unloader_entity,
    stack_size = 50
  },
  {
    type = "recipe",
    name = bore.unloader_entity,
    categories = {"crafting"},
    enabled = false,
    energy_required = 2,
    ingredients = {
      {type = "item", name = "transport-belt", amount = 1},
      {type = "item", name = "iron-plate", amount = 5},
      {type = "item", name = "iron-gear-wheel", amount = 5},
      {type = "item", name = "electronic-circuit", amount = 2}
    },
    results = {{type = "item", name = bore.unloader_entity, amount = 1}}
  }
})
