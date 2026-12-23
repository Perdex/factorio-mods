-- Resource radar constants shared by the data and control stages
-- (runtime/radar.lua). One radar for each floor, working only there; the
-- floor 1 one keeps the original name, as the crashed ship carries one.
-- Floor 4 has no veins, so no radar.
local radars = {
  {floor = 1, item = "ttc-resource-radar"},
  {floor = 2, item = "ttc-resource-radar-2"},
  {floor = 3, item = "ttc-resource-radar-3"},
  {floor = 5, item = "ttc-resource-radar-5"},
  {floor = 6, item = "ttc-resource-radar-6"}
}

local floor_of_item = {}
for _, radar in ipairs(radars) do
  floor_of_item[radar.item] = radar.floor
end

return {
  radars = radars,
  -- Item name -> the floor it works on.
  floor_of_item = floor_of_item,
  -- How far from the user, in tiles, a vein's centre can be to be found.
  range = 500,
  -- Compass directions clockwise from north, as the radar reports them
  -- ("ttc.direction-<name>").
  directions = {"north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"}
}
