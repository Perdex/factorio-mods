-- Floor 2 has iron but no copper, so it runs without electricity: the first
-- assembling machine burns fuel, and steam power waits for copper
-- (shared/progression.lua), along with pipes, the pipe down and the offshore
-- pump. Runs after prototypes/undergrounds.lua, which turns the
-- pipe-to-ground unlock into the pipe down's.

local assembler = data.raw["assembling-machine"]["assembling-machine-1"]
assembler.energy_source = {
  type = "burner",
  fuel_categories = {"chemical"},
  effectivity = 1,
  fuel_inventory_size = 1,
  emissions_per_minute = {pollution = 4},
  -- No chimney in the base picture: from the top of the machine.
  smoke = {{name = "smoke", position = {0, -1.1}, deviation = {0.15, 0.1}, frequency = 3,
    starting_vertical_speed = 0.08, starting_frame_deviation = 60}}
}
-- No circuits (they need copper): fired clay bricks instead.
data.raw.recipe["assembling-machine-1"].ingredients = {
  {type = "item", name = "iron-gear-wheel", amount = 5},
  {type = "item", name = "iron-plate", amount = 9},
  {type = "item", name = "stone-brick", amount = 5}
}

-- Moves recipe unlocks from one technology to another.
local function move_unlocks(from, to, recipes)
  local moved = {}
  for _, recipe in ipairs(recipes) do
    moved[recipe] = true
  end
  local kept = {}
  for _, effect in ipairs(data.raw.technology[from].effects) do
    if effect.type == "unlock-recipe" and moved[effect.recipe] then
      table.insert(data.raw.technology[to].effects, effect)
    else
      kept[#kept + 1] = effect
    end
  end
  data.raw.technology[from].effects = kept
end

-- The long-handed inserter (made from an inserter) takes circuits: it comes
-- with them, not with floor 2's automation. The splitter takes them too, but
-- unlocks on floor 2 (ttc-splitter), to be wanted before copper turns up.
move_unlocks("automation", "electronics", {"long-handed-inserter"})
move_unlocks("logistics", "ttc-splitter", {"splitter"})
-- Water down to floor 2's core drill: its pipes before steam power.
move_unlocks("steam-power", "ttc-water-pipes", {"pipe", "offshore-pump", "ttc-pipe-down"})

-- Military comes with floor 2 (shared/progression.lua): its guns and shells
-- take iron where they took copper.
for _, name in pairs({"submachine-gun", "shotgun", "shotgun-shell"}) do
  local ingredients = data.raw.recipe[name] and data.raw.recipe[name].ingredients or {}
  local copper = 0
  for i = #ingredients, 1, -1 do
    if ingredients[i].name == "copper-plate" then
      copper = copper + table.remove(ingredients, i).amount
    end
  end
  for _, ingredient in pairs(ingredients) do
    if ingredient.name == "iron-plate" then
      ingredient.amount = ingredient.amount + copper
    end
  end
end
