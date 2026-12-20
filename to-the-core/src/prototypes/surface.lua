-- The surface is radioactive (shared/radiation.lua): a surface property that
-- only the surface has, the damage type it deals, the starting radiation
-- shielding, and armors' shielding in their descriptions. Runs in
-- data-final-fixes, once every armor is known.
local radiation = require("shared.radiation")

data:extend({
  {
    type = "surface-property",
    name = radiation.property,
    default_value = 0
  },
  {
    type = "damage-type",
    name = radiation.damage_type
  }
})

local nauvis = data.raw.planet and data.raw.planet["nauvis"]
if nauvis then
  nauvis.surface_properties = nauvis.surface_properties or {}
  nauvis.surface_properties[radiation.property] = 1
end

-- What can be built on the surface is checked by the script
-- (runtime/radiation.lua): surface conditions would need space travel on.

-- The suit the crash left the player in: it keeps most of the radiation off,
-- for a while.
local light = data.raw.armor["light-armor"]
local shielding = table.deepcopy(light)
shielding.name = radiation.starting_armor
shielding.icon = nil
shielding.icons = {{icon = light.icon, icon_size = light.icon_size or 64, tint = {r = 0.75, g = 1, b = 0.55}}}
shielding.resistances = {}
shielding.order = "a[light-armor]-0[radiation-shielding]"
data:extend({shielding})

-- Each armor's shielding, in its description.
for name, share in pairs(radiation.shielding) do
  local armor = data.raw.armor[name]
  if armor then
    armor.localised_description = {"",
      armor.localised_description or {"?", {"item-description." .. name}, ""},
      "\n",{"ttc.radiation-shielding", tostring(math.floor(share * 100 + 0.5)), tostring(radiation.lasts / 60)}}
  end
end
