-- Holes through a floor (SILO.md, shared/holes.lua). Made by script only (hole
-- drills, shafts), over ground dug out on the floor below; kept in storage,
-- per surface and chunk, so falling and venting never search for them.
--   Falling: whatever stands on a bare hole (no scaffolding, no mobile floor
--   over it) drops to the floor below, at the same spot or the closest free
--   one, and on through any bare hole it lands on. Characters and units take
--   `fall_damage` a floor, none landing on a landing pad; items on the
--   ground none. A character landing
--   with no stairs up to walk to is stranded (runtime/stranded.lua).
--   Venting: each hole tile, bare or covered, passes `vent_share` a second of
--   its chunk's pollution to the same chunk below and back.
local config = require("shared.holes")
local layers = require("runtime.layers")
local stranded = require("runtime.stranded")
local tunnel = require("runtime.tunnel")

local holes = {}

local function registry()
  storage.ttc.holes = storage.ttc.holes or {}
  return storage.ttc.holes
end

local function key(x, y)
  return x .. "," .. y
end

local function surface_holes(surface, create)
  local all = registry()
  local record = all[surface.index]
  if not record and create then
    record = {tiles = {}, chunks = {}}
    all[surface.index] = record
  end
  return record
end

local function surface_below(surface)
  local layer = layers.below(surface)
  return layer and layers.surface(layer)
end

-- Whether there's a hole at the tile (bare or covered).
function holes.is_hole(surface, x, y)
  local record = surface_holes(surface)
  return record ~= nil and record.tiles[key(math.floor(x), math.floor(y))] == true
end

-- Whether a hole can be opened at the tile: a floor below, dug out there, and
-- no hole here already.
function holes.can_open(surface, x, y)
  x, y = math.floor(x), math.floor(y)
  local below = surface_below(surface)
  return below ~= nil and not holes.is_hole(surface, x, y) and tunnel.is_open(below, {x = x + 0.5, y = y + 0.5})
end

-- Opens holes at the tiles that can take one: under mobile floor or
-- scaffolding (a placed tile) the hole is the tile hidden under it, showing
-- once that's gone. Returns how many opened.
-- `holes.on_change(surface, positions)`, if set, hears of holes opened or
-- closed (runtime/stairs.lua: the rails beside stairs).
function holes.open(surface, positions)
  local record = surface_holes(surface, true)
  local tiles, hidden = {}, {}
  for _, position in ipairs(positions) do
    local x, y = math.floor(position.x or position[1]), math.floor(position.y or position[2])
    if holes.can_open(surface, x, y) then
      -- Generated first: the map's own generation would lay its ground over
      -- the hole later.
      tunnel.ensure_generated(surface, {x = x + 0.5, y = y + 0.5})
      local current = surface.get_tile(x, y)
      if current.prototype.mineable_properties.minable or current.name == "ttc-mobile-floor" then
        hidden[#hidden + 1] = {x = x, y = y}
      else
        tiles[#tiles + 1] = {name = config.tile, position = {x, y}}
      end
      record.tiles[key(x, y)] = true
      local cx, cy = math.floor(x / 32), math.floor(y / 32)
      local chunk = record.chunks[key(cx, cy)]
      if not chunk then
        chunk = {x = cx, y = cy, count = 0}
        record.chunks[key(cx, cy)] = chunk
      end
      chunk.count = chunk.count + 1
    end
  end
  if #tiles > 0 then
    surface.set_tiles(tiles, true, false, true, true)
  end
  for _, position in ipairs(hidden) do
    surface.set_hidden_tile(position, config.tile)
  end
  if holes.on_change then
    holes.on_change(surface, positions)
  end
  return #tiles + #hidden
end

-- Closes holes, laying `tile` (the ground they were dug from) over them.
function holes.close(surface, positions, tile)
  local record = surface_holes(surface)
  if not record then
    return
  end
  local tiles = {}
  for _, position in ipairs(positions) do
    local x, y = math.floor(position.x or position[1]), math.floor(position.y or position[2])
    if record.tiles[key(x, y)] then
      record.tiles[key(x, y)] = nil
      local cx, cy = math.floor(x / 32), math.floor(y / 32)
      local chunk = record.chunks[key(cx, cy)]
      if chunk then
        chunk.count = chunk.count - 1
        if chunk.count <= 0 then
          record.chunks[key(cx, cy)] = nil
        end
      end
      if surface.get_tile(x, y).name == config.tile then
        tiles[#tiles + 1] = {name = tile, position = {x, y}}
      else
        surface.set_hidden_tile({x, y}, tile)
      end
    end
  end
  if #tiles > 0 then
    surface.set_tiles(tiles, true, false, true, true)
  end
  if holes.on_change then
    holes.on_change(surface, positions)
  end
end

-- Saves from before holes: each manhole becomes the 2x2 hole it stood for
-- (where the floor below is still dug out), and goes.
function holes.migrate_manholes()
  for _, surface in pairs(game.surfaces) do
    for _, manhole in pairs(surface.find_entities_filtered({name = "ttc-manhole"})) do
      local x, y = manhole.position.x, manhole.position.y
      manhole.destroy()
      holes.open(surface, {{x - 0.5, y - 0.5}, {x + 0.5, y - 0.5}, {x - 0.5, y + 0.5}, {x + 0.5, y + 0.5}})
    end
  end
end

-- Falling ------------------------------------------------------------------------

-- A hole nothing stands over: not covered by a tile, nor by stairs (which go
-- over holes, runtime/stairs.lua).
local stairs_name = require("shared.shaft").stairs_name

local function bare_hole(surface, position)
  if surface.get_tile(position.x, position.y).name ~= config.tile then
    return false
  end
  return surface.count_entities_filtered({name = stairs_name, area = {{position.x - 0.01, position.y - 0.01},
    {position.x + 0.01, position.y + 0.01}}}) == 0
end

-- Where something falling from `surface` at `position` lands: the first floor
-- down without a bare hole or stairs down there, and how many floors that is.
-- Whether stairs going down stand there: landing on them, a fall goes on to
-- the floor they lead to, the lower of the two they join.
local function stairs_down(surface, position)
  return surface.count_entities_filtered({name = stairs_name, area = {{position.x - 0.01, position.y - 0.01},
    {position.x + 0.01, position.y + 0.01}}}) > 0
end

local function landing(surface, position)
  local target, floors = surface, 0
  repeat
    local below = surface_below(target)
    if not below then
      break
    end
    target, floors = below, floors + 1
  until not bare_hole(target, position) and not stairs_down(target, position)
  return target, floors
end

-- Whether a landing pad covers the spot: a fall onto one does no harm.
local function on_pad(surface, position)
  return surface.count_entities_filtered({name = config.landing_pad, area = {{position.x - 0.01, position.y - 0.01},
      {position.x + 0.01, position.y + 0.01}}}) > 0
end

-- Units take at most `unit_fall_cap` of their health, however far they fall
-- (before resistances); nothing landing on a landing pad is hurt.
local function hurt(entity, floors)
  if entity and entity.valid and floors > 0 and not on_pad(entity.surface, entity.position) then
    local damage = config.fall_damage * floors
    if entity.type == "unit" then
      damage = math.min(damage, config.unit_fall_cap * entity.max_health)
    end
    entity.damage(damage, "neutral", "physical")
  end
end

-- Drops an entity on a bare hole to where it lands. Returns the floor it
-- landed on.
function holes.fall(entity)
  local surface, position = entity.surface, entity.position
  local target, floors = landing(surface, position)
  if floors == 0 then
    return nil
  end
  if entity.type == "character" then
    local spot = target.find_non_colliding_position(entity.name, position, 10, 0.1) or position
    local player = entity.player
    if player then
      player.teleport(spot, target)
    else
      entity.teleport(spot, target)
    end
    hurt(entity, floors)
    -- Somewhere with no way back up?
    stranded.landed(entity)
  elseif entity.type == "unit" then
    local spot = target.find_non_colliding_position(entity.name, position, 10, 0.1) or position
    local landed = target.create_entity({name = entity.name, position = spot, force = entity.force})
    if landed then
      landed.health = entity.health
    end
    entity.destroy()
    hurt(landed, floors)
  elseif entity.type == "item-entity" then
    target.spill_item_stack({position = position, stack = entity.stack, allow_belts = false})
    entity.destroy()
  end
  return target
end

-- Players fall as soon as they step on one (often, but cheap: one tile each).
function holes.check_players()
  for _, player in pairs(game.connected_players) do
    local character = player.character
    if character and not player.vehicle and bare_hole(character.surface, character.position) then
      holes.fall(character)
    end
  end
end

-- Everything else on a hole, now and then: units and items on the ground in
-- the chunks that have holes.
function holes.check_others()
  for surface_index, record in pairs(registry()) do
    local surface = game.surfaces[surface_index]
    if surface then
      for _, chunk in pairs(record.chunks) do
        local area = {{chunk.x * 32, chunk.y * 32}, {chunk.x * 32 + 32, chunk.y * 32 + 32}}
        for _, entity in pairs(surface.find_entities_filtered({area = area,
          type = {"unit", "item-entity", "character"}})) do
          if entity.valid and not (entity.type == "character" and entity.player)
            and bare_hole(surface, entity.position) then
            holes.fall(entity)
          end
        end
      end
    else
      registry()[surface_index] = nil
    end
  end
end

-- Venting ------------------------------------------------------------------------

function holes.vent(seconds)
  for surface_index, record in pairs(registry()) do
    local surface = game.surfaces[surface_index]
    local below = surface and surface_below(surface)
    if below then
      for _, chunk in pairs(record.chunks) do
        local share = math.min(config.vent_cap, config.vent_share * chunk.count) * seconds
        local position = {chunk.x * 32 + 16, chunk.y * 32 + 16}
        local up, down = surface.get_pollution(position), below.get_pollution(position)
        local moved = share * (up - down)
        surface.set_pollution(position, up - moved)
        below.set_pollution(position, down + moved)
      end
    end
  end
end

return holes
