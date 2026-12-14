-- Pushers: what moves bores and platforms, one tile a push, shared by the data
-- and control stages. A pusher on mobile floor pushes the whole connected
-- platform; otherwise itself and any entity in front (runtime/pusher.lua).
return {
  recipe_category = "ttc-pushing",
  floor_tile = "ttc-mobile-floor",
  push_item = "ttc-push",
  builder = "ttc-builder-inserter",
  builder_chest = "ttc-builder-chest",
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
    ["ttc-burner-pusher"] = {sprite = "burner", push_time = 5, energy = "67kW", burner = true},
    ["ttc-electric-pusher"] = {sprite = "electric", push_time = 1, energy = "300kW"}
  }
}
