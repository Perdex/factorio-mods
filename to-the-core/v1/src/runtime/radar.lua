-- Resource radars (shared/radar.lua): used on its own floor, a radar finds the
-- nearest vein nobody has found yet, other than plain stone, shows its ore on
-- the tile of it nearest to the user and says which way that is. Anywhere
-- else it does nothing and is handed back.
local layers = require("runtime.layers")
local radar_config = require("shared.radar")
local tunnel = require("runtime.tunnel")
local veins = require("runtime.veins")
local wall_config = require("shared.tunnel")

local radar = {}

-- Veins a radar has pointed at, by vein key (runtime/veins.lua).
local function pointed_at()
  storage.ttc.radar_veins = storage.ttc.radar_veins or {}
  return storage.ttc.radar_veins
end

local function wanted(vein)
  return vein.name ~= "stone"
end

-- The rock and open tiles that belong to a vein, within its bounding box
-- (a vein's ragged edge reaches 1.2 times its radius).
local function vein_tiles(surface, candidate)
  local reach = math.ceil(candidate.radius * 1.2) + 1
  local x0, y0 = math.floor(candidate.center.x), math.floor(candidate.center.y)
  local tiles = {}
  for x = x0 - reach, x0 + reach do
    for y = y0 - reach, y0 + reach do
      local position = {x = x + 0.5, y = y + 0.5}
      local _, key = veins.at(surface, position)
      if key == candidate.key then
        tiles[#tiles + 1] = position
      end
    end
  end
  return tiles
end

-- Whether a tunnel has already reached the vein: some of it is dug out, or
-- its ore shows in a wall.
local function found(surface, candidate, tiles)
  local ore = wall_config.vein_name(candidate.vein.name)
  for _, position in ipairs(tiles) do
    if tunnel.is_open(surface, position) or tunnel.is_revealed(surface, position)
      or surface.count_entities_filtered({name = ore, position = position}) > 0 then
      return true
    end
  end
  return false
end

-- One of eight compass directions from one position to another (north is
-- up, towards negative y).
function radar.direction(from, to)
  local angle = math.deg(math.atan2(to.x - from.x, from.y - to.y)) % 360
  return radar_config.directions[math.floor((angle + 22.5) / 45) % 8 + 1]
end

-- Finds and reveals the nearest vein not yet found from position, for a
-- radar made for `floor` (any floor if nil). Returns the revealed tile, the
-- vein config and the direction; or nil and why not.
function radar.locate(surface, position, floor)
  local layer, index = layers.of_surface(surface)
  if not layer then
    return nil, "radar-above-ground"
  end
  if floor and index ~= floor then
    return nil, "radar-wrong-floor"
  end
  local seen = pointed_at()
  for _, candidate in ipairs(veins.nearby(surface, position, radar_config.range, wanted)) do
    if not seen[candidate.key] then
      local tiles = vein_tiles(surface, candidate)
      if #tiles > 0 and not found(surface, candidate, tiles) then
        seen[candidate.key] = true
        local nearest, best
        for _, tile in ipairs(tiles) do
          local distance = (tile.x - position.x) ^ 2 + (tile.y - position.y) ^ 2
          if not best or distance < best then
            nearest, best = tile, distance
          end
        end
        tunnel.reveal(surface, nearest)
        return nearest, candidate.vein, radar.direction(position, nearest)
      end
    end
  end
  return nil, "radar-nothing-found"
end

-- The capsule is used up as it's used; a radar that found nothing is given
-- back.
function radar.on_player_used_capsule(event)
  local floor = radar_config.floor_of_item[event.item.name]
  if not floor then
    return
  end
  local player = game.get_player(event.player_index)
  if not player then
    return
  end
  local tile, vein, direction = radar.locate(player.surface, player.position, floor)
  if tile then
    player.print({"ttc.radar-points", {"ttc.direction-" .. direction}})
    return
  end
  player.print({"ttc." .. vein, tostring(floor)})
  player.insert({name = event.item.name, count = 1, quality = event.quality})
end

return radar
