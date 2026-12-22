-- Underground terrain: everything is void except opened tiles, and the void
-- bordering open ground gets a rock wall (shared/tunnel.lua) so the open area
-- reads as a tunnel cut into rock.
local wall_config = require("shared.tunnel")
local veins = require("runtime.veins")

local tunnel = {
  void_tile = "out-of-map"
}

local function tile_center(position)
  return {x = math.floor(position.x) + 0.5, y = math.floor(position.y) + 0.5}
end

-- Generates the position's chunk now, so later generation can't overwrite
-- tiles or walls placed in it. Layer surfaces are 1x1 tile maps: chunks
-- outside those bounds never generate (they are already void), so they are
-- only marked generated, which lets them be charted.
function tunnel.ensure_generated(surface, position)
  local chunk = {x = math.floor(position.x / 32), y = math.floor(position.y / 32)}
  if surface.is_chunk_generated(chunk) then
    return
  end
  surface.request_to_generate_chunks(position, 0)
  surface.force_generate_chunk_requests()
  if not surface.is_chunk_generated(chunk) then
    surface.set_chunk_generated_status(chunk, defines.chunk_generated_status.entities)
  end
end

function tunnel.is_void(surface, position)
  return surface.get_tile(position).name == tunnel.void_tile
end

-- Whether a position is dug out; ungenerated chunks are solid rock.
function tunnel.is_open(surface, position)
  local chunk = {x = math.floor(position.x / 32), y = math.floor(position.y / 32)}
  return surface.is_chunk_generated(chunk) and not tunnel.is_void(surface, position)
end

-- The rock wall and vein ore: everything a rock tile shows.
local rock_names = {wall_config.wall_name}
for _, vein_name in ipairs(wall_config.vein_names) do
  rock_names[#rock_names + 1] = wall_config.vein_name(vein_name)
end

local function is_open(surface, center, offset)
  local position = {x = center.x + offset.x, y = center.y + offset.y}
  tunnel.ensure_generated(surface, position)
  return not tunnel.is_void(surface, position)
end

-- Which of a rock tile's 8 neighbours are open, as a mask (shared/tunnel.lua).
local function open_mask(surface, center)
  local mask = 0
  for bit, offset in ipairs(wall_config.neighbours) do
    if is_open(surface, center, offset) then
      mask = mask + 2 ^ (bit - 1)
    end
  end
  return mask
end

-- Rock tiles a resource radar has shown (runtime/radar.lua), by surface
-- index and tile: their ore shows though no tunnel reaches them yet.
local function revealed_tiles(surface)
  storage.ttc.revealed_tiles = storage.ttc.revealed_tiles or {}
  storage.ttc.revealed_tiles[surface.index] = storage.ttc.revealed_tiles[surface.index] or {}
  return storage.ttc.revealed_tiles[surface.index]
end

local function tile_key(center)
  return math.floor(center.x) .. ":" .. math.floor(center.y)
end

function tunnel.is_revealed(surface, center)
  local tiles = storage.ttc and storage.ttc.revealed_tiles
  return tiles ~= nil and tiles[surface.index] ~= nil and tiles[surface.index][tile_key(center)] == true
end

-- Replaces the rock wall on one tile to match its open neighbours, with ore
-- showing on it if a side is open and the rock belongs to a vein. A tile a
-- radar revealed shows its ore and icon even if nothing around it is open.
local function rebuild_walls(surface, center)
  for _, wall in pairs(surface.find_entities_filtered({
    name = rock_names,
    area = {{center.x - 0.1, center.y - 0.1}, {center.x + 0.1, center.y + 0.1}}
  })) do
    wall.destroy()
  end
  if not tunnel.is_void(surface, center) then
    return
  end

  local mask = open_mask(surface, center)
  local exposed = false
  if mask > 0 then
    local x, y = math.floor(center.x), math.floor(center.y)
    local variants = wall_config.rock_wall.variants
    local shape = wall_config.shape_index[wall_config.normalise(mask)]
    local wall = surface.create_entity({name = wall_config.wall_name, position = center})
    wall.graphics_variation = (shape - 1) * variants + math.floor(veins.hash(x, y, 23) * variants) + 1
    for bit = 0, 6, 2 do
      exposed = exposed or math.floor(mask / 2 ^ bit) % 2 == 1
    end
  end

  local revealed = tunnel.is_revealed(surface, center)
  local vein = (exposed or revealed) and veins.at(surface, center)
  if vein then
    local ore = surface.create_entity({name = wall_config.vein_name(vein.name), position = center})
    local x, y = math.floor(center.x), math.floor(center.y)
    ore.graphics_variation = math.floor(veins.hash(x, y, 17) * wall_config.vein_variations) + 1
    -- Every third tile along a face also carries the vein's icon; it goes
    -- when the ore does.
    if (x + y) % 3 == 0 or revealed then
      rendering.draw_sprite({
        sprite = veins.sprite(vein),
        target = ore,
        surface = surface,
        x_scale = 0.5,
        y_scale = 0.5,
        render_layer = "higher-object-under"
      })
    end
  end
end

-- The chunks of a surface with any dug-out ground in them, by "x,y" chunk
-- position (runtime/pollution.lua keeps pollution in them).
function tunnel.dug_chunks(surface)
  storage.ttc = storage.ttc or {}
  storage.ttc.dug_chunks = storage.ttc.dug_chunks or {}
  local all = storage.ttc.dug_chunks
  all[surface.index] = all[surface.index] or {}
  return all[surface.index]
end

local function mark_dug(surface, tiles)
  local dug = tunnel.dug_chunks(surface)
  for _, tile in ipairs(tiles) do
    local x, y = math.floor(tile.position.x / 32), math.floor(tile.position.y / 32)
    local key = x .. "," .. y
    if not dug[key] then
      dug[key] = {x = x, y = y}
    end
  end
end

-- Finds the dug chunks of a surface from its tiles (saves from before they
-- were kept).
function tunnel.scan_dug_chunks(surface)
  local dug = tunnel.dug_chunks(surface)
  for chunk in surface.get_chunks() do
    local key = chunk.x .. "," .. chunk.y
    if not dug[key] and surface.is_chunk_generated(chunk)
      and surface.count_tiles_filtered({area = chunk.area, name = tunnel.void_tile, invert = true, limit = 1}) > 0 then
      dug[key] = {x = chunk.x, y = chunk.y}
    end
  end
end

-- Turns the void tiles among positions into tile_name and rebuilds the rock
-- walls around them. Already open tiles are left as they are.
function tunnel.open(surface, positions, tile_name)
  local opened = {}
  for _, position in ipairs(positions) do
    local center = tile_center(position)
    tunnel.ensure_generated(surface, center)
    if tunnel.is_void(surface, center) then
      opened[#opened + 1] = {name = tile_name, position = center}
    end
  end
  surface.set_tiles(opened, true, false, true, false)
  mark_dug(surface, opened)

  local rebuilt = {}
  for _, tile in ipairs(opened) do
    for dx = -1, 1 do
      for dy = -1, 1 do
        local center = {x = tile.position.x + dx, y = tile.position.y + dy}
        local key = center.x .. ":" .. center.y
        if not rebuilt[key] then
          rebuilt[key] = true
          tunnel.ensure_generated(surface, center)
          rebuild_walls(surface, center)
        end
      end
    end
  end
end

-- Shows the ore of the vein the rock tile at position belongs to.
function tunnel.reveal(surface, position)
  local center = tile_center(position)
  tunnel.ensure_generated(surface, center)
  revealed_tiles(surface)[tile_key(center)] = true
  rebuild_walls(surface, center)
end

function tunnel.open_area(surface, left_top, right_bottom, tile_name)
  local positions = {}
  for x = left_top.x, right_bottom.x do
    for y = left_top.y, right_bottom.y do
      positions[#positions + 1] = {x = x, y = y}
    end
  end
  tunnel.open(surface, positions, tile_name)
end

-- Rebuilds every rock wall on a surface, e.g. after the walls' prototypes
-- changed: around every open tile.
function tunnel.rebuild_all(surface)
  local rebuilt = {}
  for _, tile in pairs(surface.find_tiles_filtered({name = tunnel.void_tile, invert = true})) do
    for dx = -1, 1 do
      for dy = -1, 1 do
        local center = {x = tile.position.x + dx + 0.5, y = tile.position.y + dy + 0.5}
        local key = center.x .. ":" .. center.y
        if not rebuilt[key] then
          rebuilt[key] = true
          rebuild_walls(surface, center)
        end
      end
    end
  end
end

tunnel.wall_names = {wall_config.wall_name}

local is_rock_name = {}
for _, name in ipairs(rock_names) do
  is_rock_name[name] = true
end

-- Whether an entity is part of the rock's look (a rock wall or vein ore).
function tunnel.is_wall(entity)
  return is_rock_name[entity.name] == true
end

return tunnel
