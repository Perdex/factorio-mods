-- The laser ranger (prototypes/laser_ranger.lua, runtime/laser_ranger.lua): a
-- 1x1 building that looks the way it's turned and puts the distance to the
-- nearest thing standing on the ground that way (a building, a tree, a rock,
-- a character, a vehicle: never a tile) on the circuit network.
return {
  name = "ttc-laser-ranger",
  -- The distance, in tiles: 1 for something right beside it. Nothing
  -- within `range`: no signal.
  signal = {type = "virtual", name = "signal-R"},
  range = 64
}
