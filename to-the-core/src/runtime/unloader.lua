-- Bore unloaders (prototypes/loader.lua): 1x1 loaders built against a
-- tunnel bore, core drill or hole drill, taking its drops out onto a belt. Always outputs: one built or
-- turned to load is turned back. Against anything else (or nothing) it
-- stands still and says so. Platforms move it like any belt: put it on the
-- bore's platform and it comes along.
local bore_config = require("shared.bore")

local unloader = {}

unloader.name = bore_config.unloader_entity

local function unloaders()
  storage.ttc.unloaders = storage.ttc.unloaders or {}
  return storage.ttc.unloaders
end

local idle_status = {diode = defines.entity_status_diode.red, label = {"ttc-status.unloader-needs-bore"}}

-- What it unloads: tunnel bores, the core drill and hole drills (their
-- drops, from their output slots, as the game's loaders take them).
local bore_names = {require("shared.shaft").drill_name, require("shared.hole_drill").name}
for name in pairs(bore_config.tiers) do
  bore_names[#bore_names + 1] = name
end

-- An output's belt runs away from what it unloads.
local backward = {
  [defines.direction.north] = {x = 0, y = 1},
  [defines.direction.east] = {x = -1, y = 0},
  [defines.direction.south] = {x = 0, y = -1},
  [defines.direction.west] = {x = 1, y = 0}
}

-- The bore it unloads, if that's what it's against. Not loader_container:
-- that isn't set yet as it's built, nor kept up while it stands still.
local function bore_behind(entity)
  local step = backward[entity.direction]
  local position = entity.position
  return step and entity.surface.find_entities_filtered({name = bore_names,
    position = {position.x + step.x, position.y + step.y}, limit = 1})[1]
end

-- Turns it to an output, and lets it run only against a bore.
function unloader.check(entity)
  if entity.loader_type ~= "output" then
    entity.loader_type = "output"
  end
  local idle = bore_behind(entity) == nil
  if entity.disabled_by_script ~= idle then
    entity.disabled_by_script = idle
    entity.custom_status = idle and idle_status or nil
  end
end

function unloader.handles(entity)
  return entity.name == unloader.name
end

function unloader.register(entity)
  unloaders()[entity.unit_number] = entity
  unloader.check(entity)
end

-- What's next to them changes without telling them: a bore built, mined or
-- pushed away.
function unloader.tick()
  local known = unloaders()
  for unit_number, entity in pairs(known) do
    if entity.valid then
      unloader.check(entity)
    else
      known[unit_number] = nil
    end
  end
end

function unloader.rescan()
  storage.ttc.unloaders = {}
  for _, surface in pairs(game.surfaces) do
    for _, entity in pairs(surface.find_entities_filtered({name = unloader.name})) do
      unloader.register(entity)
    end
  end
end

return unloader
