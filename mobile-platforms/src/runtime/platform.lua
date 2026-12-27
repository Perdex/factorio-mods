-- Moving things one tile: a whole mobile floor platform, or a pusher with what
-- it pushes. All or nothing: anything that can't move blocks the push.
-- Everything else teleports, keeping its state and wires; belts and their kin
-- can't, so they are cloned, which keeps their items on their lanes.
-- Other mods name their own entities that never move, or neither move nor
-- block, in the mod-data (prototypes/base.lua).
local pusher_config = require("shared.pusher")

local registered = prototypes.mod_data[pusher_config.mod_data].data

local platform = {}

local floor_tile = pusher_config.floor_tile

-- Never move, so a platform with them on it can't either.
local fixed_types = {}
for _, name in ipairs({"straight-rail", "half-diagonal-rail", "curved-rail-a", "curved-rail-b", "elevated-straight-rail",
  "elevated-half-diagonal-rail", "elevated-curved-rail-a", "elevated-curved-rail-b", "rail-ramp", "rail-support",
  "legacy-straight-rail", "legacy-curved-rail", "rail-signal", "rail-chain-signal", "train-stop", "locomotive",
  "cargo-wagon", "fluid-wagon", "artillery-wagon", "linked-belt",
  -- Rooted in the ground, or part of it: trees, rocks and cliffs.
  "tree", "simple-entity", "cliff"}) do
  fixed_types[name] = true
end
local fixed_names = {}
for _, name in ipairs(registered.fixed_names or {}) do
  fixed_names[name] = true
end

local passive_names = {[pusher_config.builder_chest] = true, [pusher_config.deconstructor_chest] = true,
  [pusher_config.signal_entity] = true}
for _, name in ipairs(registered.passive_names or {}) do
  passive_names[name] = true
end

-- Companions don't move with a platform (their owner puts them back), but
-- one whose owner isn't moving is in the way like any building.
local companion_names = {}
for _, name in ipairs(registered.companion_names or {}) do
  companion_names[name] = true
  passive_names[name] = true
end

-- Tiles a platform never moves onto, besides those players can't walk on.
local blocked_tiles = {}
for _, name in ipairs(registered.blocked_tiles or {}) do
  blocked_tiles[name] = true
end

-- Whether a platform can't move onto a tile: rock, water, the unknown, or a
-- blocked tile.
local function solid(surface, x, y)
  local chunk = {x = math.floor(x / 32), y = math.floor(y / 32)}
  if not surface.is_chunk_generated(chunk) then
    return true
  end
  local tile = surface.get_tile(x, y)
  return tile.collides_with("player") or blocked_tiles[tile.name] == true
end

-- The ground mobile floor leaves where it moves off, if it hid none.
local function ground_tile(surface)
  return (registered.ground_tiles or {})[surface.name] or "landfill"
end

-- Neither move nor block: effects and the like, and what bores and pushers
-- put back themselves after a move.
local passive_types = {}
for _, name in ipairs({"resource", "corpse", "character-corpse", "fire", "sticker", "smoke-with-trigger", "explosion",
  "highlight-box", "tile-ghost", "item-request-proxy", "deconstructible-tile-proxy"}) do
  passive_types[name] = true
end

-- Carried along without needing tiles under all of them, and never in the way.
local rider_types = {["character"] = true, ["car"] = true, ["spider-vehicle"] = true, ["item-entity"] = true,
  ["entity-ghost"] = true}

-- Can't be teleported.
local belt_types = {["transport-belt"] = true, ["underground-belt"] = true, ["splitter"] = true, ["loader-1x1"] = true,
  ["loader"] = true}

local wire_ids = {defines.wire_connector_id.circuit_red, defines.wire_connector_id.circuit_green}

local function key(x, y)
  return x .. "," .. y
end

local function passive(entity)
  return passive_types[entity.type] or passive_names[entity.name] == true
end
platform.passive = passive

-- Placed tiles (concrete, paths) mobile floor has moved over, by surface
-- index and square: the game keeps only natural ground under a tile, so the
-- floor remembers them to put back.
local function under_floor(surface_index)
  storage.under_floor = storage.under_floor or {}
  local squares = storage.under_floor[surface_index]
  if not squares then
    squares = {}
    storage.under_floor[surface_index] = squares
  end
  return squares
end

-- What a placed tile at (x, y) covers: the tile it leaves when taken up.
function platform.covered(surface, x, y)
  local remembered = storage.under_floor and storage.under_floor[surface.index]
  return remembered and remembered[key(x, y)] or surface.get_tile(x, y).hidden_tile or ground_tile(surface)
end

-- Forgets what was under the floor at these tiles ({position = {x, y} or
-- {x = , y = }}), giving back the names.
function platform.forget(surface_index, tiles)
  local remembered = storage.under_floor and storage.under_floor[surface_index]
  local names = {}
  if remembered then
    for i, tile in ipairs(tiles) do
      local position = tile.position
      local k = key(position.x or position[1], position.y or position[2])
      names[i] = remembered[k]
      remembered[k] = nil
    end
  end
  return names
end

-- A surface gone or cleared: nothing under its floor any more.
function platform.forget_surface(surface_index)
  if storage.under_floor then
    storage.under_floor[surface_index] = nil
  end
end

-- Whether mobile floor laid over this tile prototype keeps it to put back: a
-- placed tile (one that can be mined), not mobile floor itself.
function platform.keeps(prototype)
  return prototype.name ~= floor_tile and prototype.mineable_properties.minable
end

-- Mobile floor now lies on these squares ({position = {x, y} or {x = , y = },
-- name = the tile it was laid over}): remembers the placed ones among them
-- that the game didn't keep as the hidden tile. Call after laying it.
function platform.remember(surface, tiles)
  local remembered = under_floor(surface.index)
  for _, tile in ipairs(tiles) do
    local x, y = tile.position.x or tile.position[1], tile.position.y or tile.position[2]
    local k = key(x, y)
    remembered[k] = nil
    local now = surface.get_tile(x, y)
    if now.name == floor_tile and platform.keeps(prototypes.tile[tile.name]) and now.hidden_tile ~= tile.name then
      remembered[k] = tile.name
    end
  end
end

-- Lays mobile floor on squares ({x, y}), remembering the placed tiles it
-- covers. raise: whether to raise script_raised_set_tiles.
function platform.lay_floor(surface, positions, raise)
  local covered, tiles = {}, {}
  for i, position in ipairs(positions) do
    covered[i] = {name = surface.get_tile(position[1], position[2]).name, position = position}
    tiles[i] = {name = floor_tile, position = position}
  end
  surface.set_tiles(tiles, true, false, raise == true, raise == true)
  platform.remember(surface, covered)
end
local lay_floor = platform.lay_floor

-- Takes mobile floor up from squares ({x, y}), putting back what it covered.
local function lift_floor(surface, positions)
  local tiles = {}
  for i, position in ipairs(positions) do
    tiles[i] = {name = platform.covered(surface, position[1], position[2]), position = position}
  end
  platform.forget(surface.index, tiles)
  surface.set_tiles(tiles, true, false, false)
end

-- Whether `force` may move an entity of another force: always its own, a
-- friend's and neutral ones; others only with the "push other forces'
-- buildings" setting on.
local function foreign(entity, force)
  if not force or entity.force == force or entity.force.name == "neutral" or force.get_friend(entity.force) then
    return false
  end
  return not settings.global["mobile-platforms-push-foreign"].value
end

local function fixed(entity)
  -- The crash site's wreckage too, whatever it's built as.
  return fixed_types[entity.type] or fixed_names[entity.name] or entity.name:find("^crash%-site%-") ~= nil
end

-- The tiles an entity stands on, as {x, y} of their corners.
local function footprint(entity)
  local box = entity.bounding_box
  local tiles = {}
  for x = math.floor(box.left_top.x + 0.05), math.floor(box.right_bottom.x - 0.05) do
    for y = math.floor(box.left_top.y + 0.05), math.floor(box.right_bottom.y - 0.05) do
      tiles[#tiles + 1] = {x, y}
    end
  end
  return tiles
end

-- Tiles (a set of squares by key) connected to the mobile floor tile at
-- `position`, or nil if there is none.
function platform.connected(surface, position)
  local start = {math.floor(position.x), math.floor(position.y)}
  if surface.get_tile(start[1], start[2]).name ~= floor_tile then
    return nil
  end
  local squares = {[key(start[1], start[2])] = start}
  local todo = {start}
  while #todo > 0 do
    local square = table.remove(todo)
    for _, step in ipairs({{1, 0}, {-1, 0}, {0, 1}, {0, -1}}) do
      local x, y = square[1] + step[1], square[2] + step[2]
      if not squares[key(x, y)] and surface.get_tile(x, y).name == floor_tile then
        squares[key(x, y)] = {x, y}
        todo[#todo + 1] = {x, y}
      end
    end
  end
  return squares
end

-- Everything standing on the squares.
function platform.riders(surface, squares)
  local left, top, right, bottom = math.huge, math.huge, -math.huge, -math.huge
  for _, square in pairs(squares) do
    left, top = math.min(left, square[1]), math.min(top, square[2])
    right, bottom = math.max(right, square[1] + 1), math.max(bottom, square[2] + 1)
  end
  local riders = {}
  for _, entity in pairs(surface.find_entities_filtered({area = {{left, top}, {right, bottom}}})) do
    if not passive(entity) then
      for _, tile in ipairs(footprint(entity)) do
        if squares[key(tile[1], tile[2])] then
          riders[#riders + 1] = entity
          break
        end
      end
    end
  end
  return riders
end

-- The squares under some entities, for moving them without a platform.
function platform.squares_under(entities)
  local squares = {}
  for _, entity in ipairs(entities) do
    for _, tile in ipairs(footprint(entity)) do
      squares[key(tile[1], tile[2])] = tile
    end
  end
  return squares
end

-- The building at a position that a pusher could push.
function platform.building_at(surface, position, except)
  for _, entity in pairs(surface.find_entities_filtered({position = position})) do
    if entity ~= except and not passive(entity) and not rider_types[entity.type] then
      return entity
    end
  end
end

-- Whether squares and the entities on them can all move by `vector`.
-- carried: companions of what moves, which come along (e.g. a tunnel bore's
-- loaders); other companions are in the way like any building. If not, also why, as a
-- reason key, and the entity in the way, if any:
--   "cant-move"     an entity on the platform that never moves
--   "partly-on"     an entity only partly on the platform
--   "floor-blocked" an entity in the way of the platform
--   "floor-rock"    rock (or the unknown, or a blocked tile) in the way of the platform
--   "foreign"       an entity of another force `force` may not move (a
--                   setting, for PvP)
function platform.can_move(surface, squares, entities, vector, carried, force)
  local moving = {}
  for _, loader in ipairs(carried or {}) do
    moving[loader] = true
  end
  for _, entity in ipairs(entities) do
    if fixed(entity) then
      return false, "cant-move", entity
    end
    if not rider_types[entity.type] and foreign(entity, force) then
      return false, "foreign", entity
    end
    moving[entity] = true
    if not rider_types[entity.type] then
      for _, tile in ipairs(footprint(entity)) do
        if not squares[key(tile[1], tile[2])] then
          return false, "partly-on", entity
        end
      end
    end
  end
  for _, square in pairs(squares) do
    local x, y = square[1] + vector.x, square[2] + vector.y
    if not squares[key(x, y)] then
      if solid(surface, x, y) then
        return false, "floor-rock"
      end
      for _, entity in pairs(surface.find_entities_filtered({area = {{x + 0.1, y + 0.1}, {x + 0.9, y + 0.9}}})) do
        local companion = companion_names[entity.name] == true
        if not moving[entity] and (companion or not passive(entity)) and not rider_types[entity.type]
          and next(entity.prototype.collision_mask.layers) then
          return false, "floor-blocked", entity
        end
      end
    end
  end
  return true
end

-- Whether a character overlaps anything it can't walk through: a building
-- moved onto it, or it carried into one.
local function stuck(character)
  local layers = {}
  for layer in pairs(character.prototype.collision_mask.layers) do
    layers[#layers + 1] = layer
  end
  local box = character.bounding_box
  local area = {{box.left_top.x + 0.01, box.left_top.y + 0.01}, {box.right_bottom.x - 0.01, box.right_bottom.y - 0.01}}
  local surface = character.surface
  for _, entity in pairs(surface.find_entities_filtered({area = area, collision_mask = layers})) do
    if entity ~= character and entity.type ~= "character" then
      return true
    end
  end
  return surface.count_tiles_filtered({area = area, collision_mask = layers, limit = 1}) > 0
end

-- Nudges every character in `area` that is stuck to the nearest spot it can
-- stand on.
function platform.unstick(surface, area)
  for _, character in pairs(surface.find_entities_filtered({type = "character", area = area})) do
    if character.valid and not character.vehicle and stuck(character) then
      local free = surface.find_non_colliding_position(character.name, character.position, 10, 0.1)
      if free then
        character.teleport(free)
      end
    end
  end
end

-- The squares and where `to` puts each, as an area with a tile to spare
-- around it.
local function around(squares, to)
  local left, top, right, bottom = math.huge, math.huge, -math.huge, -math.huge
  for _, square in pairs(squares) do
    for _, at in ipairs({square, to(square)}) do
      left, top = math.min(left, at[1]), math.min(top, at[2])
      right, bottom = math.max(right, at[1] + 1), math.max(bottom, at[2] + 1)
    end
  end
  return {{left - 1, top - 1}, {right + 1, bottom + 1}}
end

-- Clones an entity by `vector` in place of moving it. A clone only keeps wires
-- to what is cloned with it, so it gets the rest back by hand.
local function clone(surface, entity, vector)
  local wires = {}
  for _, id in ipairs(wire_ids) do
    local connector = entity.get_wire_connector(id, false)
    for _, connection in pairs(connector and connector.connections or {}) do
      wires[#wires + 1] = {id = id, target = connection.target, origin = connection.origin}
    end
  end
  local name = entity.name
  local position = {x = entity.position.x + vector.x, y = entity.position.y + vector.y}
  surface.clone_entities({entities = {entity}, destination_offset = {vector.x, vector.y}, snap_to_grid = false})
  entity.destroy()
  local moved = surface.find_entity(name, position)
  if moved then
    for _, wire in ipairs(wires) do
      if wire.target.valid then
        moved.get_wire_connector(wire.id, true).connect_to(wire.target, false, wire.origin)
      end
    end
  end
  return moved
end

-- Moves the floor tiles: new ones ahead first, then what they covered back
-- where they were.
local function move_tiles(surface, squares, vector)
  local ahead, behind = {}, {}
  for _, square in pairs(squares) do
    local x, y = square[1] + vector.x, square[2] + vector.y
    if not squares[key(x, y)] then
      ahead[#ahead + 1] = {x, y}
    end
    if not squares[key(square[1] - vector.x, square[2] - vector.y)] then
      behind[#behind + 1] = {square[1], square[2]}
    end
  end
  lay_floor(surface, ahead)
  lift_floor(surface, behind)
end

-- Moves everything, frontmost first so each spot is free for the one behind.
-- `hooks.before` is called per entity before anything moves, `hooks.after`
-- once everything has: a bore's loaders go back on only where nothing has
-- moved in (a teleport doesn't check what's there). move_floor: whether the
-- squares are floor tiles to take along.
function platform.move(surface, squares, entities, vector, move_floor, hooks)
  table.sort(entities, function(a, b)
    return a.position.x * vector.x + a.position.y * vector.y > b.position.x * vector.x + b.position.y * vector.y
  end)
  for _, entity in ipairs(entities) do
    hooks.before(entity)
  end
  if move_floor then
    move_tiles(surface, squares, vector)
  end
  local moved = {}
  for _, entity in ipairs(entities) do
    if belt_types[entity.type] or not entity.teleport(vector.x, vector.y) then
      clone(surface, entity, vector)
    else
      moved[#moved + 1] = entity
    end
  end
  for _, entity in ipairs(moved) do
    hooks.after(entity)
  end
  -- Players carried into something, or something pushed onto them.
  platform.unstick(surface, around(squares, function(square)
    return {square[1] + vector.x, square[2] + vector.y}
  end))
end

-- Turning ---------------------------------------------------------------------

-- A quarter turn about `centre` (a tile centre), clockwise on the screen or
-- not: the offset (dx, dy) becomes (-dy, dx), or (dy, -dx).
local function turn_offset(dx, dy, clockwise)
  if clockwise then
    return -dy, dx
  end
  return dy, -dx
end

local function turn_point(point, centre, clockwise)
  local dx, dy = turn_offset(point.x - centre.x, point.y - centre.y, clockwise)
  return {x = centre.x + dx, y = centre.y + dy}
end

local function turn_square(square, centre, clockwise)
  local middle = turn_point({x = square[1] + 0.5, y = square[2] + 0.5}, centre, clockwise)
  return {math.floor(middle.x), math.floor(middle.y)}
end

-- A quarter turn of a direction (16 to the circle).
function platform.turn_direction(direction, clockwise)
  return (direction + (clockwise and 4 or 12)) % 16
end

-- Whether an entity can face another way when turned; a footprint that's
-- square doesn't need to.
local function turnable(entity)
  local box = entity.bounding_box
  local width, height = box.right_bottom.x - box.left_top.x, box.right_bottom.y - box.left_top.y
  return math.abs(width - height) < 0.01 or entity.prototype.supports_direction
end

-- Turns the platform under `centre` a quarter turn, with everything on it,
-- if all of it can turn, the ground it turns onto is clear and nobody stands
-- on either. Returns true, or false, why (as platform.can_move gives it, or
-- "not-on-platform", "cant-turn" or "player-in-way") and the entity in the
-- way. `hooks.before` and `hooks.after`
-- are called per entity as for a move, `hooks.turned` after it with whether
-- it turned clockwise. `hooks.carried(entities)` gives what comes along
-- without being on the platform (bores' loaders).
function platform.turn(surface, centre, clockwise, hooks, force)
  local squares = platform.connected(surface, centre)
  if not squares then
    return false, "not-on-platform"
  end
  local entities = platform.riders(surface, squares)
  local moving = {}
  for _, entity in ipairs(entities) do
    if fixed(entity) then
      return false, "cant-move", entity
    end
    if not rider_types[entity.type] and foreign(entity, force) then
      return false, "foreign", entity
    end
    moving[entity] = true
    if not rider_types[entity.type] then
      for _, tile in ipairs(footprint(entity)) do
        if not squares[key(tile[1], tile[2])] then
          return false, "partly-on", entity
        end
      end
      if not turnable(entity) then
        return false, "cant-turn", entity
      end
    end
  end
  for _, loader in ipairs(hooks.carried and hooks.carried(entities) or {}) do
    moving[loader] = true
  end
  local turned = {}
  for _, square in pairs(squares) do
    local to = turn_square(square, centre, clockwise)
    turned[key(to[1], to[2])] = to
  end
  -- Nobody may stand on the platform or the ground it turns onto: carried
  -- round, or turned onto, they could end up inside a building.
  for _, area_squares in ipairs({squares, turned}) do
    for _, square in pairs(area_squares) do
      local x, y = square[1], square[2]
      local standing = surface.find_entities_filtered({type = "character",
        area = {{x, y}, {x + 1, y + 1}}, limit = 1})[1]
      if standing then
        return false, "player-in-way", standing
      end
    end
  end
  for name, square in pairs(turned) do
    if not squares[name] then
      local x, y = square[1], square[2]
      if solid(surface, x, y) then
        return false, "floor-rock"
      end
      for _, entity in pairs(surface.find_entities_filtered({area = {{x + 0.1, y + 0.1}, {x + 0.9, y + 0.9}}})) do
        local companion = companion_names[entity.name] == true
        if not moving[entity] and (companion or not passive(entity)) and not rider_types[entity.type]
          and next(entity.prototype.collision_mask.layers) then
          return false, "floor-blocked", entity
        end
      end
    end
  end

  for _, entity in ipairs(entities) do
    hooks.before(entity)
  end
  -- The floor: new tiles where it turns to, what they covered back where it
  -- turned from.
  local laid, uncovered = {}, {}
  for name, square in pairs(turned) do
    if not squares[name] then
      laid[#laid + 1] = {square[1], square[2]}
    end
  end
  for name, square in pairs(squares) do
    if not turned[name] then
      uncovered[#uncovered + 1] = {square[1], square[2]}
    end
  end
  lay_floor(surface, laid)
  lift_floor(surface, uncovered)

  -- Most things teleport and turn. Belts can't teleport, and their new
  -- spots may still hold belts that haven't moved yet: they're all taken up
  -- first, items per lane and wires noted, then laid down turned.
  local done, belts = {}, {}
  for _, entity in ipairs(entities) do
    local position = turn_point(entity.position, centre, clockwise)
    local direction = entity.supports_direction and platform.turn_direction(entity.direction, clockwise)
    if belt_types[entity.type] then
      belts[#belts + 1] = {entity = entity, position = position, direction = direction}
    else
      local result = entity
      if not entity.teleport(position) then
        result = clone(surface, entity, {x = position.x - entity.position.x, y = position.y - entity.position.y})
      end
      if result and result.valid then
        if direction and result.direction ~= direction then
          result.direction = direction
        end
        done[#done + 1] = result
      end
    end
  end
  for _, belt in ipairs(belts) do
    local entity = belt.entity
    belt.name, belt.force, belt.number = entity.name, entity.force, entity.unit_number
    belt.lanes = {}
    for index = 1, entity.get_max_transport_line_index() do
      belt.lanes[index] = entity.get_transport_line(index).get_contents()
    end
    belt.wires = {}
    for _, id in ipairs(wire_ids) do
      local connector = entity.get_wire_connector(id, false)
      for _, connection in pairs(connector and connector.connections or {}) do
        belt.wires[#belt.wires + 1] = {id = id, target = connection.target.owner,
          number = connection.target.owner.unit_number, target_id = connection.target.wire_connector_id,
          origin = connection.origin}
      end
    end
  end
  for _, belt in ipairs(belts) do
    belt.entity.destroy()
  end
  local laid_belts = {}
  for _, belt in ipairs(belts) do
    local placed = surface.create_entity({name = belt.name, position = belt.position, direction = belt.direction,
      force = belt.force})
    if placed then
      laid_belts[belt.number] = placed
      for index, items in pairs(belt.lanes) do
        local line = placed.get_transport_line(index)
        for _, item in ipairs(items) do
          for _ = 1, item.count do
            line.insert_at_back({name = item.name, quality = item.quality, count = 1})
          end
        end
      end
      done[#done + 1] = placed
    end
  end
  for _, belt in ipairs(belts) do
    local placed = laid_belts[belt.number]
    for _, wire in ipairs(placed and belt.wires or {}) do
      local target = wire.target.valid and wire.target or laid_belts[wire.number]
      if target then
        placed.get_wire_connector(wire.id, true).connect_to(target.get_wire_connector(wire.target_id, true), false,
          wire.origin)
      end
    end
  end
  for _, entity in ipairs(done) do
    hooks.after(entity)
    if hooks.turned then
      hooks.turned(entity, clockwise)
    end
  end
  platform.unstick(surface, around(squares, function(square)
    return turn_square(square, centre, clockwise)
  end))
  return true
end

return platform
