-- Mobile Platforms' constants, shared by the data and control stages. The
-- buildings keep the ttc- names they had in To the Core, where they began.
-- Pushers: what moves buildings and platforms, one tile a push. A pusher on mobile floor pushes the whole connected
-- platform; otherwise itself and any entity in front (runtime/pusher.lua).
return {
  -- The item row everything here sorts into.
  subgroup = "mobile-platforms",
  -- The mod-data prototype other mods add to (prototypes/base.lua).
  mod_data = "mobile-platforms",
  -- A hidden constant combinator that puts a pusher's moved pulse on its
  -- circuit network (runtime/signals.lua).
  signal_entity = "ttc-platform-signals",
  recipe_category = "ttc-pushing",
  floor_tile = "ttc-mobile-floor",
  push_item = "ttc-push",
  builder = "ttc-builder-inserter",
  builder_chest = "ttc-builder-chest",
  -- The deconstructor inserter takes apart the building at its pickup spot
  -- (runtime/deconstructor.lua). Its pickup target is a hidden empty chest on
  -- that spot, and it's filtered to the hidden item that never exists, so it
  -- never grabs anything on its own.
  deconstructor = "ttc-deconstructor-inserter",
  deconstructor_nothing = "ttc-deconstructor-nothing",
  deconstructor_chest = "ttc-deconstructor-chest",
  moved_signal = {type = "virtual", name = "signal-check"},
  -- The rotator turns the platform under it a quarter turn per craft of its
  -- fixed recipe (runtime/rotator.lua): when asked by its panel's buttons or
  -- by these signals on its wires.
  rotator = {
    name = "ttc-rotator",
    recipe_category = "ttc-rotating",
    turn_time = 1,
    energy = "300kW",
    clockwise_signal = {type = "virtual", name = "signal-clockwise-circle-arrow"},
    anticlockwise_signal = {type = "virtual", name = "signal-anticlockwise-circle-arrow"}
  },
  tiers = {
    -- `upgrade`: the tier built over this one (by hand or upgrade planner).
    ["ttc-burner-pusher"] = {sprite = "burner", push_time = 5, energy = "67kW", burner = true,
      upgrade = "ttc-electric-pusher"},
    ["ttc-electric-pusher"] = {sprite = "electric", push_time = 1, energy = "300kW"}
  }
}
