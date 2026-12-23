-- Biter eggs (prototypes/items.lua) hatch where they are, as the game spoils
-- them. A hatchling doesn't wait to be found: it goes for whatever is
-- around it, then stays to fight.
local eggs = {}

-- What the eggs hatch into.
eggs.hatchlings = {["small-biter"] = true, ["medium-biter"] = true}

-- How far round the egg a hatchling looks for something to attack.
eggs.hunt_radius = 24

function eggs.on_trigger_created_entity(event)
  local entity = event.entity
  if entity and entity.valid and entity.type == "unit" and eggs.hatchlings[entity.name]
    and entity.force.name == "enemy" and entity.commandable then
    entity.commandable.set_command({
      type = defines.command.attack_area,
      destination = entity.position,
      radius = eggs.hunt_radius,
      distraction = defines.distraction.by_anything
    })
  end
end

return eggs
