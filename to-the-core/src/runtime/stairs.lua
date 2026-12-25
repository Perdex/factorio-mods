-- Stairs: a flight down (`stairs_name`) on one floor and its partner up
-- (`stairs_up_name`) at the same spot on the floor below. Players build the
-- flight down, from the stairs item, over three holes in a row; the holes
-- under stairs become stairwell (below). Its partner appears with it and
-- goes with it. The core drill's shafts get pairs of their own, on the ends
-- of the pit (runtime/shaft.lua), just the same: picked up, or destroyed
-- (biters go for either end), a pair goes, and the pit's fence behind it.
--
-- Building from below (the player's toggle, runtime/transfer.lua), the
-- stairs placed are the flight up, and the flight down goes on the floor
-- above, breaking through its floor there: a way back up for a player
-- stranded below.
--
-- Players travel by walking along them: down past the middle of a flight
-- down, or up past the middle of a flight up, to the middle of its partner,
-- where they carry on the same way.
local shaft_config = require("shared.shaft")
local holes_config = require("shared.holes")
local holes = require("runtime.holes")
local layers = require("runtime.layers")
local transfer = require("runtime.transfer")
local tunnel = require("runtime.tunnel")

local stairs = {}

local down_name, up_name = shaft_config.stairs_name, shaft_config.stairs_up_name
stairs.names = {down_name, up_name}
local art_names = shaft_config.stairs_art_names
local teleport_cooldown = 35

-- A direction's unit step, along the stairs going down.
local steps = {
  [defines.direction.north] = {x = 0, y = -1},
  [defines.direction.east] = {x = 1, y = 0},
  [defines.direction.south] = {x = 0, y = 1},
  [defines.direction.west] = {x = -1, y = 0}
}

local function down_step(entity)
  return steps[entity.direction] or steps[defines.direction.north]
end

-- The direction going down from `high` to `low` (offsets of a stairway's end
-- tiles, shared/shaft.lua).
function stairs.direction(high, low)
  local dx, dy = low.x - high.x, low.y - high.y
  if math.abs(dx) > math.abs(dy) then
    return dx > 0 and defines.direction.east or defines.direction.west
  end
  return dy > 0 and defines.direction.south or defines.direction.north
end

-- Art ------------------------------------------------------------------------

-- Where a stairs' art stands: the middle of its top edge.
local function art_position(entity)
  local vertical = entity.direction == defines.direction.north or entity.direction == defines.direction.south
  return {x = entity.position.x, y = entity.position.y - (vertical and 1.5 or 0.5)}
end

local function find_art(entity)
  return entity.surface.find_entities_filtered({name = art_names[entity.name], position = art_position(entity),
    radius = 0.05})[1]
end

-- Gives stairs their picture among buildings, if they haven't one yet.
local function add_art(entity)
  if entity and entity.valid and art_names[entity.name] and not find_art(entity) then
    entity.surface.create_entity({name = art_names[entity.name], position = art_position(entity),
      direction = entity.direction, force = entity.force})
  end
end

local function remove_art(entity)
  local art = entity.valid and find_art(entity)
  if art then
    art.destroy()
  end
end

-- Saves from before stairs had their art get it once.
function stairs.ensure_art()
  if storage.ttc.stairs_art then
    return
  end
  storage.ttc.stairs_art = true
  for _, surface in pairs(game.surfaces) do
    for _, entity in pairs(surface.find_entities_filtered({name = stairs.names})) do
      add_art(entity)
    end
  end
end

-- The tiles a flight stands on, which must be holes.
function stairs.hole_tiles(position, direction)
  local u = steps[direction] or steps[defines.direction.north]
  local tiles = {}
  for k = -1, 1 do
    tiles[#tiles + 1] = {x = math.floor(position.x + u.x * k), y = math.floor(position.y + u.y * k)}
  end
  return tiles
end

-- A step to a flight's left going down (saves from when a shaft's partner
-- below stood a row out that way).
local function outward(direction)
  local u = steps[direction] or steps[defines.direction.north]
  return {x = u.y, y = -u.x}
end

-- Stairs stand on stairwell. Over holes it's solid to walk on, so nothing
-- falls through, and the ground round the hole's edge, so the hole's stone
-- face shows in front of them; still holes for the air. A flight up on
-- plain ground paves it the same, the ground kept hidden under it; floors
-- laid there (concrete, mobile floor: minable tiles) stay as they are.
local function natural_ground(tile)
  return tile.name ~= holes_config.stairwell and not tile.prototype.mineable_properties.minable
    and tile.name ~= "ttc-mobile-floor" and not tunnel.is_void(tile.surface, tile.position)
end

function stairs.cover(entity)
  if not (entity and entity.valid) then
    return
  end
  local surface = entity.surface
  local tiles, grounds = {}, {}
  for _, position in ipairs(stairs.hole_tiles(entity.position, entity.direction)) do
    local tile = surface.get_tile(position.x, position.y)
    if holes.is_hole(surface, position.x, position.y) then
      if tile.name == holes_config.tile then
        tiles[#tiles + 1] = {name = holes_config.stairwell, position = position}
      end
    elseif entity.name == up_name and natural_ground(tile) then
      tiles[#tiles + 1] = {name = holes_config.stairwell, position = position}
      grounds[#grounds + 1] = {position = position, name = tile.name}
    end
  end
  if #tiles > 0 then
    surface.set_tiles(tiles, true, false, true, true)
  end
  for _, ground in ipairs(grounds) do
    surface.set_hidden_tile(ground.position, ground.name)
  end
end

-- Back to the hole, or the ground hidden under the stairwell.
local function uncover(entity)
  if not (entity and entity.valid) then
    return
  end
  local surface = entity.surface
  local tiles = {}
  for _, position in ipairs(stairs.hole_tiles(entity.position, entity.direction)) do
    if surface.get_tile(position.x, position.y).name == holes_config.stairwell then
      local ground = holes.is_hole(surface, position.x, position.y) and holes_config.tile
        or surface.get_hidden_tile(position)
      if ground and ground ~= holes_config.stairwell then
        tiles[#tiles + 1] = {name = ground, position = position}
      end
    end
  end
  if #tiles > 0 then
    surface.set_tiles(tiles, true, false, true, true)
  end
end

-- Covers the holes under every stairs in an area (a shaft's pit just opened
-- under them).
function stairs.cover_area(surface, area)
  for _, entity in pairs(surface.find_entities_filtered({name = stairs.names, area = area})) do
    stairs.cover(entity)
  end
end

local function floor_below(surface)
  local below = layers.below(surface)
  return below and game.surfaces[below.surface_name]
end

-- Whether a flight up fits on `lower` at `position`: on open ground, or
-- over holes (a pit's arm on that floor, its stairs taken up), which the
-- game's check refuses, as holes keep buildings off; so then nothing that
-- keeps buildings off may stand there, and the rest is open ground.
local function partner_fits(lower, position, direction, force)
  if lower.can_place_entity({name = up_name, position = position, direction = direction, force = force}) then
    return true
  end
  for _, tile in ipairs(stairs.hole_tiles(position, direction)) do
    if not holes.is_hole(lower, tile.x, tile.y) then
      local ground = lower.get_tile(tile.x, tile.y)
      if ground.collides_with("object") or tunnel.is_void(lower, ground.position) then
        return false
      end
    end
  end
  local u = steps[direction] or steps[defines.direction.north]
  local along, across = 1.45, 0.45
  local dx, dy = math.abs(u.x) * along + math.abs(u.y) * across, math.abs(u.y) * along + math.abs(u.x) * across
  return lower.count_entities_filtered({area = {{position.x - dx, position.y - dy}, {position.x + dx, position.y + dy}},
    collision_mask = {"object", "floor", "transport_belt", "item", "car"}}) == 0
end

-- The partner up on `lower` for a flight down at `position`; nil if
-- something there is in the way.
local function make_partner(lower, position, direction, force)
  tunnel.ensure_generated(lower, position)
  local partner = lower.find_entity(up_name, position)
  if partner then
    return partner
  end
  if not partner_fits(lower, position, direction, force) then
    return nil
  end
  partner = lower.create_entity({name = up_name, position = position, direction = direction, force = force})
  if partner then
    add_art(partner)
    stairs.cover(partner)
  end
  return partner
end

-- A pair for a core drill's shaft: the flight down on `upper` at
-- `position`, the partner on `lower` at `partner_position`, made whatever is
-- there (the shaft cleared both).
function stairs.make_pair(upper, lower, position, partner_position, direction, force)
  local down = upper.find_entity(down_name, position)
    or upper.create_entity({name = down_name, position = position, direction = direction, force = force})
  local up = lower.find_entity(up_name, partner_position)
    or lower.create_entity({name = up_name, position = partner_position, direction = direction, force = force})
  for _, entity in ipairs({down, up}) do
    if entity then
      add_art(entity)
      stairs.cover(entity)
    end
  end
  return down, up
end

local function refuse(entity, player, reason)
  local surface, position = entity.surface, entity.position
  entity.destroy()
  transfer.give_back(player, {name = down_name, count = 1}, surface, position)
  if player then
    player.create_local_flying_text({text = {"ttc." .. reason}, position = position})
  end
end

-- Whether a flight down fits on `upper` at `position`, breaking through
-- its floor: each of its tiles a hole already, or dug-out ground (no rock,
-- no water) with nothing built on it.
local function breaks_through(upper, position, direction)
  tunnel.ensure_generated(upper, position)
  for _, tile in ipairs(stairs.hole_tiles(position, direction)) do
    if not holes.is_hole(upper, tile.x, tile.y) then
      local ground = upper.get_tile(tile.x, tile.y)
      if tunnel.is_void(upper, ground.position) or ground.collides_with("object")
        or ground.collides_with("water_tile") then
        return false
      end
    end
  end
  local u = steps[direction] or steps[defines.direction.north]
  local along, across = 1.45, 0.45
  local dx, dy = math.abs(u.x) * along + math.abs(u.y) * across, math.abs(u.y) * along + math.abs(u.x) * across
  return upper.count_entities_filtered({area = {{position.x - dx, position.y - dy}, {position.x + dx, position.y + dy}},
    collision_mask = {"object", "floor", "transport_belt", "item", "car"}}) == 0
end

-- Stairs built from below: the flight up here, the flight down on the floor
-- above over holes it breaks there. Returns false if refused.
local function build_up(entity, player)
  local surface, position, direction, force = entity.surface, entity.position, entity.direction, entity.force
  local upper = layers.above(surface)
  if not upper then
    refuse(entity, player, "stairs-no-floor-above")
    return false
  end
  -- The flight down placed in hand makes way for the flight up.
  entity.destroy()
  if not partner_fits(surface, position, direction, force) then
    transfer.give_back(player, {name = down_name, count = 1}, surface, position)
    if player then
      player.create_local_flying_text({text = {"ttc.stairs-blocked-here"}, position = position})
    end
    return false
  end
  if not breaks_through(upper, position, direction) then
    transfer.give_back(player, {name = down_name, count = 1}, surface, position)
    if player then
      player.create_local_flying_text({text = {"ttc.stairs-blocked-above"}, position = position})
    end
    return false
  end
  holes.open(upper, stairs.hole_tiles(position, direction))
  stairs.make_pair(upper, surface, position, position, direction, force)
  return true
end

-- A flight down built (by a player, a robot or a script that says so): it
-- needs its three holes and room for its partner below. Built from below,
-- it's the flight up instead (above). Returns false if it was refused.
function stairs.on_built(entity, player, from_below)
  if entity.name ~= down_name then
    return true
  end
  if from_below then
    return build_up(entity, player)
  end
  local surface, position = entity.surface, entity.position
  local lower = floor_below(surface)
  if not lower then
    refuse(entity, player, "stairs-no-floor-below")
    return false
  end
  for _, tile in ipairs(stairs.hole_tiles(position, entity.direction)) do
    if not holes.is_hole(surface, tile.x, tile.y) then
      refuse(entity, player, "stairs-need-holes")
      return false
    end
  end
  if not make_partner(lower, position, entity.direction, entity.force) then
    refuse(entity, player, "stairs-blocked-below")
    return false
  end
  add_art(entity)
  stairs.cover(entity)
  return true
end

-- The other end of stairs: for a flight down its partner below (at the same
-- spot, or a row out for a shaft's), for a partner its flight above.
local function other_end(entity)
  local step = outward(entity.direction)
  if entity.name == down_name then
    local lower = floor_below(entity.surface)
    if lower then
      return lower.find_entity(up_name, entity.position)
        or lower.find_entity(up_name, {x = entity.position.x + step.x, y = entity.position.y + step.y})
    end
  else
    local upper = layers.above(entity.surface)
    if upper then
      return upper.find_entity(down_name, entity.position)
        or upper.find_entity(down_name, {x = entity.position.x - step.x, y = entity.position.y - step.y})
    end
  end
end

-- Saves from before flights up paved their ground get it once.
function stairs.ensure_up_cover()
  if storage.ttc.stairs_up_cover then
    return
  end
  storage.ttc.stairs_up_cover = true
  for _, surface in pairs(game.surfaces) do
    for _, entity in pairs(surface.find_entities_filtered({name = up_name})) do
      stairs.cover(entity)
    end
  end
end

-- Saves from when the shafts' stairs, or any flight up, couldn't be picked
-- up or destroyed: now they can, from either end.
function stairs.ensure_mineable()
  if storage.ttc.stairs_mineable_both then
    return
  end
  storage.ttc.stairs_mineable = true
  storage.ttc.stairs_mineable_both = true
  for _, surface in pairs(game.surfaces) do
    for _, entity in pairs(surface.find_entities_filtered({name = stairs.names})) do
      entity.minable_flag = true
      entity.destructible = true
    end
  end
end

-- The pit's fence along stairs' handrail (their right going down), if
-- they're a shaft's: half a tile from their middle that way.
local function remove_fence(entity)
  local u = down_step(entity)
  local spot = {x = entity.position.x - u.y * 0.5, y = entity.position.y + u.x * 0.5}
  for _, fence in pairs(entity.surface.find_entities_filtered({name = shaft_config.fence_names, position = spot,
    radius = 0.1})) do
    fence.destroy()
  end
end

-- Either end of stairs mined or destroyed: the other end goes too, and the
-- pit's fence behind each (with the stairs gone it guards nothing).
function stairs.on_removed(entity)
  if entity.name ~= down_name and entity.name ~= up_name then
    return
  end
  local partner = other_end(entity)
  for _, each in ipairs({entity, partner}) do
    if each and each.valid then
      remove_art(each)
      uncover(each)
      remove_fence(each)
      if each ~= entity then
        each.destroy()
      end
    end
  end
end

-- Removes a pair without a trace (for saves whose shafts' stairs move).
function stairs.remove_pair(entity)
  local partner = other_end(entity)
  for _, each in ipairs({entity, partner}) do
    if each and each.valid then
      remove_art(each)
      uncover(each)
      each.destroy()
    end
  end
end

-- Travel ---------------------------------------------------------------------

local function walk_vector(direction)
  local angle = direction / 16 * 2 * math.pi
  return {x = math.sin(angle), y = -math.cos(angle)}
end

-- Where walking in `direction` at `position` on `surface` takes a player:
-- the target surface and position, or nil.
function stairs.travel_target(surface, position, direction)
  local walk = walk_vector(direction)
  for _, entity in pairs(surface.find_entities_filtered({name = stairs.names, position = position, radius = 2.5})) do
    local going_down = entity.name == down_name
    local u = down_step(entity)
    local n = {x = -u.y, y = u.x}
    local dx, dy = position.x - entity.position.x, position.y - entity.position.y
    -- From the middle: + towards the low end.
    local along = dx * u.x + dy * u.y
    local across = dx * n.x + dy * n.y
    local heading = walk.x * u.x + walk.y * u.y
    if math.abs(across) <= 0.5
      and ((going_down and heading > 0.5 and along >= 0 and along <= 1.7)
        or (not going_down and heading < -0.5 and along <= 0 and along >= -1.7)) then
      local partner = other_end(entity)
      if partner then
        return partner.surface, {x = partner.position.x + n.x * across, y = partner.position.y + n.y * across}
      end
    end
  end
end

local function check_player(player)
  local walking = player.walking_state
  storage.ttc.last_teleport = storage.ttc.last_teleport or {}
  if not walking.walking or not player.character
    or game.tick - (storage.ttc.last_teleport[player.index] or 0) < teleport_cooldown then
    return
  end
  local surface, position = stairs.travel_target(player.surface, player.position, walking.direction)
  if not surface then
    return
  end
  local target = surface.find_non_colliding_position("character", position, 2, 0.1) or position
  if player.teleport(target, surface) then
    storage.ttc.last_teleport[player.index] = game.tick
  end
end

function stairs.check_travel()
  for _, player in pairs(game.connected_players) do
    check_player(player)
  end
end

return stairs
