-- Air handling constants shared by the data and control stages
-- (prototypes/air_vent.lua, runtime/pollution.lua).
return {
  -- Polluted air is bulky: an air exchanger makes this much of it for each
  -- unit of pollution it takes out of its chunk, and a discharge point lets
  -- out a unit of pollution for this much. So it's no easy thing to store.
  polluted_per_pollution = 20,
  -- Fluid box volume of an air machine, in units of surface air (one a unit
  -- of pollution); boxes holding polluted air are this times the above.
  box_volume = 1000
}
