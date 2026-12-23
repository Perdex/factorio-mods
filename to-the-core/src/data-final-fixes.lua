require("prototypes.progression")
require("prototypes.undergrounds")
require("prototypes.power")
require("prototypes.void_edges")
-- Underground absorbs no pollution (prototypes/underground.lua): the rock,
-- and mobile floor wherever it goes.
for _, name in ipairs({"out-of-map", "ttc-mobile-floor"}) do
  if data.raw.tile[name] then
    data.raw.tile[name].absorptions_per_second = {pollution = 0}
  end
end
-- Flippable (F, G), like almost everything in the base game: what has pipe
-- connections swaps their sides; bores flip to no effect (their loaders are
-- placed by direction alone) rather than refusing. Grinders and the winnower
-- have no direction, so, like a stone furnace, nothing to flip.
for type_name, names in pairs({
  ["assembling-machine"] = {"ttc-air-pump", "ttc-air-exchanger", "ttc-oil-separator"},
  furnace = {"ttc-core-drill", "ttc-mk1-bore", "ttc-mk2-bore", "ttc-mk3-bore"}
}) do
  for _, name in ipairs(names) do
    local prototype = data.raw[type_name][name]
    if prototype then
      prototype.use_mirroring = true
    end
  end
end
-- Most buildings off the surface: once every entity is known.
require("prototypes.surface")
-- Last: turns the milestone technologies into ones to select.
require("prototypes.milestones")
