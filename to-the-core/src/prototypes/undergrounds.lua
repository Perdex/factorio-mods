-- Swaps the base game's underground belts and pipes-to-ground out of every
-- recipe for their down and up ends, or the one pipe between floors
-- (shared/transfer.lua). A recipe that made a pair is hidden, and new
-- recipes, named like the ends they make so Factoriopedia shows each end
-- once, make one down or one up end (or one pipe) from half the ingredients
-- (the same ends of the tier below among them). Technologies that unlocked
-- the old recipe unlock the new ones.
-- Runs in data-final-fixes so every recipe and technology is known.
local transfer = require("shared.transfer")

local function half(amount)
  return math.max(1, math.ceil(amount / 2))
end

-- end_index: 1 for down ends, 2 for up ends.
local function halved(list, end_index)
  local result = {}
  for _, entry in ipairs(list or {}) do
    local copy = table.deepcopy(entry)
    if copy.amount then
      copy.amount = half(copy.amount)
    end
    local ends = transfer.replaced[copy.name]
    if ends and data.raw.item[ends[1]] then
      copy.name = ends[end_index] or ends[1]
    end
    result[#result + 1] = copy
  end
  return result
end

-- A replaced item a recipe makes, if any.
local function made(recipe)
  for _, result in ipairs(recipe.results or {}) do
    local ends = transfer.replaced[result.name]
    if ends and data.raw.item[ends[1]] then
      return result.name
    end
  end
end

-- Ingredients elsewhere: a pair becomes one down and one up end, or two
-- pipes.
local function swap_ingredients(recipe)
  local swapped, changed = {}, false
  for _, entry in ipairs(recipe.ingredients or {}) do
    local ends = transfer.replaced[entry.name]
    if ends and data.raw.item[ends[1]] and entry.amount then
      for _, name in ipairs(ends) do
        local amount = #ends == 1 and entry.amount or half(entry.amount)
        swapped[#swapped + 1] = {type = "item", name = name, amount = amount}
      end
      changed = true
    else
      swapped[#swapped + 1] = entry
    end
  end
  if changed then
    recipe.ingredients = swapped
  end
end

-- base recipe name -> the new recipes, down end first
local split = {}
for name, recipe in pairs(data.raw.recipe) do
  local base_name = made(recipe)
  if base_name then
    local recipes = {}
    for index, end_name in ipairs(transfer.replaced[base_name]) do
      local copy = table.deepcopy(recipe)
      copy.name = end_name
      copy.ingredients = halved(recipe.ingredients, index)
      copy.results = halved(recipe.results, index)
      copy.main_product = nil
      copy.localised_name = nil
      recipes[index] = copy
    end
    split[name] = recipes
  else
    swap_ingredients(recipe)
  end
end

for name, recipes in pairs(split) do
  local old = data.raw.recipe[name]
  old.hidden = true
  old.enabled = false
  data:extend(recipes)
  for _, technology in pairs(data.raw.technology) do
    for index, effect in ipairs(technology.effects or {}) do
      if effect.type == "unlock-recipe" and effect.recipe == name then
        effect.recipe = recipes[1].name
        for later = 2, #recipes do
          table.insert(technology.effects, index + later - 1, {type = "unlock-recipe", recipe = recipes[later].name})
        end
        break
      end
    end
  end
end
