-- Power for the rotator: a generator and a pole reaching the whole test area.
local pole = table.deepcopy(data.raw["electric-pole"]["small-electric-pole"])
pole.name = "mp-test-pole"
pole.supply_area_distance = 64
pole.maximum_wire_distance = 1
pole.collision_mask = {layers = {}}
local generator = table.deepcopy(data.raw["electric-energy-interface"]["electric-energy-interface"])
generator.name = "mp-test-generator"
generator.collision_mask = {layers = {}}
generator.energy_source = {type = "electric", usage_priority = "primary-output", buffer_capacity = "1GJ",
  output_flow_limit = "1GW"}
generator.energy_production = "1GW"
generator.energy_usage = "0W"
data:extend({pole, generator})
