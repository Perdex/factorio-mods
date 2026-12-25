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
  -- A 3x3 cushion built on the floor below a hole: whatever lands on it
  -- takes no fall damage (prototypes/landing_pad.lua).
  landing_pad = "ttc-landing-pad",
  -- Pollution each hole tile passes a second between its chunk and the same
  -- chunk below (both ways), and the most a chunk's holes pass together.
  vent_share = 0.001,
  vent_cap = 0.5,
  -- Stranded (runtime/stranded.lua): a character fallen where no stairs up
  -- can be walked to starts taking `stranded_damage` a second (a damage type
  -- of its own, which no armour resists) `stranded_delay` ticks after
  -- landing; it can't get out, so it dies and respawns. Searching for stairs
  -- gives up after `stranded_search` tiles: that much floor isn't a pit.
  stranded_damage = 10,
  stranded_delay = 600,
  stranded_search = 20000,
  stranded_recheck = 300,
  damage_type = "ttc-desperation"
}

return holes
