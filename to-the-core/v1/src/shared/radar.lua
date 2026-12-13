-- Resource radar constants shared by the data and control stages
-- (runtime/radar.lua).
return {
  item = "ttc-resource-radar",
  -- How far from the user, in tiles, a vein's centre can be to be found.
  range = 500,
  -- Compass directions clockwise from north, as the radar reports them
  -- ("ttc.direction-<name>").
  directions = {"north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"}
}
