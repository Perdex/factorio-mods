-- Inserter speeds. Loaded last, so the builder inserter (prototypes/builder.lua,
-- a copy of the mechanical one) keeps its speed.
local function speed_up(name, factor)
  local inserter = data.raw.inserter[name]
  inserter.rotation_speed = inserter.rotation_speed * factor
  inserter.extension_speed = inserter.extension_speed * factor
end

-- The mechanical inserter (the burner one without fuel, prototypes/items.lua)
-- is slower, so electricity is worth it; the electric one quicker.
speed_up("burner-inserter", 0.85)
speed_up("inserter", 1.2)
