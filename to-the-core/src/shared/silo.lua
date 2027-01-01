-- The rocket silo through the floors (SILO.md). Shared by the data and
-- control stages.
local silo = {
  -- The survey stake marks the shaft's middle tile on the surface.
  stake = "ttc-silo-stake",
  -- The shaft, the same spot on every story: round, 9 tiles across (the
  -- tiles whose middles are within 4.5 of the middle tile's), and the ring
  -- around it, 2 tiles wide, that may be dug out and stays buildable.
  -- `shaft_size` is the square it fits in.
  shaft_size = 9,
  apron = 2,
  -- The deepest story: it keeps its floor.
  bottom_floor = 6
}

silo.cleared_size = silo.shaft_size + 2 * silo.apron
silo.shaft_radius = silo.shaft_size / 2
silo.cleared_radius = silo.cleared_size / 2

-- Tile offsets from the middle tile within `radius`: the round shaft (69
-- tiles) or, with the apron, the round 13 across.
function silo.disc(radius)
  local offsets = {}
  local reach = math.floor(radius)
  for dy = -reach, reach do
    for dx = -reach, reach do
      if dx * dx + dy * dy <= radius * radius then
        offsets[#offsets + 1] = {x = dx, y = dy}
      end
    end
  end
  return offsets
end

-- Whether the tile `dx`, `dy` from the middle one is in the round shaft.
function silo.in_shaft(dx, dy)
  return dx * dx + dy * dy <= silo.shaft_radius * silo.shaft_radius
end

-- The tiles of the round shaft around the tile at `position`, as tile
-- coordinates (their left top corners).
function silo.shaft_tiles(position)
  local x, y = math.floor(position.x), math.floor(position.y)
  local tiles = {}
  for _, offset in ipairs(silo.disc(silo.shaft_radius)) do
    tiles[#tiles + 1] = {x = x + offset.x, y = y + offset.y}
  end
  return tiles
end

-- The apron's tiles: the ring round the shaft, to the round 13.
function silo.apron_tiles(position)
  local x, y = math.floor(position.x), math.floor(position.y)
  local tiles = {}
  for _, offset in ipairs(silo.disc(silo.cleared_radius)) do
    if not silo.in_shaft(offset.x, offset.y) then
      tiles[#tiles + 1] = {x = x + offset.x, y = y + offset.y}
    end
  end
  return tiles
end

-- A section is a square machine, so it stands on the 7x7 in the middle of
-- the shaft; four hidden rims, 5x1, cover the rest of it (to the 9 across)
-- the same way: together exactly the round shaft. Each rim: its name, and
-- where it stands from the middle.
silo.section_half = 3.5
silo.rims = {
  {name = "ttc-silo-rim-ns", offset = {x = 0, y = -4}},
  {name = "ttc-silo-rim-ns", offset = {x = 0, y = 4}},
  {name = "ttc-silo-rim-we", offset = {x = -4, y = 0}},
  {name = "ttc-silo-rim-we", offset = {x = 4, y = 0}}
}
silo.rim_names = {"ttc-silo-rim-ns", "ttc-silo-rim-we"}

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

-- Per story, top down (0 is the surface): its role in the rocket, what each
-- stage takes, and the technology that lets it be fitted out (its
-- `part`). Placeholders, about the base game's rocket in all
-- (50 parts of 10 low density structure, rocket fuel and processing units):
-- to be balanced once floor 6 is played.
local function walls(concrete)
  return {{concrete, 1000}, {"steel-plate", 400}}
end
silo.stories = {
  [0] = {role = "launch", part = "ttc-silo-launch", walls = walls("concrete"),
    fit_out = {{"steel-plate", 200}, {"low-density-structure", 50}, {"electric-engine-unit", 20}},
    segment = {{"low-density-structure", 100}}},
  [1] = {role = "guidance", part = "ttc-silo-guidance", walls = walls("concrete"),
    fit_out = {{"steel-plate", 100}, {"advanced-circuit", 100}, {"electric-engine-unit", 10}},
    segment = {{"processing-unit", 200}, {"copper-cable", 400}}},
  [2] = {role = "upper-stage", part = "ttc-silo-upper-stage", walls = walls("concrete"),
    fit_out = {{"steel-plate", 100}, {"storage-tank", 4}, {"pump", 10}},
    segment = {{"rocket-fuel", 150}, {"low-density-structure", 100}}},
  [3] = {role = "interstage", part = "ttc-silo-interstage", walls = walls("concrete"),
    fit_out = {{"steel-plate", 150}, {"electric-engine-unit", 20}, {"advanced-circuit", 50}},
    segment = {{"explosives", 100}, {"steel-plate", 100}}},
  [4] = {role = "fuel-tank", part = "ttc-silo-fuel-tank", walls = walls("refined-concrete"),
    fit_out = {{"steel-plate", 150}, {"storage-tank", 8}, {"pump", 20}},
    segment = {{"rocket-fuel", 350}}},
  -- Kept cold: its segment takes bore coolant, piped in at a corner.
  [5] = {role = "oxidizer", part = "ttc-silo-oxidizer", walls = walls("refined-concrete"),
    fit_out = {{"steel-plate", 200}, {"storage-tank", 8}, {"pump", 20}},
    segment = {{"low-density-structure", 100}, {"steel-plate", 100}},
    segment_fluid = {"ttc-coolant", 1000}},
  [6] = {role = "engines", part = "ttc-silo-engines", walls = walls("refined-concrete"),
    fit_out = {{"steel-plate", 300}, {"refined-concrete", 200}, {"pump", 20}},
    segment = {{"engine-unit", 100}, {"processing-unit", 50}, {"low-density-structure", 200}}}
}

-- The way to the silo (SILO.md), in four stages: the survey; the shaft and
-- its lining (the walls, every level); each level's fit-out, side by side,
-- in whatever order their materials come; and once every level is fitted
-- out, the rocket (the base game's rocket silo technology): every floor's
-- segment, and the surface's section turned rocket silo. A level's next
-- section only goes in once its stage's recipe is unlocked.
silo.survey = "ttc-silo-survey"
silo.lining = "ttc-silo-lining"
silo.rocket_technology = "rocket-silo"

-- The recipe a story's stage makes: the surface's last stage is the rocket.
function silo.stage_recipe(stage, story)
  if stage == "segment" and story == 0 then
    return silo.rocket_recipe
  end
  return silo.section_name(stage, story)
end

-- The technology that unlocks a story's stage.
function silo.stage_technology(stage, story)
  if stage == "walls" then
    return silo.lining
  elseif stage == "segment" then
    return silo.rocket_technology
  end
  return silo.stories[story].part
end

-- The recipe a section has while its stage waits for `technology`: it
-- takes nothing and never runs (the section is still opened, the silo
-- window beside it), and its name says what's needed.
function silo.placeholder_recipe(technology)
  return "ttc-silo-needs-" .. technology
end

-- The recipes a technology unlocks: the stages of each story it covers.
function silo.technology_recipes(technology)
  local recipes = {}
  for story = 0, silo.bottom_floor do
    for _, stage in ipairs(silo.stages) do
      if silo.stage_technology(stage, story) == technology then
        recipes[#recipes + 1] = silo.stage_recipe(stage, story)
      end
    end
  end
  return recipes
end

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
