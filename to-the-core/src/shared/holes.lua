-- Holes through a floor (SILO.md): a tile that opens onto the floor below.
-- Shared by the data and control stages.
local holes = {
  -- Walkable (characters collide only on `player` and `train`), so anyone
  -- stepping on it falls through; buildings, belts and paths can't go on it,
  -- items on the ground can (and fall).
  tile = "ttc-hole",
  -- What a hole is under stairs: solid to stand on, still a hole for the
  -- air (runtime/stairs.lua).
  stairwell = "ttc-stairwell",
  -- The only tile that goes over a hole; mined, the hole is open again.
  scaffolding = "ttc-scaffolding",
  -- Damage a floor fallen (physical), for characters and units alike.
  fall_damage = 80,
  -- Biters and other units take at most this share of their health, so a
  -- small biter survives a fall.
  unit_fall_cap = 0.5,
  -- Pollution each hole tile passes a second between its chunk and the same
  -- chunk below (both ways), and the most a chunk's holes pass together.
  vent_share = 0.001,
  vent_cap = 0.5
}

return holes
