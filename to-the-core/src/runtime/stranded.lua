-- Stranded below (shared/holes.lua): a character fallen through a hole onto
-- a floor where no stairs up can be walked to is stuck for good. Its player
-- is told so ("Uh oh"); after `stranded_delay` the desperation sets in (said
-- in the chat) and it takes `stranded_damage` a second until it dies, or
-- until it can reach stairs up after all (someone builds stairs down into
-- its pit). Then it respawns on the surface (wherever below a player dies,
-- they come back up top), and can come back down for its body: bodies below
-- keep as long as they hold anything.
local config = require("shared.holes")
local shaft_config = require("shared.shaft")
local layers = require("runtime.layers")
local tunnel = require("runtime.tunnel")

local stranded = {}

-- Characters stranded, by unit number: {character, surface_index, since,
-- checked, hurting}.
local function tracked()
  storage.ttc.stranded = storage.ttc.stranded or {}
  return storage.ttc.stranded
end

local function key(x, y)
  return x .. "," .. y
end

-- Whether stairs up can be walked to from `position`: across open ground
-- (not rock, not a bare hole, which falls on down), four ways. Off the
-- floors, and past `stranded_search` tiles of floor, always.
function stranded.way_up(surface, position)
  if not layers.of_surface(surface) then
    return true
  end
  local goals = {}
  for _, entity in pairs(surface.find_entities_filtered({name = shaft_config.stairs_up_name})) do
    local box = entity.bounding_box
    for x = math.floor(box.left_top.x), math.ceil(box.right_bottom.x) - 1 do
      for y = math.floor(box.left_top.y), math.ceil(box.right_bottom.y) - 1 do
        goals[key(x, y)] = true
      end
    end
  end
  if not next(goals) then
    return false
  end
  local generated = {}
  local function passable(x, y)
    local chunk = key(math.floor(x / 32), math.floor(y / 32))
    if generated[chunk] == nil then
      generated[chunk] = surface.is_chunk_generated({math.floor(x / 32), math.floor(y / 32)})
    end
    if not generated[chunk] then
      return false
    end
    local name = surface.get_tile(x, y).name
    return name ~= tunnel.void_tile and name ~= config.tile
  end
  local x0, y0 = math.floor(position.x), math.floor(position.y)
  local queue, seen, head = {{x0, y0}}, {[key(x0, y0)] = true}, 1
  while queue[head] do
    local x, y = queue[head][1], queue[head][2]
    head = head + 1
    if goals[key(x, y)] or head > config.stranded_search then
      return true
    end
    for _, step in ipairs({{1, 0}, {-1, 0}, {0, 1}, {0, -1}}) do
      local nx, ny = x + step[1], y + step[2]
      local k = key(nx, ny)
      if not seen[k] then
        seen[k] = true
        if passable(nx, ny) then
          queue[#queue + 1] = {nx, ny}
        end
      end
    end
  end
  return false
end

-- A character has landed from a fall (runtime/holes.lua).
function stranded.landed(character)
  if not (character and character.valid) then
    return
  end
  local all = tracked()
  if stranded.way_up(character.surface, character.position) then
    all[character.unit_number] = nil
    return
  end
  all[character.unit_number] = {character = character, surface_index = character.surface.index, since = game.tick,
    checked = game.tick}
  local player = character.player
  if player then
    player.create_local_flying_text({text = {"ttc.stranded"}, position = character.position,
      surface = character.surface, time_to_live = 240, speed = 0.5})
  end
end

-- Now and then, whether a way up has opened since.
local function rescued(entry)
  if game.tick - entry.checked < config.stranded_recheck then
    return false
  end
  entry.checked = game.tick
  return stranded.way_up(entry.character.surface, entry.character.position)
end

-- Every `interval` ticks: hurts the stranded, a share of a second's damage.
function stranded.tick(interval)
  local all = tracked()
  for unit_number, entry in pairs(all) do
    local character = entry.character
    if not character.valid or character.surface.index ~= entry.surface_index or rescued(entry) then
      all[unit_number] = nil
    elseif character.player and not character.player.connected then
      -- Its player gone, it waits; back, they get their grace again.
      entry.since, entry.hurting = game.tick, nil
    elseif game.tick - entry.since >= config.stranded_delay then
      if not entry.hurting then
        entry.hurting = true
        if character.player then
          game.print({"ttc.stranded-hurts", character.player.name})
        end
      end
      character.damage(config.stranded_damage * interval / 60, "neutral", config.damage_type)
    end
  end
end

-- Whether a character is stranded, and since when (for the engine test).
function stranded.state(character)
  local entry = character and character.valid and tracked()[character.unit_number]
  return entry and {since = entry.since, hurting = entry.hurting == true} or nil
end

-- A player who died below respawns on the surface, at the force's spawn
-- point there, not on the floor they died on.
function stranded.on_player_respawned(event)
  local player = game.get_player(event.player_index)
  if not (player and player.character and layers.of_surface(player.surface)) then
    return
  end
  local surface = game.surfaces.nauvis
  local spawn = player.force.get_spawn_position(surface)
  local position = surface.find_non_colliding_position("character", spawn, 32, 0.5) or spawn
  player.teleport(position, surface)
end

-- A body below that would go while it still holds something (vanilla's
-- never do: a mod's might) is laid down again in its place, everything in it.
function stranded.on_corpse_expired(event)
  local corpse = event.corpse
  if not (corpse and corpse.valid and layers.of_surface(corpse.surface)) then
    return
  end
  local inventory = corpse.get_inventory(defines.inventory.character_corpse)
  if not inventory or inventory.is_empty() then
    return
  end
  local owner = game.get_player(corpse.character_corpse_player_index)
  local body = corpse.surface.create_entity({name = corpse.name, position = corpse.position,
    inventory_size = #inventory, player_index = owner and owner.index or nil})
  if not body then
    return
  end
  body.character_corpse_tick_of_death = corpse.character_corpse_tick_of_death
  body.character_corpse_death_cause = corpse.character_corpse_death_cause
  local kept = body.get_inventory(defines.inventory.character_corpse)
  for i = 1, #inventory do
    if inventory[i].valid_for_read then
      kept[i].transfer_stack(inventory[i])
    end
  end
end

return stranded
