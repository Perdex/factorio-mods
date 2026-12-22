-- The surface is radioactive (shared/radiation.lua): a character there loses
-- health every couple of seconds, less in armor that shields it, and that
-- armor wears out (its health bar) after a while on the surface.
local config = require("shared.radiation")

local radiation = {}

-- How radioactive a surface is (0 on the floors).
local function level(surface)
  return surface.get_property(config.property)
end

-- One interval's exposure for a character: the damage, and the wear on the
-- armor it wears. Returns the damage dealt.
function radiation.expose(character)
  local strength = level(character.surface)
  if strength <= 0 then
    return 0
  end
  local armor = character.get_inventory(defines.inventory.character_armor)
  local stack = armor and armor[1]
  local share = stack and stack.valid_for_read and config.shielding[stack.name] or 0
  local damage = strength * config.damage_per_second * config.interval / 60 * (1 - share)
  if share > 0 then
    local worn = stack.health - config.interval / 60 / config.lasts
    if worn <= 0.0001 then
      local name = stack.name
      stack.clear()
      local player = character.player
      if player then
        player.print({"ttc.shielding-worn-out", "[item=" .. name .. "]"})
      end
    else
      stack.health = worn
    end
  end
  if damage > 0 then
    character.damage(damage, "neutral", config.damage_type)
  end
  return damage
end

function radiation.tick()
  for _, player in pairs(game.connected_players) do
    radiation.equip(player)
    local character = player.character
    if character and character.valid then
      radiation.expose(character)
    end
  end
end

-- The surface is radioactive in saves from before, too.
function radiation.initialize()
  local surface = game.surfaces["nauvis"]
  if surface and level(surface) <= 0 then
    surface.set_property(config.property, 1)
  end
end

-- Most buildings can't go on a radioactive surface: what a player or robot
-- builds there (or plans, as a ghost) is refused, the item back to the
-- player. Returns whether it was.
function radiation.refuse(entity, player)
  if level(entity.surface) <= 0 then
    return false
  end
  local ghost = entity.type == "entity-ghost"
  local name = ghost and entity.ghost_name or entity.name
  local kind = ghost and entity.ghost_type or entity.type
  if config.surface_types[kind] or config.surface_names[name] then
    return false
  end
  local position = entity.position
  if player and player.valid then
    player.create_local_flying_text({text = {"ttc.too-radioactive"}, position = position})
  end
  if ghost then
    entity.destroy()
  elseif not (player and player.valid and player.mine_entity(entity, true)) then
    local items = entity.prototype.items_to_place_this
    local surface = entity.surface
    entity.destroy()
    if items and items[1] then
      surface.spill_item_stack({position = position, stack = {name = items[1].name, count = items[1].count or 1},
        allow_belts = false})
    end
  end
  return true
end

-- Every player starts in radiation shielding: put on the first time they
-- have a character (not during freeplay's crash cutscene).
function radiation.equip(player)
  storage.ttc.shielded = storage.ttc.shielded or {}
  local character = player.character
  if storage.ttc.shielded[player.index] or not (character and character.valid) then
    return
  end
  storage.ttc.shielded[player.index] = true
  local armor = character.get_inventory(defines.inventory.character_armor)
  local stack = {name = config.starting_armor, count = 1}
  if not (armor and armor.is_empty() and armor.insert(stack) > 0) then
    player.insert(stack)
  end
end

return radiation
