require("prototypes.base")
require("prototypes.pusher")
require("prototypes.rotator")
require("prototypes.mobile_floor")
require("prototypes.builder")
require("prototypes.laser_ranger")
require("prototypes.technologies")

-- Pushers flip (F, G), like almost everything in the base game; 1x1 with no
-- pipes, so to no effect, rather than refusing. The rotator has no
-- direction, so, like a stone furnace, nothing to flip.
for _, name in ipairs({"ttc-burner-pusher", "ttc-electric-pusher"}) do
  local prototype = data.raw["assembling-machine"][name]
  if prototype then
    prototype.use_mirroring = true
  end
end
