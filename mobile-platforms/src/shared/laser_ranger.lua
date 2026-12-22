-- The laser ranger (prototypes/laser_ranger.lua, runtime/laser_ranger.lua): a
-- 1x1 building that looks the way it's turned and puts the distance to the
-- nearest solid ground that way (a tile a character can't walk on: rock,
-- water, the edge of the map) on the circuit network.
return {
  name = "ttc-laser-ranger",
  -- The distance, in tiles: 1 for solid ground right beside it. Nothing
  -- within `range`: no signal.
  signal = {type = "virtual", name = "signal-R"},
  range = 64
}
