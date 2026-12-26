-- Rules that hold across all of the mod's prototypes and its shared config,
-- checked once at the start of the engine test (control.lua). Each loops over
-- everything the rule is about, so a new technology, drill head or floor
-- piece is checked without a test of its own. Single numbers (a recipe's
-- ingredients, a stack size, a trigger's count) are recorded in
-- tests/prototypes.txt instead (tests/static.sh).
local progression = require("__to-the-core__/shared/progression")
local layers = require("__to-the-core__/shared/layers")
local bore = require("__to-the-core__/shared/bore")
local transfer = require("__to-the-core__/shared/transfer")
local shaft = require("__to-the-core__/shared/shaft")
local radar = require("__to-the-core__/shared/radar")

local function unlocked_by()
  local by = {}
  for name, technology in pairs(prototypes.technology) do
    for _, effect in ipairs(technology.effects) do
      if effect.type == "unlock-recipe" then
        by[effect.recipe] = by[effect.recipe] or {}
        by[effect.recipe][name] = true
      end
    end
  end
  return by
end

local function same_set(a, b)
  for key in pairs(a or {}) do
    if not (b or {})[key] then
      return false
    end
  end
  for key in pairs(b or {}) do
    if not (a or {})[key] then
      return false
    end
  end
  return true
end

local function amounts(list)
  local found = {}
  for _, entry in ipairs(list) do
    found[entry.name] = entry.amount
  end
  return found
end

return function(check, research_trigger)
  -- Every trigger in shared/progression.lua, as its technology has it.
  local function trigger_wrong(name, wanted)
    local technology = prototypes.technology[name]
    local got = research_trigger(name)
    local description = got.trigger_description or {}
    local ok = true
    if wanted.floor then
      ok = description[1] == "ttc-trigger.reach-floor" and description[2] == tostring(wanted.floor)
        and technology.prerequisites["ttc-reach-floor-" .. wanted.floor] ~= nil
    elseif wanted.craft then
      ok = got.type == "craft-item" and got.item.name == wanted.craft and (got.count or 1) == (wanted.count or 1)
    elseif wanted.craft_fluid then
      ok = got.type == "craft-fluid" and got.fluid.name == wanted.craft_fluid and got.amount == wanted.amount
    elseif wanted.build then
      ok = got.type == "build-entity" and got.entity.name == wanted.build
    elseif wanted.kill then
      ok = got.kill == wanted.kill
    elseif wanted.discover then
      ok = description[1] == "ttc-trigger.discover" and description[2] == "[item=" .. wanted.discover .. "]"
    end
    for _, before in ipairs(wanted.after or {}) do
      ok = ok and technology.prerequisites[before] ~= nil
    end
    if wanted.prerequisites then
      local listed = {}
      for _, prerequisite in ipairs(wanted.prerequisites) do
        listed[prerequisite] = true
      end
      ok = ok and same_set(listed, technology.prerequisites)
    end
    return not ok
  end
  local wrong, mapped = {}, 0
  for name, wanted in pairs(progression.triggers) do
    if prototypes.technology[name] then
      mapped = mapped + 1
      if trigger_wrong(name, wanted) then
        wrong[#wrong + 1] = name
      end
    end
  end
  table.sort(wrong)
  check("every technology unlocks by its trigger in shared/progression.lua, after what it lists",
    mapped > 50 and #wrong == 0, {mapped = mapped, wrong = wrong})

  -- What's removed is hidden, and nothing visible leads to anything hidden.
  local shown = {}
  for _, name in ipairs(progression.removed) do
    local technology = prototypes.technology[name]
    if technology and not technology.hidden then
      shown[#shown + 1] = name
    end
  end
  for _, name in ipairs(progression.removed_items) do
    local item, recipe = prototypes.item[name], prototypes.recipe[name]
    if (item and not item.hidden) or (recipe and (not recipe.hidden or game.forces.player.recipes[name].enabled)) then
      shown[#shown + 1] = name
    end
  end
  check("every removed technology, science pack and building is hidden", #shown == 0, shown)
  local leads = {}
  for name, technology in pairs(prototypes.technology) do
    if not technology.hidden then
      for prerequisite in pairs(technology.prerequisites) do
        if prototypes.technology[prerequisite].hidden then
          leads[#leads + 1] = name .. " after " .. prerequisite
        end
      end
      for _, effect in ipairs(technology.effects) do
        if effect.type == "unlock-recipe" and prototypes.recipe[effect.recipe].hidden then
          leads[#leads + 1] = name .. " unlocks " .. effect.recipe
        end
      end
      for _, ingredient in ipairs(technology.research_unit_ingredients or {}) do
        if ingredient.name ~= "ttc-milestone" then
          leads[#leads + 1] = name .. " costs " .. ingredient.name
        end
      end
    end
  end
  table.sort(leads)
  check("no technology shown needs a hidden one, unlocks a hidden recipe or costs science", #leads == 0, leads)

  -- Ore and coal only come from veins: no floor's walls, and no shaft, give
  -- what a resource is mined for (stone aside: that's the rock itself).
  local ores = {}
  for _, resource in pairs(prototypes.get_entity_filtered({{filter = "type", type = "resource"}})) do
    for _, product in ipairs(resource.mineable_properties.products or {}) do
      if product.type == "item" and product.name ~= "stone" then
        ores[product.name] = true
      end
    end
  end
  local in_walls = {}
  for floor, layer in ipairs(layers) do
    for part, drops in pairs({walls = layer.drops, shaft = layer.shaft and layer.shaft.drops}) do
      for _, drop in ipairs(drops or {}) do
        if ores[drop.name] then
          in_walls[#in_walls + 1] = "floor " .. floor .. " " .. part .. ": " .. drop.name
        end
      end
    end
  end
  check("ore and coal only come from veins: no floor's walls or shaft give any", ores["iron-ore"] and ores.coal
    and #in_walls == 0, in_walls)

  -- Rare earths: floor 5's veins only, and whatever takes them waits for
  -- rare-earth processing.
  local rare_sources = {}
  for floor, layer in ipairs(layers) do
    local parts = {{"walls", layer.drops}, {"shaft", layer.shaft and layer.shaft.drops}}
    for _, vein in ipairs(layer.veins or {}) do
      parts[#parts + 1] = {"vein", vein.drops}
    end
    for _, part in ipairs(parts) do
      for _, drop in ipairs(part[2] or {}) do
        if drop.name == "ttc-rare-earth-rock" then
          rare_sources[#rare_sources + 1] = "floor " .. floor .. " " .. part[1]
        end
      end
    end
  end
  local function after_rare_earths(name, seen)
    if name == "ttc-rare-earth-processing" then
      return true
    end
    seen[name] = true
    for prerequisite in pairs(prototypes.technology[name].prerequisites) do
      if not seen[prerequisite] and after_rare_earths(prerequisite, seen) then
        return true
      end
    end
    return false
  end
  local by = unlocked_by()
  local takers, early = {}, {}
  for name, recipe in pairs(prototypes.recipe) do
    for _, ingredient in ipairs(recipe.ingredients) do
      if ingredient.name == "ttc-magnet" or ingredient.name == "ttc-rare-earth-oxide" then
        takers[#takers + 1] = name
        for technology in pairs(by[name] or {}) do
          if not after_rare_earths(technology, {}) then
            early[#early + 1] = name .. " by " .. technology
          end
        end
      end
    end
  end
  check("rare earths come only from floor 5's veins; what takes magnets or the oxide waits for rare-earth processing",
    #rare_sources == 1 and rare_sources[1] == "floor 5 vein" and #takers >= 5 and #early == 0,
    {rare_sources, takers, early})

  -- Every drill head: a dig recipe in bores and a shaft recipe in the core
  -- drill, both from the start and one head's whole life long.
  local heads_wrong, heads = {}, 0
  for name, head in pairs(bore.heads) do
    heads = heads + 1
    local life = head.durability * head.hit_time
    local ok = true
    for _, recipe_name in ipairs({bore.recipe_name(name), "ttc-shaft-" .. name}) do
      local recipe = prototypes.recipe[recipe_name]
      ok = ok and recipe ~= nil and math.abs(recipe.energy - life) < 1e-6 and recipe.ingredients[1].name == head.item
        and game.forces.player.recipes[recipe_name].enabled
    end
    if not ok then
      heads_wrong[#heads_wrong + 1] = name
    end
  end
  check("every drill head digs in any bore and the core drill from the start, for its stated hits",
    heads >= 7 and #heads_wrong == 0, heads_wrong)

  -- Every piece between floors.
  local by = unlocked_by()
  local pieces, pieces_wrong = 0, {}
  for kind_name, kind in pairs(transfer.kinds) do
    local item = prototypes.item[kind.item]
    if item then
      pieces = pieces + 1
      local description = item.localised_description
      local twin = prototypes.item[transfer.from_below_name(kind.item)]
      local made = amounts(prototypes.recipe[kind.item].products)
      local ok = type(description) == "table" and description[4] and description[4][1] == "ttc.build-from-below-hint"
        and twin and twin.hidden and twin.place_result and twin.place_result.name == transfer.from_below_name(kind.item)
        and made[kind.item] == 1 and table_size(made) == 1
        and prototypes.entity[kind.bottom] ~= nil
      -- An up end is built and mined as its tier's one item, the down end's
      -- (R turns a placed end round): it has no item of its own.
      if kind.up then
        local top = prototypes.entity[kind.top]
        local places = top and top.items_to_place_this and top.items_to_place_this[1]
        ok = ok and kind.item == "ttc-" .. kind.belt .. "-down" and not prototypes.item[kind.top]
          and places and (type(places) == "string" and places or places.name) == kind.item
          and top.mineable_properties.products[1].name == kind.item
      end
      if not ok then
        pieces_wrong[#pieces_wrong + 1] = kind_name
      end
    end
  end
  table.sort(pieces_wrong)
  check("every piece between floors makes one of itself, has its bottom end, a twin to build from below and says so",
    pieces >= 5 and #pieces_wrong == 0, pieces_wrong)

  -- Q over the bottom end of anything between floors picks its item, as
  -- over its top end.
  local bottom_items = {[shaft.stairs_up_name] = shaft.stairs_name}
  for _, kind in pairs(transfer.kinds) do
    if prototypes.item[kind.item] then
      bottom_items[kind.bottom] = kind.item
    end
  end
  local unpickable = {}
  for name, item in pairs(bottom_items) do
    local entity = prototypes.entity[name]
    local places = entity and entity.items_to_place_this and entity.items_to_place_this[1]
    local picked = places and (type(places) == "string" and places or places.name)
    if picked ~= item then
      unpickable[#unpickable + 1] = name
    end
  end
  table.sort(unpickable)
  check("Q picks the item of every bottom end between floors", table_size(bottom_items) >= 6 and #unpickable == 0,
    unpickable)
  local still_there = {}
  for replaced in pairs(transfer.replaced) do
    for _, prototype in ipairs({prototypes.item[replaced], prototypes.recipe[replaced]}) do
      if prototype and not prototype.hidden then
        still_there[#still_there + 1] = replaced
      end
    end
  end
  -- Each faster tier is made from one of the tier below it.
  local previous
  for _, underground in ipairs(transfer.undergrounds) do
    if prototypes.item["ttc-" .. underground .. "-down"] then
      if previous then
        local parts = amounts(prototypes.recipe["ttc-" .. underground .. "-down"].ingredients)
        if parts["ttc-" .. previous .. "-down"] ~= 1 then
          still_there[#still_there + 1] = underground .. " not from " .. previous
        end
      end
      previous = underground
    end
  end
  check("the game's undergrounds and pipes-to-ground are hidden; faster belt ends are made from the ones below them",
    #still_there == 0, still_there)

  -- The technology tree.
  local function needs(name, prerequisite)
    return prototypes.technology[name].prerequisites[prerequisite] ~= nil
  end
  -- What a removed science technology needed carries over (prototypes/progression.lua).
  check("technologies keep what the science packs needed", needs("military-3", "military-2")
    and needs("military-3", "advanced-circuit") and needs("defender", "military-2")
    and needs("advanced-oil-processing", "sulfur-processing") and needs("processing-unit", "advanced-circuit"))
  check("floors are named one by one, not as levels of one technology",
    prototypes.technology["ttc-reach-floor-2"].localised_name[1] == "technology-name.ttc-reach-floor-2"
    and prototypes.technology["ttc-reach-floor-2"].localised_description[1] == "technology-description.ttc-reach-floor-2")
  local roots = {}
  for name, technology in pairs(prototypes.technology) do
    if not technology.hidden and name ~= "ttc-reach-floor-1" and not next(technology.prerequisites) then
      roots[#roots + 1] = name
    end
  end
  check("only the first floor shows from the start", #roots == 0, roots)

  -- Wood belongs to the burner stage: no electric building takes any, at any
  -- depth of its recipe (the electric grinder's grinder has none).
  local makers = {}
  for name, recipe in pairs(prototypes.recipe) do
    if not recipe.hidden then
      for _, product in ipairs(recipe.products) do
        if product.name == name then
          makers[name] = recipe
        end
      end
    end
  end
  local function wood_in(item, seen)
    if item == "wood" then
      return {"wood"}
    end
    local recipe = makers[item]
    if not recipe or seen[item] then
      return nil
    end
    seen[item] = true
    for _, ingredient in ipairs(recipe.ingredients) do
      local path = wood_in(ingredient.name, seen)
      if path then
        table.insert(path, 1, item)
        return path
      end
    end
  end
  local wooden, electric = {}, 0
  for _, entity in pairs(prototypes.entity) do
    local item = entity.items_to_place_this and entity.items_to_place_this[1]
    if entity.electric_energy_source_prototype and item and not entity.hidden then
      electric = electric + 1
      local path = wood_in(item.name, {})
      if path then
        wooden[#wooden + 1] = table.concat(path, " <- ")
      end
    end
  end
  table.sort(wooden)
  check("no electric building takes wood", electric > 10 and #wooden == 0,
    electric .. " electric buildings; " .. table.concat(wooden, "; "))

  -- A machine's fixed recipe (air pump, exchanger, grinders, bores...) is only
  -- the machine's: not in the player's crafting menu.
  local shown_fixed = {}
  for _, entity in pairs(prototypes.get_entity_filtered({{filter = "crafting-machine"}})) do
    local fixed = entity.fixed_recipe and prototypes.recipe[entity.fixed_recipe]
    if fixed and not fixed.hidden and not fixed.hidden_from_player_crafting then
      shown_fixed[#shown_fixed + 1] = fixed.name
    end
  end
  check("machines' fixed recipes stay out of the crafting menu", #shown_fixed == 0, shown_fixed)

  -- Getting rid of rock: grinding takes 1, 3 and 9 s; winnowing the dust
  -- away 13.5 (half again as long as the sand).
  local chain = true
  for _, step in ipairs({{"ttc-grind-stone", 1}, {"ttc-grind-gravel", 3}, {"ttc-grind-sand", 9},
    {"ttc-winnow-dust", 13.5}}) do
    local recipe = prototypes.recipe[step[1]]
    chain = chain and recipe.ingredients[1].amount == 3 and recipe.energy == step[2]
      and (#recipe.products == 0 or recipe.products[1].amount == 2)
  end
  check("grinding turns 3 into 2, each step three times slower", chain)
  local electric_grinder = prototypes.entity["ttc-electric-grinder"]
  check("the electric grinder grinds twice as fast, on electricity",
    electric_grinder.get_crafting_speed() == 2 * prototypes.entity["ttc-grinder"].get_crafting_speed()
    and electric_grinder.electric_energy_source_prototype ~= nil
    and electric_grinder.crafting_categories["ttc-grinding"] ~= nil)
  local half_stone = true
  -- Floor 3's copper was cut afterwards, leaving it a little stonier.
  for index = 4, #layers do
    local stone, useful = 0, 0
    for _, drop in ipairs(layers[index].drops) do
      if drop.name == "stone" then
        stone = stone + drop.chance
      elseif not drop.name:find("biter%-egg") then
        useful = useful + drop.chance
      end
    end
    half_stone = half_stone and math.abs(stone - useful) < 1e-9
  end
  check("from floor 4 down, half of what walls give is stone", half_stone)

  -- Buildings measured against the base game's.
  local slots = {}
  for _, name in ipairs({"wooden-chest", "ttc-clay-pot", "iron-chest"}) do
    slots[#slots + 1] = prototypes.entity[name].get_inventory_size(defines.inventory.chest)
  end
  check("a clay pot holds more than a wooden chest, less than an iron one", slots[1] < slots[2] and slots[2] < slots[3],
    slots)
  local mechanical, electric_inserter = prototypes.entity["burner-inserter"], prototypes.entity["inserter"]
  local builder = prototypes.entity["ttc-builder-inserter"]
  check("mechanical inserters are slower, electric ones faster, builders as fast as electric ones",
    math.abs(mechanical.get_inserter_rotation_speed() - 0.013 * 0.85) < 0.0005
    and math.abs(electric_inserter.get_inserter_rotation_speed() - 0.014 * 1.2) < 0.0005
    and builder.get_inserter_rotation_speed() == electric_inserter.get_inserter_rotation_speed()
    and builder.get_inserter_extension_speed() == electric_inserter.get_inserter_extension_speed(),
    {mechanical.get_inserter_rotation_speed(), electric_inserter.get_inserter_rotation_speed(),
      builder.get_inserter_rotation_speed()})
  check("the core drill can't be mined; only its plans make another",
    prototypes.entity["ttc-core-drill"].mineable_properties.minable == false
    and prototypes.recipe["ttc-core-drill"] ~= nil and not prototypes.recipe["ttc-core-drill"].enabled)

  -- Modules: each bore tier its slots, the core drill, the electric grinder
  -- and the oil separator their own; speed but never productivity (drops
  -- come per hit, by script; more gravel is no gain).
  local slots_ok, seen_slots = true, {}
  local machines = {["ttc-core-drill"] = shaft.module_slots, ["ttc-electric-grinder"] = 2, ["ttc-grinder"] = 0,
    ["ttc-oil-separator"] = 2}
  for name, tier in pairs(bore.tiers) do
    machines[name] = tier.modules or 0
  end
  for name, slots in pairs(machines) do
    local entity = prototypes.entity[name]
    local effects = entity.allowed_effects or {}
    seen_slots[name] = entity.module_inventory_size
    slots_ok = slots_ok and entity.module_inventory_size == slots and not effects.productivity
      and (slots == 0 or effects.speed == true)
  end
  check("bores, the core drill, grinders and the oil separator take their modules: speed, never productivity", slots_ok, seen_slots)

  -- Crafting menu rows.
  local head_rows = {}
  for _, head in pairs(bore.heads) do
    local recipe = prototypes.recipe[head.item]
    head_rows[recipe and recipe.subgroup.name or "no recipe: " .. head.item] = true
  end
  check("drill head recipes have a row of their own", head_rows["ttc-drill-heads"] and table_size(head_rows) == 1
    and prototypes.recipe["ttc-mk1-bore"].subgroup.name == "ttc-boring", head_rows)
  local rows = {}
  for _, name in ipairs({"ttc-grinder", "ttc-electric-grinder", "ttc-winnower", "ttc-electric-duster",
    "ttc-oil-separator"}) do
    rows[name] = prototypes.recipe[name].subgroup.name
  end
  for _, entry in ipairs(radar.radars) do
    rows[entry.item] = prototypes.recipe[entry.item].subgroup.name
  end
  rows["ttc-silo-stake"] = prototypes.recipe["ttc-silo-stake"].subgroup.name
  local rows_ok = rows["ttc-silo-stake"] == prototypes.item["rocket-silo"].subgroup.name
  for name, row in pairs(rows) do
    if name ~= "ttc-silo-stake" then
      rows_ok = rows_ok and row == (name:find("radar") and "ttc-resource-radars" or "ttc-processing")
    end
  end
  check("processing machines and resource radars have rows of their own; the silo stake sits with the rocket silo",
    rows_ok, rows)
  local furnace_rows, furnaces_ok = {}, true
  local first_assembler = prototypes.item["assembling-machine-1"]
  for _, name in ipairs({"stone-furnace", "steel-furnace", "electric-furnace"}) do
    local item = prototypes.item[name]
    furnace_rows[name] = {item.subgroup.name, prototypes.recipe[name].subgroup.name, item.order}
    furnaces_ok = furnaces_ok and item.subgroup.name == first_assembler.subgroup.name
      and prototypes.recipe[name].subgroup.name == first_assembler.subgroup.name and item.order < first_assembler.order
  end
  check("furnaces share the assemblers' row, ahead of them", furnaces_ok, furnace_rows)
  local platform_row = prototypes.item["ttc-burner-pusher"].subgroup
  local connector, substation = prototypes.item["ttc-power-connector"], prototypes.item["substation"]
  check("Mobile Platforms' buildings have their own Logistics row; the power connector follows the electric poles",
    platform_row.name == "mobile-platforms" and platform_row.group.name == "logistics"
    and prototypes.item["ttc-mobile-floor"].subgroup.name == "mobile-platforms"
    and connector.subgroup.name == substation.subgroup.name and connector.order > substation.order,
    {platform_row.name, connector.subgroup.name, connector.order})
end
