-- Pollution underground stays in the dug-out chunks. The game spreads it
-- into the rock around them like anywhere else, where nothing would ever
-- absorb it; so every second whatever got into a rock chunk next to dug
-- ground goes back into the dug chunks beside it. Pollution moves only a
-- chunk at a time, about once a second, so it never gets further.
local layers = require("runtime.layers")
local tunnel = require("runtime.tunnel")

local pollution = {}

-- About a second: not 60, which research uses (one handler per interval).
pollution.interval = 61

local function center(x, y)
  return {x = x * 32 + 16, y = y * 32 + 16}
end

local neighbours = {}
for dx = -1, 1 do
  for dy = -1, 1 do
    if dx ~= 0 or dy ~= 0 then
      neighbours[#neighbours + 1] = {dx, dy}
    end
  end
end

-- Adds amount to the dug chunks among (x, y)'s neighbours, shared out; or to
-- `fallback` (a dug chunk) if none is.
local function give_back(surface, dug, x, y, amount, fallback)
  local targets = {}
  for _, offset in ipairs(neighbours) do
    local key = (x + offset[1]) .. "," .. (y + offset[2])
    if dug[key] then
      targets[#targets + 1] = dug[key]
    end
  end
  if #targets == 0 then
    targets = {fallback}
  end
  local share = amount / #targets
  for _, chunk in ipairs(targets) do
    local position = center(chunk.x, chunk.y)
    surface.set_pollution(position, surface.get_pollution(position) + share)
  end
end

local function contain(surface)
  local dug = tunnel.dug_chunks(surface)
  for _, chunk in pairs(dug) do
    for _, offset in ipairs(neighbours) do
      local x, y = chunk.x + offset[1], chunk.y + offset[2]
      if not dug[x .. "," .. y] then
        local position = center(x, y)
        local amount = surface.get_pollution(position)
        if amount > 0 then
          surface.set_pollution(position, 0)
          give_back(surface, dug, x, y, amount, chunk)
        end
      end
    end
  end
end

-- Ground can be opened by other means than digging (other mods, scenarios):
-- the dug chunks are looked for again now and then.
local rescan_every = 30

function pollution.tick()
  storage.ttc.pollution_ticks = (storage.ttc.pollution_ticks or 0) + 1
  local rescan = storage.ttc.pollution_ticks % rescan_every == 0
  for _, surface in pairs(game.surfaces) do
    if layers.of_surface(surface) then
      if rescan then
        tunnel.scan_dug_chunks(surface)
      end
      contain(surface)
    end
  end
end

-- Saves from before: find the dug chunks, and bring back what had spread
-- into the rock further out to the nearest of them.
function pollution.initialize()
  storage.ttc.pollution_contained = storage.ttc.pollution_contained or {}
  for _, surface in pairs(game.surfaces) do
    if layers.of_surface(surface) and not storage.ttc.pollution_contained[surface.index] then
      storage.ttc.pollution_contained[surface.index] = true
      tunnel.scan_dug_chunks(surface)
      local dug = tunnel.dug_chunks(surface)
      if next(dug) then
        for chunk in surface.get_chunks() do
          local position = center(chunk.x, chunk.y)
          local amount = not dug[chunk.x .. "," .. chunk.y] and surface.get_pollution(position) or 0
          if amount > 0 then
            local nearest, best
            for _, candidate in pairs(dug) do
              local distance = (candidate.x - chunk.x) ^ 2 + (candidate.y - chunk.y) ^ 2
              if not best or distance < best then
                nearest, best = candidate, distance
              end
            end
            surface.set_pollution(position, 0)
            local target = center(nearest.x, nearest.y)
            surface.set_pollution(target, surface.get_pollution(target) + amount)
          end
        end
      end
    end
  end
end

return pollution
