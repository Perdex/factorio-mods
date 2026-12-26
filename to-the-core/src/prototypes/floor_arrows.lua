-- Arrows in an icon's corner for pieces linking floors: down, up, or both
-- for those that go both ways (the floor pipe, a belt tier's item, the power
-- connector, stairs).
local floor_arrows = {}

local function arrow(way, shift)
  return {icon = "__base__/graphics/icons/arrows/" .. way .. "-arrow.png", icon_size = 64, scale = 0.25, shift = shift}
end

-- `way`: "up", "down" or "both".
function floor_arrows.icons(icon, way)
  if way == "both" then
    return {{icon = icon, icon_size = 64}, arrow("up", {-11, -8}), arrow("down", {-4, -8})}
  end
  return {{icon = icon, icon_size = 64}, arrow(way, {-8, -8})}
end

return floor_arrows
