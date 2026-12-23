-- The rocket silo through the floors (SILO.md). Shared by the data and
-- control stages.
local silo = {
  -- The survey stake marks the shaft's middle tile on the surface.
  stake = "ttc-silo-stake",
  -- The shaft, the same spot on every story, and the ring around it that has
  -- to be dug out but stays buildable.
  shaft_size = 9,
  apron = 2,
  -- The deepest story: it keeps its floor.
  bottom_floor = 6
}

silo.cleared_size = silo.shaft_size + 2 * silo.apron

-- Tiles of a square `size` across around the tile at `position`, as
-- left_top / right_bottom tile coordinates (inclusive).
function silo.square(position, size)
  local half = (size - 1) / 2
  local x, y = math.floor(position.x), math.floor(position.y)
  return {x = x - half, y = y - half}, {x = x + half, y = y + half}
end

return silo
