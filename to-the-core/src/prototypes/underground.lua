-- Underground absorbs no pollution: each floor's tunnel ground is a copy of
-- a base game tile (`tunnel_look` in shared/layers.lua) that takes none in,
-- and the rock (the out-of-map tile, elsewhere only past a finite map's
-- edge) none either. Nor does mobile floor (Mobile Platforms), whichever
-- floor it's on. So pollution down here only leaves through air vents.
local layers = require("shared.layers")

for _, layer in ipairs(layers) do
  local look = data.raw.tile[layer.tunnel_look]
  local ground = table.deepcopy(look)
  ground.name = layer.tunnel_tile
  ground.localised_name = {"tile-name." .. (layer.tunnel_name or layer.tunnel_look)}
  ground.absorptions_per_second = {pollution = 0}
  ground.autoplace = nil
  ground.minable = nil
  data:extend({ground})
end

-- (The rock and mobile floor are set to absorb nothing in data-final-fixes:
-- left empty, a tile gets the default.)
