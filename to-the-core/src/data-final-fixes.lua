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
-- Most buildings off the surface: once every entity is known.
require("prototypes.surface")
-- Last: turns the milestone technologies into ones to select.
require("prototypes.milestones")
