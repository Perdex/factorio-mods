-- Technologies, for games with science: mobile floor, the burner pusher and
-- builder and deconstructor inserters (electric) with automation and
-- electronics; the electric pusher, the rotator and
-- the laser ranger with electronics. Overhauls may replace them with their own unlocks.
local graphics = "__mobile-platforms__/graphics/"

data:extend({
  {
    type = "technology",
    name = "mobile-platforms",
    icon = graphics .. "icons/burner-pusher.png",
    icon_size = 64,
    prerequisites = {"automation", "electronics"},
    effects = {
      {type = "unlock-recipe", recipe = "ttc-mobile-floor"},
      {type = "unlock-recipe", recipe = "ttc-burner-pusher"},
      {type = "unlock-recipe", recipe = "ttc-builder-inserter"},
      {type = "unlock-recipe", recipe = "ttc-deconstructor-inserter"}
    },
    unit = {count = 50, ingredients = {{"automation-science-pack", 1}}, time = 10}
  },
  {
    type = "technology",
    name = "mobile-platforms-2",
    icon = graphics .. "icons/rotator.png",
    icon_size = 64,
    prerequisites = {"mobile-platforms", "electronics", "logistic-science-pack"},
    effects = {
      {type = "unlock-recipe", recipe = "ttc-electric-pusher"},
      {type = "unlock-recipe", recipe = "ttc-rotator"},
      {type = "unlock-recipe", recipe = "ttc-laser-ranger"}
    },
    unit = {count = 100, ingredients = {{"automation-science-pack", 1}, {"logistic-science-pack", 1}}, time = 15}
  }
})
