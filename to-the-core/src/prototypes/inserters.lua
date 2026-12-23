-- Inserter speeds. Loaded last, once the builder inserter (Mobile
-- Platforms' copy of the burner inserter) is there.
local function speed_up(name, factor)
  local inserter = data.raw.inserter[name]
  inserter.rotation_speed = inserter.rotation_speed * factor
  inserter.extension_speed = inserter.extension_speed * factor
end

-- The mechanical inserter (the burner one without fuel, prototypes/items.lua)
-- is slower, so electricity is worth it; the electric one quicker.
speed_up("burner-inserter", 0.85)
speed_up("inserter", 1.2)

-- Builder and deconstructor inserters are electric (Mobile Platforms makes
-- them from one): as fast as electric ones here too.
for _, name in ipairs({"ttc-builder-inserter", "ttc-deconstructor-inserter"}) do
  local inserter = data.raw.inserter[name]
  if inserter then
    inserter.rotation_speed = data.raw.inserter["inserter"].rotation_speed
    inserter.extension_speed = data.raw.inserter["inserter"].extension_speed
  end
end
