-- Hole drills (shared/hole_drill.lua): each breaks through the floor under
-- the tile in front of its body, a twenty-fifth of the shaft dug from that
-- floor (its hits, drops and fluid per hit), and opens a hole there
-- (runtime/holes.lua), digging out the tile below first if it's rock (as a
-- bore would: veins, caverns and all). Then it waits, burning no heads,
-- until it's moved over solid floor again; moved halfway through a tile,
-- that tile's hits are lost.
local bore = require("runtime.bore")
local bore_config = require("shared.bore")
local config = require("shared.hole_drill")
local holes = require("runtime.holes")
local layers = require("runtime.layers")
local wear = require("runtime.wear")

local hole_drill = {}

local function drills()
  storage.ttc.hole_drills = storage.ttc.hole_drills or {}
  return storage.ttc.hole_drills
end

function hole_drill.handles(entity)
  return entity.name == config.name
end

function hole_drill.register(entity)
  local state = wear.new_state(entity)
  state.entity = entity
  state.hits = 0
  drills()[entity.unit_number] = state
  return state
end

function hole_drill.unregister(entity)
  drills()[entity.unit_number] = nil
end

function hole_drill.rescan()
  local known = drills()
  for unit_number, state in pairs(known) do
    if not (state.entity and state.entity.valid) then
      known[unit_number] = nil
    end
  end
  for _, surface in pairs(game.surfaces) do
    for _, entity in pairs(surface.find_entities_filtered({name = config.name})) do
      if not known[entity.unit_number] then
        hole_drill.register(entity)
      end
    end
  end
end

local vectors = {
  [defines.direction.north] = {x = 0, y = -1},
  [defines.direction.east] = {x = 1, y = 0},
  [defines.direction.south] = {x = 0, y = 1},
  [defines.direction.west] = {x = -1, y = 0}
}

-- The tile under the bit: the front half of the body.
function hole_drill.bit_tile(entity)
  local vector = vectors[entity.direction] or vectors[defines.direction.north]
  return {x = math.floor(entity.position.x + vector.x * 0.5), y = math.floor(entity.position.y + vector.y * 0.5)}
end

local function set_status(entity, status_key, diode, ...)
  entity.disabled_by_script = diode == defines.entity_status_diode.red
  entity.custom_status = status_key and {diode = diode, label = {"ttc-status." .. status_key, ...}} or nil
end

-- Draws the fluid for the hits just dealt, and any still owed: whether it has
-- all it needs.
local function draw_fluid(state, drill, fluid, dealt)
  local need = dealt * fluid.per_hit + (state.fluid_owed or 0)
  local held = drill.fluids_count > 0 and drill.get_fluid(1)
  local have = held and held.name == fluid.name and held.amount or 0
  local used = math.min(need, have)
  if used > 0 then
    drill.extract_fluid({name = fluid.name, amount = used})
    drill.force.get_fluid_production_statistics(drill.surface).on_flow(fluid.name, -used)
  end
  state.fluid_owed = need - used > 0.0001 and need - used or nil
  return state.fluid_owed == nil
end

local function update(state)
  local drill = state.entity
  local surface = drill.surface
  local below = layers.below(surface)
  if not below then
    set_status(drill, "deepest-layer", defines.entity_status_diode.red)
    return
  end
  local _, floor = layers.of_surface(surface)
  local tile = hole_drill.bit_tile(drill)
  local tile_key = tile.x .. "," .. tile.y
  if state.tile_key ~= tile_key then
    -- Moved (or new): a fresh tile.
    state.tile_key = tile_key
    state.hits = 0
  end
  -- Count what the head dealt since last time, even if it stops now.
  local dealt, whole = wear.update(state, drill, config.recipe_heads, floor or 0)
  if holes.is_hole(surface, tile.x, tile.y) then
    set_status(drill, "hole-through", defines.entity_status_diode.red)
    return
  end
  state.hits = state.hits + dealt
  if whole > 0 then
    wear.roll(state, below.shaft.drops, whole)
  end
  if not wear.deliver(state, drill) and drill.get_recipe() then
    set_status(drill, "output-full", defines.entity_status_diode.red)
    return
  end
  local fluid = below.shaft.fluid
  if fluid and not draw_fluid(state, drill, fluid, dealt) then
    set_status(drill, "needs-fluid", defines.entity_status_diode.red, "[fluid=" .. fluid.name .. "]",
      {"fluid-name." .. fluid.name})
    return
  end
  local needed = config.tile_hits(below)
  if state.hits + 0.001 >= needed then
    -- Rock below: dug out first, so the hole opens onto it.
    bore.break_rock(layers.surface(below), {{x = tile.x + 0.5, y = tile.y + 0.5}}, below)
    holes.open(surface, {tile})
    state.hits = 0
    set_status(drill, "hole-through", defines.entity_status_diode.red)
    return
  end
  local head = config.recipe_heads[wear.recipe_name(drill) or ""]
  if head and bore_config.too_soft(head, floor) then
    set_status(drill, "head-too-soft", defines.entity_status_diode.yellow,
      {"ttc-status.hole-progress", math.floor(state.hits), needed})
  elseif drill.get_recipe() then
    set_status(drill, "hole-progress", defines.entity_status_diode.green, math.floor(state.hits), needed)
  else
    set_status(drill, nil)
  end
end

function hole_drill.tick()
  for unit_number, state in pairs(drills()) do
    if state.entity.valid then
      update(state)
    else
      drills()[unit_number] = nil
    end
  end
end

return hole_drill
