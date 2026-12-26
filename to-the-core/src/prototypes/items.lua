local subgroup_name = "ttc-boring"
-- Drill heads (and so their recipes) get a row of their own, under the rest.
local heads_subgroup = "ttc-drill-heads"
-- Grinders, winnowers and the like, then the resource radars, get rows of
-- their own between the two.
local icons = "__to-the-core__/graphics/icons/"

data:extend({
  {
    type = "item-subgroup",
    name = subgroup_name,
    group = "production",
    order = "z[ttc]-a"
  },
  {
    type = "item-subgroup",
    name = "ttc-processing",
    group = "production",
    order = "z[ttc]-b"
  },
  {
    type = "item-subgroup",
    name = "ttc-resource-radars",
    group = "production",
    order = "z[ttc]-c"
  },
  {
    type = "item-subgroup",
    name = heads_subgroup,
    group = "production",
    order = "z[ttc]-d"
  }
})

-- Furnaces share the assemblers' row, ahead of them, to save a row.
for _, item in pairs(data.raw.item) do
  if item.subgroup == "smelting-machine" then
    item.subgroup = "production-machine"
    item.order = "0[furnace]-" .. (item.order or item.name)
  end
end

local function make_item(name, icon, order, stack_size, subgroup)
  data:extend({
    {
      type = "item",
      name = name,
      icon = icons .. icon .. ".png",
      icon_size = 64,
      subgroup = subgroup or subgroup_name,
      order = order,
      stack_size = stack_size
    }
  })
end

local function make_recipe(name, enabled, time, ingredients, results, category)
  local recipe = {
    type = "recipe",
    name = name,
    categories = {category or "crafting"},
    enabled = enabled,
    energy_required = time,
    ingredients = {},
    results = {}
  }
  for _, ingredient in ipairs(ingredients) do
    recipe.ingredients[#recipe.ingredients + 1] = {type = "item", name = ingredient[1], amount = ingredient[2]}
  end
  for _, result in ipairs(results) do
    recipe.results[#recipe.results + 1] = {type = "item", name = result[1], amount = result[2]}
  end
  data:extend({recipe})
end

-- Drill heads, in the order they become available (see FLOORS.md).
make_item("ttc-wooden-drill-head", "wooden-drill-head", "ttc-drill-head-a", 100, heads_subgroup)
make_item("ttc-unfired-clay-drill-head", "unfired-clay-drill-head", "ttc-drill-head-b1", 100, heads_subgroup)
make_item("ttc-clay-drill-head", "clay-drill-head", "ttc-drill-head-b2", 100, heads_subgroup)
make_item("ttc-iron-tipped-clay-drill-head", "iron-tipped-clay-drill-head", "ttc-drill-head-b3", 100, heads_subgroup)
-- The steel drill head keeps its old name, the iron drill head, inside.
make_item("ttc-iron-drill-head", "steel-drill-head", "ttc-drill-head-c", 100, heads_subgroup)
make_item("ttc-reinforced-drill-head", "reinforced-drill-head", "ttc-drill-head-d", 100, heads_subgroup)
make_item("ttc-depleted-uranium-drill-head", "depleted-uranium-drill-head", "ttc-drill-head-e", 50, heads_subgroup)

-- Shaft spoils and what they turn into.
make_item("ttc-sand", "sand", "z[ttc]-sand", 50, "raw-resource")
make_item("ttc-clay", "clay", "z[ttc]-clay", 100, "raw-resource")
-- Old roots and peat in floor 1's clay: fuel, a quarter of coal's worth.
make_item("ttc-biomass", "biomass", "z[ttc]-biomass", 50, "raw-resource")
data.raw.item["ttc-biomass"].fuel_categories = {"chemical"}
data.raw.item["ttc-biomass"].fuel_value = "1MJ"
make_item("ttc-glass", "glass", "z[ttc]-glass", 100, "raw-material")
-- Ground-down rock (prototypes/grinding.lua).
make_item("ttc-gravel", "gravel", "z[ttc]-gravel", 40, "raw-resource")
make_item("ttc-dust", "dust", "z[ttc]-dust", 50, "raw-resource")

-- Stone has to be dealt with, not stockpiled: it stacks only to 20.
data.raw.item["stone"].stack_size = 20

-- The deep shafts' rock: too tough to sort by hand, and it doesn't stack.
-- Ground to gravel for now (prototypes/grinding.lua). Its icon is the base
-- game's stones as dark, veined slate (tools/ore_gfx.py).
make_item("ttc-hardened-stone", "hardened-stone", "z[ttc]-hardened-stone", 1, "raw-resource")
-- Metal-rich rock from the walls (iron from floor 2, copper from floor 3),
-- ground (prototypes/grinding.lua), and iron-rich rock sorted by hand too;
-- the granules smelt 4:1 to plates. The rocks' icons from tools/ore_gfx.py.
for index, metal in ipairs({"iron", "copper"}) do
  local rock = "ttc-" .. metal .. "-rich-rock"
  local granules = "ttc-" .. metal .. "-granules"
  make_item(rock, metal .. "-rich-rock", "z[ttc]-rich-rock-" .. index, 50, "raw-resource")
  make_item(granules, metal .. "-granules", "z[ttc]-granules-" .. index, 100, "raw-resource")
  -- Iron, the first metal (before there are grinders), sorts by hand,
  -- quickly: a stone and, 80% of the time, a granule (what a grinder gets
  -- out). Copper comes once there are grinders: only ground.
  if metal == "iron" then
    data:extend({
      {
        type = "recipe",
        name = "ttc-sort-" .. metal .. "-rich-rock",
        -- Only by hand: nothing but the player crafts in this category.
        categories = {"hand-crafting"},
        enabled = false,
        energy_required = 1,
        ingredients = {{type = "item", name = rock, amount = 1}},
        results = {
          {type = "item", name = granules, amount = 1, independent_probability = 0.8},
          {type = "item", name = "stone", amount = 1}
        },
        icon = icons .. metal .. "-rich-rock.png",
        icon_size = 64,
        subgroup = "raw-resource",
        order = "z[ttc]-rich-rock-" .. index .. "-a[sort]",
        allow_decomposition = false
      }
    })
  end
  make_recipe("ttc-" .. metal .. "-plate-from-granules", false, 3.2,
    {{"ttc-" .. metal .. "-granules", 4}}, {{metal .. "-plate", 1}}, "smelting")
end

-- Floor 4's oily rock: ground (prototypes/grinding.lua) it gives gravel and
-- oil sand, which the oil separator splits into sand and crude oil.
make_item("ttc-oily-rock", "oily-rock", "z[ttc]-rich-rock-3", 50, "raw-resource")
make_item("ttc-oil-sand", "oil-sand", "z[ttc]-granules-3", 100, "raw-resource")

-- The loose materials look as the base game's ores do on belts and on the
-- ground: four pictures in turn (tools/blender/raw_items.py, and
-- tools/ore_gfx.py for hardened stone), each with mipmaps.
for _, name in ipairs({"sand", "gravel", "dust", "hardened-stone", "iron-granules", "copper-granules", "oil-sand"}) do
  local pictures = {}
  for k = 0, 3 do
    pictures[#pictures + 1] = {
      filename = icons .. name .. (k > 0 and "-" .. k or "") .. ".png",
      size = 64, scale = 0.5, mipmap_count = 4
    }
  end
  data.raw.item["ttc-" .. name].pictures = pictures
end

-- Biter eggs, now and then in the walls from floor 3 on (medium ones from
-- floor 4). They hatch after a while wherever they are (a bore's output, a
-- belt, a chest, a pocket): a biter of their size, hostile. They can't be
-- burnt: deal with what hatches. Hatchlings get to work on what's around
-- them (runtime/eggs.lua).
for _, egg_kind in ipairs({
  {name = "ttc-biter-egg", biter = "small-biter", order = "a"},
  -- The small egg's icon, darker and redder.
  {name = "ttc-medium-biter-egg", biter = "medium-biter", order = "b", tint = {r = 0.85, g = 0.55, b = 0.5}}
}) do
  make_item(egg_kind.name, "biter-egg", "z[ttc]-biter-egg-" .. egg_kind.order, 10, "raw-resource")
  local egg = data.raw.item[egg_kind.name]
  if egg_kind.tint then
    egg.icons = {{icon = egg.icon, icon_size = 64, tint = egg_kind.tint}}
    egg.icon = nil
  end
  egg.spoil_ticks = 3 * 60 * 60
  egg.spoil_to_trigger_result = {
    items_per_trigger = 1,
    trigger = {
      type = "direct",
      action_delivery = {
        type = "instant",
        source_effects = {
          {
            type = "create-entity",
            entity_name = egg_kind.biter,
            affects_target = true,
            show_in_tooltip = true,
            as_enemy = true,
            find_non_colliding_position = true,
            offset_deviation = {{-1, -1}, {1, 1}},
            trigger_created_entity = true
          }
        }
      }
    }
  }
end

make_recipe("ttc-wooden-drill-head", true, 1,
  {{"wood", 2}, {"stone", 1}}, {{"ttc-wooden-drill-head", 1}})
-- Clay heads are shaped by hand, then fired in a furnace.
make_recipe("ttc-unfired-clay-drill-head", false, 1,
  {{"ttc-clay", 5}}, {{"ttc-unfired-clay-drill-head", 1}})
make_recipe("ttc-clay-drill-head", false, 3.2,
  {{"ttc-unfired-clay-drill-head", 1}}, {{"ttc-clay-drill-head", 1}}, "smelting")
make_recipe("ttc-glass", false, 3.2,
  {{"ttc-sand", 2}}, {{"ttc-glass", 1}}, "smelting")
-- Iron teeth on a clay head: floor 2's iron, before there are circuits for
-- iron heads.
make_recipe("ttc-iron-tipped-clay-drill-head", false, 1,
  {{"ttc-clay-drill-head", 1}, {"iron-gear-wheel", 2}}, {{"ttc-iron-tipped-clay-drill-head", 1}})
make_recipe("ttc-iron-drill-head", false, 2,
  {{"steel-plate", 2}, {"iron-stick", 4}, {"electronic-circuit", 2}}, {{"ttc-iron-drill-head", 1}})
-- Reinforced heads take floor 4's sulfur, and advanced circuits made with its
-- plastic, on top of steel.
make_recipe("ttc-reinforced-drill-head", false, 4,
  {{"steel-plate", 6}, {"sulfur", 1}, {"advanced-circuit", 3}}, {{"ttc-reinforced-drill-head", 1}})
-- Depleted uranium heads use floor 5's uranium-238 (uranium processing).
make_recipe("ttc-depleted-uranium-drill-head", false, 5,
  {{"steel-plate", 6}, {"uranium-238", 2}, {"advanced-circuit", 3}}, {{"ttc-depleted-uranium-drill-head", 1}})

-- The stone furnace is bulky: 5 to a stack. Steel and electric furnaces stack
-- to 50, as in the base game.
data.raw.item["stone-furnace"].stack_size = 5

-- Pipes have windows: everything that moves fluids needs glass. So do lamps.
-- No fuel underground to spare: the burner inserter becomes a mechanical
-- one, so floor 2 can be automated before there is electricity.
local inserter = data.raw["inserter"]["burner-inserter"]
inserter.energy_source = {type = "void"}
inserter.allow_burner_leech = nil

table.insert(data.raw.recipe["pipe"].ingredients, {type = "item", name = "ttc-glass", amount = 1})
table.insert(data.raw.recipe["small-lamp"].ingredients, {type = "item", name = "ttc-glass", amount = 1})

-- Bricks are fired clay, not stone: stone is the rubble digging leaves behind.
data.raw.recipe["stone-brick"].ingredients = {{type = "item", name = "ttc-clay", amount = 4}}
-- Landfill: stone bound with clay bricks.
data.raw.recipe["landfill"].ingredients = {{type = "item", name = "stone", amount = 20},
  {type = "item", name = "stone-brick", amount = 20}}
for _, name in ipairs({"boiler", "steam-engine"}) do
  table.insert(data.raw.recipe[name].ingredients, {type = "item", name = "stone-brick", amount = 5})
end
