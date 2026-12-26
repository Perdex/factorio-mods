-- Low pipes' looks (prototypes/low_pipe.lua). A pipe's own picture is drawn
-- with the buildings, sorted by how far down the screen each stands, so one
-- under a building would show over most of it. A low pipe draws nothing of
-- its own: its shape is drawn here instead, on the floor layer, under
-- whatever stands on it. The shape comes from its neighbours: low pipes next
-- to it, and risers whose low side faces it. It's redrawn when low pipes or
-- risers come, go, turn or move with a platform (their ghosts too, faintly).
local low_pipe = {}

low_pipe.name = "ttc-low-pipe"
low_pipe.riser_name = "ttc-low-pipe-riser"
local render_layer = "floor"
local ghost_tint = {r = 0.55, g = 0.6, b = 0.7, a = 0.55}

local steps = {
  north = {x = 0, y = -1}, east = {x = 1, y = 0}, south = {x = 0, y = 1}, west = {x = -1, y = 0}
}
local opposite = {north = "south", east = "west", south = "north", west = "east"}
local by_direction = {
  [defines.direction.north] = "north", [defines.direction.east] = "east",
  [defines.direction.south] = "south", [defines.direction.west] = "west"
}

-- Which picture a set of connected sides gets (the base pipe's names).
local shapes = {
  [""] = "straight_vertical_single",
  north = "ending_up", south = "ending_down", east = "ending_right", west = "ending_left",
  ["north,south"] = "straight_vertical", ["east,west"] = "straight_horizontal",
  ["east,north"] = "corner_up_right", ["north,west"] = "corner_up_left",
  ["east,south"] = "corner_down_right", ["south,west"] = "corner_down_left",
  ["east,north,west"] = "t_up", ["east,south,west"] = "t_down",
  ["east,north,south"] = "t_right", ["north,south,west"] = "t_left",
  ["east,north,south,west"] = "cross"
}

local function drawings()
  storage.ttc.low_pipe_drawings = storage.ttc.low_pipe_drawings or {}
  return storage.ttc.low_pipe_drawings
end

local function kind(entity)
  return entity.type == "entity-ghost" and entity.ghost_name or entity.name
end

function low_pipe.handles(entity)
  local name = kind(entity)
  return name == low_pipe.name or name == low_pipe.riser_name
end

-- Low pipes and risers (and their ghosts) on a tile.
local function pieces_at(surface, position)
  local found = {}
  for _, filter in ipairs({{name = {low_pipe.name, low_pipe.riser_name}}, {ghost_name = {low_pipe.name,
    low_pipe.riser_name}}}) do
    filter.position = position
    filter.radius = 0.3
    for _, entity in pairs(surface.find_entities_filtered(filter)) do
      found[#found + 1] = entity
    end
  end
  return found
end

local function centre(position)
  return {x = math.floor(position.x) + 0.5, y = math.floor(position.y) + 0.5}
end

-- Whether a low pipe at `position` connects out of its `side`.
local function connects(surface, position, side)
  local step = steps[side]
  local next_to = {x = position.x + step.x, y = position.y + step.y}
  for _, other in ipairs(pieces_at(surface, next_to)) do
    if kind(other) == low_pipe.name then
      return true
    end
    -- A riser's low side is behind it: it must face away from this pipe.
    if (by_direction[other.direction] or "north") == side then
      return true
    end
  end
  return false
end

-- The sprite a low pipe (or its ghost) gets.
function low_pipe.sprite(entity)
  local position = centre(entity.position)
  local sides = {}
  for _, side in ipairs({"east", "north", "south", "west"}) do
    if connects(entity.surface, position, side) then
      sides[#sides + 1] = side
    end
  end
  local shape = shapes[table.concat(sides, ",")] or "straight_vertical_single"
  -- Every other straight piece shows its window, as a normal pipe's.
  if (shape == "straight_vertical" or shape == "straight_horizontal")
    and (math.floor(position.x) + math.floor(position.y)) % 2 == 0 then
    shape = shape .. "_window"
  end
  return "ttc-low-pipe-" .. shape:gsub("_", "-")
end

-- Draws a low pipe (or its ghost) anew.
function low_pipe.draw(entity)
  if not (entity.valid and kind(entity) == low_pipe.name) then
    return
  end
  local all = drawings()
  local old = all[entity.unit_number]
  if old and old.valid then
    old.destroy()
  end
  local ghost = entity.type == "entity-ghost"
  all[entity.unit_number] = rendering.draw_sprite({
    sprite = low_pipe.sprite(entity),
    target = entity,
    surface = entity.surface,
    render_layer = render_layer,
    tint = ghost and ghost_tint or nil
  })
end

-- What's drawn for a low pipe: the sprite and its layer (for the tests).
function low_pipe.drawing(entity)
  local drawn = drawings()[entity.unit_number]
  if drawn and drawn.valid then
    return {sprite = drawn.sprite, render_layer = drawn.render_layer}
  end
end

-- The low pipes on a tile and round it, drawn anew.
function low_pipe.draw_around(surface, position)
  local middle = centre(position)
  for _, offset in ipairs({{x = 0, y = 0}, steps.north, steps.east, steps.south, steps.west}) do
    for _, entity in ipairs(pieces_at(surface, {x = middle.x + offset.x, y = middle.y + offset.y})) do
      low_pipe.draw(entity)
    end
  end
end

-- Tiles to draw round a little later: once what's being removed is gone,
-- or a whole platform has moved.
local function queue()
  storage.ttc.low_pipe_queue = storage.ttc.low_pipe_queue or {}
  return storage.ttc.low_pipe_queue
end

function low_pipe.later(entity)
  if entity.valid and low_pipe.handles(entity) then
    local position = centre(entity.position)
    queue()[entity.surface.index .. ":" .. position.x .. ":" .. position.y] =
      {surface = entity.surface, position = position}
  end
end

function low_pipe.flush()
  local pending = queue()
  if not next(pending) then
    return
  end
  storage.ttc.low_pipe_queue = {}
  for _, spot in pairs(pending) do
    if spot.surface.valid then
      low_pipe.draw_around(spot.surface, spot.position)
    end
  end
  -- Drawings whose pipe is gone go too.
  for number, drawn in pairs(drawings()) do
    if not (drawn.valid and drawn.target and drawn.target.entity and drawn.target.entity.valid) then
      if drawn.valid then
        drawn.destroy()
      end
      drawings()[number] = nil
    end
  end
end

function low_pipe.on_built(entity)
  if entity.valid and low_pipe.handles(entity) then
    low_pipe.draw_around(entity.surface, entity.position)
  end
end

-- Risers from before they were storage tanks (pipe-to-grounds, renamed by
-- migrations/0.1.3-low-pipe-riser.json): each swapped for a riser facing
-- the same way, its fluid kept; ghosts too.
low_pipe.legacy_riser_name = "ttc-low-pipe-riser-legacy"

function low_pipe.migrate_risers()
  for _, surface in pairs(game.surfaces) do
    for _, old in pairs(surface.find_entities_filtered({name = low_pipe.legacy_riser_name})) do
      local spec = {name = low_pipe.riser_name, position = old.position, direction = old.direction,
        force = old.force, quality = old.quality}
      local fluid = old.fluids_count > 0 and old.get_fluid(1)
      old.destroy()
      local new = surface.create_entity(spec)
      if new and fluid then
        new.set_fluid(1, fluid)
      end
    end
    for _, ghost in pairs(surface.find_entities_filtered({ghost_name = low_pipe.legacy_riser_name})) do
      local spec = {name = "entity-ghost", inner_name = low_pipe.riser_name, position = ghost.position,
        direction = ghost.direction, force = ghost.force}
      ghost.destroy()
      surface.create_entity(spec)
    end
  end
end

-- Every low pipe drawn: on loading, and for saves from before.
function low_pipe.rescan()
  for _, surface in pairs(game.surfaces) do
    for _, filter in ipairs({{name = low_pipe.name}, {ghost_name = low_pipe.name}}) do
      for _, entity in pairs(surface.find_entities_filtered(filter)) do
        low_pipe.draw(entity)
      end
    end
  end
end

return low_pipe
