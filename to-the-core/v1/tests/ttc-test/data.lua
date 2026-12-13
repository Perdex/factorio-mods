-- Power for the engine test's electric machines underground: a pole with the
-- widest supply area the game allows, fed by a generator, placed in a grid on
-- each floor (control.lua). Nothing collides with them and their wires reach
-- no other pole, so they stay out of the tests' way.
local pole = table.deepcopy(data.raw["electric-pole"]["small-electric-pole"])
pole.name = "ttc-test-pole"
pole.supply_area_distance = 64
pole.maximum_wire_distance = 1
pole.collision_mask = {layers = {}}
pole.flags = {"placeable-off-grid", "not-on-map"}
pole.minable = nil

local generator = table.deepcopy(data.raw["electric-energy-interface"]["electric-energy-interface"])
generator.name = "ttc-test-generator"
generator.collision_mask = {layers = {}}
generator.minable = nil
generator.energy_source = {
  type = "electric",
  usage_priority = "primary-output",
  buffer_capacity = "1GJ",
  output_flow_limit = "1GW"
}
generator.energy_production = "1GW"
generator.energy_usage = "0W"

data:extend({pole, generator})
