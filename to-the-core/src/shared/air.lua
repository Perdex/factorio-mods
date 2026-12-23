-- Air handling constants shared by the data and control stages
-- (prototypes/air_vent.lua, runtime/pollution.lua).
--
-- One fluid, compressed air, whose temperature is the pollution where it was
-- drawn: air pumped from a surface chunk at 40 pollution is 40 °C. A chunk
-- holds `chunk_air` units of it, so a unit at T °C carries T / chunk_air
-- pollution, and that is what moves wherever the air goes: an air pump takes
-- it out of its surface chunk, an air exchanger swaps a chunk's air for the
-- air piped in (taking out the difference), a discharge point lets it out.
-- Pipes and tanks mix air by amount, which keeps the total exact.
return {
  fluid = "ttc-compressed-air",
  -- A chunk's air, compressed.
  chunk_air = 10000,
  -- What an air pump draws, and an air exchanger swaps, a second: 2% of a
  -- chunk's air.
  flow = 200,
  -- The dirtiest air there is: a chunk any more polluted gives air this hot.
  max_temperature = 500,
  -- Fluid boxes: the machines', and a discharge point's, which lets out all
  -- it holds each second.
  box_volume = 1000,
  discharge_volume = 2000,
  -- Poison and slowdown capsules want air at least this dirty.
  capsule_temperature = 100
}
