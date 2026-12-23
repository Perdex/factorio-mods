-- The deep floors' special veins (shared/layers.lua), opened all at once by
-- the first tile a bore breaks into them (runtime/bore.lua):
--   - a cavern is hollow: the whole of it opens, and biter nests and worms
--     wake in it, of the floor's evolution;
--   - a magma pocket fills with magma, which nothing crosses; a magma tap
--     built on it gives heat (prototypes/magma.lua);
-- and gas fissures (a vein's `resource`), which seep pollution until a gas
-- extractor caps them. Also each floor's starting evolution.
local tunnel = require("runtime.tunnel")
local veins = require("runtime.veins")

local deep = {
  magma_tile = "ttc-magma",
  fissure = "ttc-gas-fissure",
  extractor = "ttc-gas-extractor",
  -- Pollution an uncapped fissure lets out, a second.
  fissure_pollution = 2,
  interval = 59,
  -- Nests and worms in a cavern: one for every so many of its tiles, kept
  -- `clearance` tiles from where it was broken into.
  tiles_per_spawner = 70,
  tiles_per_worm = 45,
  clearance = 6
}

local function data()
  storage.ttc.deep = storage.ttc.deep or {opened = {}, fissures = {}}
  return storage.ttc.deep
end

-- Whether the vein needs deep.breach rather than plain digging.
function deep.is_special(vein)
  return vein ~= nil and (vein.cavern or vein.magma) == true
end

-- The enemies' evolution on a floor, raised to the floor's own when it is
-- lower (a new floor, or one from before floors had one).
function deep.set_evolution(surface, layer)
  if layer.evolution then
    local enemy = game.forces.enemy
    if enemy.get_evolution_factor(surface) < layer.evolution then
      enemy.set_evolution_factor(layer.evolution, surface)
    end
  end
end

-- The worm a cavern grows at an evolution.
local function worm_name(evolution)
  if evolution >= 0.9 then
    return "behemoth-worm-turret"
  elseif evolution >= 0.6 then
    return "big-worm-turret"
  elseif evolution >= 0.3 then
    return "medium-worm-turret"
  end
  return "small-worm-turret"
end

local function spawn(surface, name, tiles, from)
  for _ = 1, 8 do
    local tile = tiles[math.random(#tiles)]
    if (tile.x - from.x) ^ 2 + (tile.y - from.y) ^ 2 >= deep.clearance ^ 2 then
      local position = surface.find_non_colliding_position(name, tile, 3, 0.5)
      if position then
        return surface.create_entity({name = name, position = position, force = "enemy"})
      end
    end
  end
end

local function open_cavern(surface, layer, tiles, from)
  tunnel.open(surface, tiles, layer.tunnel_tile)
  local evolution = game.forces.enemy.get_evolution_factor(surface)
  for index = 1, math.max(1, math.floor(#tiles / deep.tiles_per_spawner)) do
    spawn(surface, index % 2 == 1 and "biter-spawner" or "spitter-spawner", tiles, from)
  end
  local worm = worm_name(evolution)
  for _ = 1, math.floor(#tiles / deep.tiles_per_worm) do
    spawn(surface, worm, tiles, from)
  end
  surface.print({"ttc.cavern-breached"})
end

local function fill_magma(surface, tiles)
  tunnel.open(surface, tiles, deep.magma_tile)
  -- Magma glows in the dark of the floor.
  for _, tile in ipairs(tiles) do
    if math.floor(tile.x) % 3 == 0 and math.floor(tile.y) % 3 == 0 then
      rendering.draw_light({
        sprite = "utility/light_medium",
        surface = surface,
        target = tile,
        color = {r = 1, g = 0.45, b = 0.15},
        scale = 1.5,
        intensity = 0.7
      })
    end
  end
end

-- A bore broke into a special vein at `position`: opens all of it, once.
function deep.breach(surface, layer, vein, key, center, radius, position)
  local opened = data().opened
  if opened[key] then
    return
  end
  opened[key] = true
  local tiles = veins.tiles(surface, key, center, radius)
  if vein.cavern then
    open_cavern(surface, layer, tiles, position)
  elseif vein.magma then
    fill_magma(surface, tiles)
  end
end

-- A gas fissure left by a bore (runtime/bore.lua).
function deep.add_fissure(entity)
  if entity and entity.valid and entity.name == deep.fissure then
    local position = entity.position
    data().fissures[entity.surface.index .. ":" .. position.x .. "," .. position.y] = entity
  end
end

local function capped(fissure)
  local position = fissure.position
  return fissure.surface.count_entities_filtered({
    name = deep.extractor,
    area = {{position.x - 0.1, position.y - 0.1}, {position.x + 0.1, position.y + 0.1}},
    limit = 1
  }) > 0
end

-- Uncapped fissures seep pollution.
function deep.tick()
  local fissures = storage.ttc and storage.ttc.deep and storage.ttc.deep.fissures
  if not fissures then
    return
  end
  local amount = deep.fissure_pollution * deep.interval / 60
  for key, fissure in pairs(fissures) do
    if not fissure.valid then
      fissures[key] = nil
    elseif not capped(fissure) then
      fissure.surface.pollute(fissure.position, amount, deep.fissure)
    end
  end
end

return deep
