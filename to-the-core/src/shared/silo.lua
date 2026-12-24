-- The rocket silo through the floors (SILO.md). Shared by the data and
-- control stages.
local silo = {
  -- The survey stake marks the shaft's middle tile on the surface.
  stake = "ttc-silo-stake",
  -- The shaft, the same spot on every story, and the ring around it that has
  -- to be dug out but stays buildable.
  shaft_size = 9,
  apron = 2,
  -- The deepest story: it keeps its floor.
  bottom_floor = 6
}

silo.cleared_size = silo.shaft_size + 2 * silo.apron

-- Each story's section goes through these, one fixed-recipe machine each
-- (runtime/silo.lua): its walls, its fit-out, and then making its rocket
-- segment, one waiting at a time.
silo.stages = {"walls", "fit-out", "segment"}

-- The surface story's last stage is the rocket silo itself (the base
-- game's kind, so a launch wins as in vanilla): its rocket takes one segment
-- from each floor, carried up by script, plus the surface's own (its
-- `segment` ingredients, put in directly).
silo.rocket_silo = "ttc-rocket-silo"
silo.rocket_recipe = "ttc-rocket"
-- Pollution a launch dumps on the bottom floor, in the shaft: the shaft
-- vents it over every story soon enough.
silo.launch_pollution = 20000

function silo.section_name(stage, story)
  if stage == "segment" and story == 0 then
    return silo.rocket_silo
  end
  return "ttc-silo-" .. stage .. "-" .. story
end

function silo.segment_item(story)
  return "ttc-rocket-segment-" .. story
end

-- Per story, top down (0 is the surface): its role in the rocket, and what
-- each stage takes. Placeholders, about the base game's rocket in all (50
-- parts of 10 low density structure, rocket fuel and processing units):
-- to be balanced once floor 6 is played.
local function walls(concrete, steel)
  return {{concrete, 400}, {"steel-plate", steel}}
end
silo.stories = {
  [0] = {role = "launch", walls = walls("concrete", 100),
    fit_out = {{"steel-plate", 200}, {"low-density-structure", 50}, {"electric-engine-unit", 20}},
    segment = {{"low-density-structure", 100}}},
  [1] = {role = "guidance", walls = walls("concrete", 100),
    fit_out = {{"steel-plate", 100}, {"advanced-circuit", 100}, {"electric-engine-unit", 10}},
    segment = {{"processing-unit", 200}, {"copper-cable", 400}}},
  [2] = {role = "upper-stage", walls = walls("concrete", 100),
    fit_out = {{"steel-plate", 100}, {"storage-tank", 4}, {"pump", 10}},
    segment = {{"rocket-fuel", 150}, {"low-density-structure", 100}}},
  [3] = {role = "interstage", walls = walls("concrete", 150),
    fit_out = {{"steel-plate", 150}, {"electric-engine-unit", 20}, {"advanced-circuit", 50}},
    segment = {{"explosives", 100}, {"steel-plate", 100}}},
  [4] = {role = "fuel-tank", walls = walls("refined-concrete", 150),
    fit_out = {{"steel-plate", 150}, {"storage-tank", 8}, {"pump", 20}},
    segment = {{"rocket-fuel", 350}}},
  [5] = {role = "oxidizer", walls = walls("refined-concrete", 400),
    fit_out = {{"steel-plate", 200}, {"storage-tank", 8}, {"heat-exchanger", 4}},
    segment = {{"low-density-structure", 100}, {"steel-plate", 100}}},
  [6] = {role = "engines", walls = walls("refined-concrete", 400),
    fit_out = {{"steel-plate", 300}, {"refined-concrete", 200}, {"pump", 20}},
    segment = {{"engine-unit", 100}, {"processing-unit", 50}, {"low-density-structure", 200}}}
}

-- How long each stage's recipe takes, in seconds.
silo.stage_time = {walls = 60, ["fit-out"] = 120, segment = 60}

-- Tiles of a square `size` across around the tile at `position`, as
-- left_top / right_bottom tile coordinates (inclusive).
function silo.square(position, size)
  local half = (size - 1) / 2
  local x, y = math.floor(position.x), math.floor(position.y)
  return {x = x - half, y = y - half}, {x = x + half, y = y + half}
end

return silo
