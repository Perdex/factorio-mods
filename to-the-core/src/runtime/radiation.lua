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
  radiation.damage_buildings()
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
  radiation.find_harmed()
end

-- Most buildings aren't made for a radioactive surface: built there (by a
-- player or a robot) they stay, with a notice, but lose health every second
-- until they break. Their ghosts get the notice too.
local function irradiated()
  storage.ttc.irradiated = storage.ttc.irradiated or {}
  return storage.ttc.irradiated
end

-- Whether an entity (or ghost) there isn't made for its surface.
function radiation.harms(entity)
  if level(entity.surface) <= 0 then
    return false
  end
  local ghost = entity.type == "entity-ghost"
  local name = ghost and entity.ghost_name or entity.name
  local kind = ghost and entity.ghost_type or entity.type
  return not (config.surface_types[kind] or config.surface_names[name])
end

-- Only buildings placed from an item: not the hidden parts some buildings
-- are made of.
local function watch(entity)
  local items = entity.prototype.items_to_place_this
  if entity.unit_number and entity.is_entity_with_health and items and #items > 0 then
    irradiated()[entity.unit_number] = entity
  end
end

-- A building (or ghost) built: the notice, and it's watched if it's harmed.
-- Returns whether it will be.
function radiation.on_built(entity, player)
  if not radiation.harms(entity) then
    return false
  end
  if player and player.valid then
    player.create_local_flying_text({text = {"ttc.too-radioactive"}, position = entity.position})
  end
  if entity.type ~= "entity-ghost" then
    watch(entity)
  end
  return true
end

-- One interval of damage to every harmed building still up there.
function radiation.damage_buildings()
  local amount = config.building_damage_per_second * config.interval / 60
  for number, entity in pairs(irradiated()) do
    if not entity.valid or not radiation.harms(entity) then
      irradiated()[number] = nil
    elseif entity.destructible and entity.health then
      entity.damage(amount, "neutral", config.damage_type)
    end
  end
end

-- Buildings already up there (saves from before, other mods' scripts) are
-- found once.
function radiation.find_harmed()
  local surface = game.surfaces["nauvis"]
  if not surface or storage.ttc.irradiated_scanned then
    return
  end
  storage.ttc.irradiated_scanned = true
  for _, force in pairs(game.forces) do
    if force.name ~= "enemy" and force.name ~= "neutral" then
      for _, entity in pairs(surface.find_entities_filtered({force = force})) do
        if radiation.harms(entity) then
          watch(entity)
        end
      end
    end
  end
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
