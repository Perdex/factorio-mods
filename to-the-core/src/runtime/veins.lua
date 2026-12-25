-- Ore veins hidden in the rock of each floor (`veins` in shared/layers.lua).
-- Where they are follows from the map seed alone, so nothing is stored: the
-- floor is split into square cells, each of which may hold one roughly round
-- vein with a ragged edge.
local layer_configs = require("shared.layers")

local index_by_surface_name = {}
for index, layer in ipairs(layer_configs) do
  index_by_surface_name[layer.surface_name] = index
end

local veins = {}

local modulus = 2147483647

-- A deterministic number in [0, 1) for three integers.
local function hash(a, b, c)
  local h = (a * 73856093 + b * 19349663 + c * 83492791) % modulus
  h = (h * 48271) % modulus
  h = (h * 48271) % modulus
  return h / modulus
end
veins.hash = hash

-- Derived from the map seed, so every Lua state (and every player) computes
-- the same value; cached because reading map settings copies them.
local cached_seed

local function seed()
  cached_seed = cached_seed or game.surfaces.nauvis.map_gen_settings.seed % 1000003
  return cached_seed
end

-- Always on in play; the remote set_veins (runtime/init.lua) turns them off
-- for tests and scenarios.
local function enabled()
  return not storage.veins_off
end

local function salt_of(index, vein_index)
  return seed() + index * 1009 + vein_index * 7919
end

-- The centre and radius of the vein in cell (cx, cy), if the cell holds one.
local function cell_vein(vein, salt, cx, cy)
  if hash(cx, cy, salt) >= vein.chance then
    return nil
  end
  local center_x = (cx + hash(cx, cy, salt + 1)) * vein.cell
  local center_y = (cy + hash(cx, cy, salt + 2)) * vein.cell
  local radius = vein.radius[1] + (vein.radius[2] - vein.radius[1]) * hash(cx, cy, salt + 3)
  return center_x, center_y, radius
end

local function vein_key(index, vein_index, cx, cy)
  return index .. ":" .. vein_index .. ":" .. cx .. ":" .. cy
end

-- Tiles kept plain rock whatever the seed says, by surface index and "x,y":
-- the first ring of wall round a core drill's landing, so a new floor doesn't
-- show its veins the moment the drill breaks in (those behind still can).
local function plain_tiles(surface_index)
  storage.ttc.plain_rock = storage.ttc.plain_rock or {}
  storage.ttc.plain_rock[surface_index] = storage.ttc.plain_rock[surface_index] or {}
  return storage.ttc.plain_rock[surface_index]
end

function veins.make_plain(surface, positions)
  local plain = plain_tiles(surface.index)
  for _, position in ipairs(positions) do
    plain[math.floor(position.x) .. "," .. math.floor(position.y)] = true
  end
end

-- The vein (its config) the rock at `position` belongs to, if any, a key
-- naming that one vein, and its centre and radius.
function veins.at(surface, position)
  local index = index_by_surface_name[surface.name]
  local list = index and layer_configs[index].veins
  if not list or not enabled() then
    return nil
  end
  local x, y = math.floor(position.x), math.floor(position.y)
  local plain = storage.ttc and storage.ttc.plain_rock and storage.ttc.plain_rock[surface.index]
  if plain and plain[x .. "," .. y] then
    return nil
  end
  for vein_index, vein in ipairs(list) do
    local salt = salt_of(index, vein_index)
    local home_x, home_y = math.floor(x / vein.cell), math.floor(y / vein.cell)
    -- Radii stay below a cell, so only the neighbouring cells can reach here.
    for cx = home_x - 1, home_x + 1 do
      for cy = home_y - 1, home_y + 1 do
        local center_x, center_y, radius = cell_vein(vein, salt, cx, cy)
        if center_x then
          local edge = radius * (0.8 + 0.4 * hash(x, y, salt + 4))
          local dx, dy = x + 0.5 - center_x, y + 0.5 - center_y
          if dx * dx + dy * dy <= edge * edge then
            return vein, vein_key(index, vein_index, cx, cy), {x = center_x, y = center_y}, radius
          end
        end
      end
    end
  end
end

-- Every vein on the surface whose centre lies within `range` tiles of
-- `position`, nearest edge first: {vein, key, center, radius, distance}, the
-- distance to its edge (0 when standing in it). `wanted(vein)` filters them.
function veins.nearby(surface, position, range, wanted)
  local index = index_by_surface_name[surface.name]
  local list = index and layer_configs[index].veins
  local found = {}
  if not list or not enabled() then
    return found
  end
  for vein_index, vein in ipairs(list) do
    if wanted(vein) then
      local salt = salt_of(index, vein_index)
      local cell = vein.cell
      for cx = math.floor((position.x - range) / cell), math.floor((position.x + range) / cell) do
        for cy = math.floor((position.y - range) / cell), math.floor((position.y + range) / cell) do
          local center_x, center_y, radius = cell_vein(vein, salt, cx, cy)
          if center_x then
            local distance = math.sqrt((center_x - position.x) ^ 2 + (center_y - position.y) ^ 2)
            if distance <= range then
              found[#found + 1] = {
                vein = vein,
                key = vein_key(index, vein_index, cx, cy),
                center = {x = center_x, y = center_y},
                radius = radius,
                distance = math.max(0, distance - radius)
              }
            end
          end
        end
      end
    end
  end
  table.sort(found, function(a, b) return a.distance < b.distance end)
  return found
end

-- The tile centres that belong to one vein (its key, centre and radius, as
-- veins.at or veins.nearby give them), rock or open, within its bounding box:
-- a vein's ragged edge reaches 1.2 times its radius.
function veins.tiles(surface, key, center, radius)
  local reach = math.ceil(radius * 1.2) + 1
  local x0, y0 = math.floor(center.x), math.floor(center.y)
  local tiles = {}
  for x = x0 - reach, x0 + reach do
    for y = y0 - reach, y0 + reach do
      local position = {x = x + 0.5, y = y + 0.5}
      local _, tile_key = veins.at(surface, position)
      if tile_key == key then
        tiles[#tiles + 1] = position
      end
    end
  end
  return tiles
end

-- The sprite of what a vein holds: its ore, or its own icon.
function veins.sprite(vein)
  if vein.icon then
    return vein.icon
  end
  if prototypes.item[vein.name] then
    return "item/" .. vein.name
  end
  return "fluid/" .. vein.name
end

return veins
