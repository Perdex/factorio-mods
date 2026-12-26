-- Rare earths: floor 5's veins only (shared/layers.lua), so what takes them
-- waits for floor 5. Rare-earth rock grinds to gravel and a concentrate;
-- sulfuric acid leaches the concentrate and light oil (as the solvent)
-- pulls the oxide out of the rest; a furnace reduces the oxide to
-- neodymium, which with iron makes magnets. Magnets go into electric
-- engines, centrifuges and beacons, the oxide into processing units.
-- Rare-earth processing (prototypes/technologies.lua) comes when the first
-- rock is dug up.
local icons = "__to-the-core__/graphics/icons/"

local function item(name, icon, subgroup, order, stack_size)
  return {
    type = "item",
    name = name,
    icon = icons .. icon .. ".png",
    icon_size = 64,
    subgroup = subgroup,
    order = order,
    stack_size = stack_size
  }
end

local function stuff(name, amount)
  return {type = "item", name = name, amount = amount}
end

local function liquid(name, amount)
  return {type = "fluid", name = name, amount = amount}
end

local neodymium = item("ttc-neodymium", "neodymium", "raw-material", "z[ttc]-neodymium", 100)
neodymium.icon = nil
neodymium.icons = {{icon = "__base__/graphics/icons/iron-plate.png", icon_size = 64,
  tint = {r = 0.86, g = 0.84, b = 0.96}}}

data:extend({
  item("ttc-rare-earth-rock", "rare-earth-rock", "raw-resource", "z[ttc]-rich-rock-4", 50),
  item("ttc-rare-earth-concentrate", "rare-earth-concentrate", "raw-resource", "z[ttc]-granules-4", 100),
  item("ttc-rare-earth-oxide", "rare-earth-oxide", "raw-material", "z[ttc]-rare-earth-oxide", 100),
  neodymium,
  item("ttc-magnet", "magnet", "intermediate-product", "c[advanced-intermediates]-z[ttc-magnet]", 100),
  {
    type = "recipe",
    name = "ttc-grind-rare-earth-rock",
    categories = {"ttc-grinding"},
    enabled = true,
    hide_from_player_crafting = true,
    allow_decomposition = false,
    energy_required = 1,
    ingredients = {stuff("ttc-rare-earth-rock", 1)},
    results = {
      stuff("ttc-gravel", 1),
      {type = "item", name = "ttc-rare-earth-concentrate", amount = 1, independent_probability = 0.8}
    },
    main_product = "ttc-gravel",
    icon = icons .. "rare-earth-rock.png",
    icon_size = 64
  },
  {
    type = "recipe",
    name = "ttc-rare-earth-oxide",
    categories = {"chemistry"},
    enabled = false,
    energy_required = 5,
    ingredients = {stuff("ttc-rare-earth-concentrate", 5), liquid("sulfuric-acid", 50), liquid("light-oil", 20)},
    results = {stuff("ttc-rare-earth-oxide", 2)}
  },
  {
    type = "recipe",
    name = "ttc-neodymium",
    categories = {"smelting"},
    enabled = false,
    energy_required = 6.4,
    ingredients = {stuff("ttc-rare-earth-oxide", 2)},
    results = {stuff("ttc-neodymium", 1)}
  },
  {
    type = "recipe",
    name = "ttc-magnet",
    enabled = false,
    energy_required = 2,
    ingredients = {stuff("ttc-neodymium", 1), stuff("iron-plate", 2)},
    results = {stuff("ttc-magnet", 4)}
  }
})

-- Loose, as the other ground-out materials: four pictures on belts
-- (tools/blender/raw_items.py).
for _, name in ipairs({"rare-earth-concentrate", "rare-earth-oxide"}) do
  local pictures = {}
  for k = 0, 3 do
    pictures[#pictures + 1] = {
      filename = icons .. name .. (k > 0 and "-" .. k or "") .. ".png",
      size = 64, scale = 0.5, mipmap_count = 4
    }
  end
  data.raw.item["ttc-" .. name].pictures = pictures
end

for recipe, ingredient in pairs({
  ["electric-engine-unit"] = stuff("ttc-magnet", 2),
  ["centrifuge"] = stuff("ttc-magnet", 20),
  ["beacon"] = stuff("ttc-magnet", 10),
  ["processing-unit"] = stuff("ttc-rare-earth-oxide", 1)
}) do
  table.insert(data.raw.recipe[recipe].ingredients, ingredient)
end
