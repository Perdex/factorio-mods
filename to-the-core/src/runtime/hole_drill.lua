-- Hole drills (shared/hole_drill.lua): each breaks through the floor under
-- the tile in front of its body, a 21st of the shaft dug from that
-- floor (its hits, drops and fluid per hit), and opens a hole there
-- (runtime/holes.lua), digging out the tile below first if it's rock (as a
-- bore would: veins, caverns and all). Then it waits, burning no heads,
-- until it's moved over solid floor again. Each tile remembers the hits
-- dealt to it: a drill moved off halfway, or taken up, leaves them there
-- for whichever drill comes back to it. Wired, it reads the furnace's own
-- settings (enable condition, contents) and, by its panel, the tile's hits
-- dealt and left.
local bore = require("runtime.bore")
local bore_config = require("shared.bore")
local config = require("shared.hole_drill")
local entity_settings = require("runtime.entity_settings")
local holes = require("runtime.holes")
local layers = require("runtime.layers")
local signals = require("runtime.signals")
local wear = require("runtime.wear")

local hole_drill = {}

hole_drill.circuit_options = {"read_hits_done", "read_hits_left"}
local option_signals = {
  read_hits_done = {type = "virtual", name = "signal-D"},
  read_hits_left = {type = "virtual", name = "signal-H"}
}

local function drills()
  storage.ttc.hole_drills = storage.ttc.hole_drills or {}
  return storage.ttc.hole_drills
end

-- Hits dealt to tiles not yet broken through, per surface: "x,y" -> hits.
local function tile_hits(surface)
  storage.ttc.hole_progress = storage.ttc.hole_progress or {}
  local all = storage.ttc.hole_progress
  all[surface.index] = all[surface.index] or {}
  return all[surface.index]
end

-- The same store for the core drill, which digs its shaft's tiles one at a
-- time (runtime/shaft.lua): either drill carries on what the other began.
hole_drill.tile_progress = tile_hits

-- The hits dealt so far to a tile (for the engine test and scenarios).
function hole_drill.tile_hits(surface, tile)
  return tile_hits(surface)[tile.x .. "," .. tile.y] or 0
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
  local state = drills()[entity.unit_number]
  if state then
    signals.remove(state)
  end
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
  local progress = tile_hits(surface)
  if state.tile_key ~= tile_key then
    -- Moved (or new): the tile's own hits so far.
    state.tile_key = tile_key
    state.hits = progress[tile_key] or 0
  end
  -- Count what the head dealt since last time, even if it stops now.
  local dealt, whole = wear.update(state, drill, config.recipe_heads, floor or 0)
  local needed = config.tile_hits(below)
  -- Over a hole, the counter stays full.
  if holes.is_hole(surface, tile.x, tile.y) then
    progress[tile_key] = nil
    state.hits = needed
    set_status(drill, "hole-through", defines.entity_status_diode.red)
    return
  end
  state.hits = state.hits + dealt
  if state.hits > 0 then
    progress[tile_key] = state.hits
  end
  if whole > 0 then
    wear.roll(state, below.shaft.drops, whole)
  end
  -- Deep enough: through, before a full output or the fluid can hold it up
  -- (its drops wait in it, and the last moment's fluid is let off).
  if state.hits + 0.001 >= needed then
    -- Rock below: dug out first, so the hole opens onto it.
    bore.break_rock(layers.surface(below), {{x = tile.x + 0.5, y = tile.y + 0.5}}, below)
    holes.open(surface, {tile})
    state.hits = needed
    progress[tile_key] = nil
    set_status(drill, "hole-through", defines.entity_status_diode.red)
    return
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

-- Circuit network ------------------------------------------------------------
-- Through a hidden combinator (runtime/signals.lua), once wired: the hits
-- dealt to the tile under the bit (D) and those left to break it (H).
local function output_signals(state)
  local drill = state.entity
  local below = layers.below(drill.surface)
  local outputs = {}
  if below then
    local hits = math.floor(state.hits or 0)
    if state.read_hits_done then
      outputs[#outputs + 1] = {option_signals.read_hits_done, hits}
    end
    if state.read_hits_left then
      outputs[#outputs + 1] = {option_signals.read_hits_left, math.max(0, config.tile_hits(below) - hits)}
    end
  end
  local key = {}
  for index, output in ipairs(outputs) do
    key[index] = output[1].name
  end
  key = table.concat(key, ",")
  if key ~= state.signal_key then
    signals.clear(state)
    state.signal_key = key
  end
  signals.output(state, outputs)
end

-- Panel ----------------------------------------------------------------------
-- Beside the drill's window: the crafting bar there is the head's wear, so
-- the tile's own progress gets a bar, and once wired, what it reads.
local panel_name = "ttc-hole-drill-panel"
local panel_version = 1

local function panel(player)
  local frame = player.gui.relative[panel_name]
  if frame and frame.tags.version ~= panel_version then
    frame.destroy()
    frame = nil
  end
  if not frame then
    frame = player.gui.relative.add({type = "frame", name = panel_name, caption = {"ttc.hole-drill-panel-title"},
      direction = "vertical", tags = {version = panel_version},
      anchor = {gui = defines.relative_gui_type.furnace_gui, position = defines.relative_gui_position.right,
        name = config.name}})
    frame.add({type = "label", name = "progress"})
    frame.add({type = "progressbar", name = "bar"}).style.width = 220
    local circuit = frame.add({type = "flow", name = "circuit", direction = "vertical"})
    circuit.add({type = "line"})
    circuit.add({type = "label", caption = {"ttc.bore-circuit-title"}, style = "caption_label"})
    for _, option in ipairs(hole_drill.circuit_options) do
      circuit.add({type = "checkbox", name = "ttc-hole-drill-" .. option:gsub("_", "-"), state = false,
        caption = {"ttc.core-drill-" .. option:gsub("_", "-")}, tags = {setting = option}})
    end
  end
  return frame
end

local function show_panel(player, drill)
  local frame = panel(player)
  local state = drills()[drill.unit_number]
  frame.circuit.visible = state ~= nil and signals.wired(drill)
  for _, option in ipairs(hole_drill.circuit_options) do
    frame.circuit["ttc-hole-drill-" .. option:gsub("_", "-")].state = state and state[option] or false
  end
  local below = layers.below(drill.surface)
  if not (state and below) then
    frame.progress.caption = {"ttc-status.deepest-layer"}
    frame.bar.value = 0
    return
  end
  local needed = config.tile_hits(below)
  frame.progress.caption = {"ttc-status.hole-progress", math.floor(state.hits or 0), needed}
  frame.bar.value = math.min(1, (state.hits or 0) / needed)
end

function hole_drill.on_gui_opened(event)
  local entity = event.entity
  if entity and entity.valid and entity.name == config.name then
    show_panel(game.get_player(event.player_index), entity)
  end
end

-- What the panel sets: the circuit options. For scenarios and the engine
-- test too.
function hole_drill.set_options(unit_number, options)
  local state = drills()[unit_number]
  if not state then
    return
  end
  for _, key in ipairs(hole_drill.circuit_options) do
    if options[key] ~= nil then
      state[key] = options[key]
    end
  end
  output_signals(state)
end

function hole_drill.on_gui_changed(event)
  local element = event.element
  if not (element.valid and element.name:find("^ttc%-hole%-drill%-") and element.tags.setting) then
    return
  end
  local opened = game.get_player(event.player_index).opened
  if opened and opened.object_name == "LuaEntity" and opened.valid and opened.name == config.name then
    hole_drill.set_options(opened.unit_number, {[element.tags.setting] = element.state})
  end
end

-- Settings live on in copy-paste and blueprints (runtime/entity_settings.lua).
entity_settings.register("ttc_hole_drill", {
  names = {config.name},
  keys = {read_hits_done = entity_settings.boolean, read_hits_left = entity_settings.boolean},
  get = function(entity)
    local state = drills()[entity.unit_number]
    if not state then
      return nil
    end
    return {read_hits_done = state.read_hits_done, read_hits_left = state.read_hits_left}
  end,
  set = function(entity, settings)
    hole_drill.set_options(entity.unit_number, settings)
  end
})

-- Moved with its platform: the combinator comes along.
function hole_drill.after_move(entity)
  local state = drills()[entity.unit_number]
  if state then
    signals.follow(state)
  end
end

function hole_drill.tick()
  for unit_number, state in pairs(drills()) do
    if state.entity.valid then
      update(state)
      output_signals(state)
    else
      signals.remove(state)
      drills()[unit_number] = nil
    end
  end
  for _, player in pairs(game.connected_players) do
    local opened = player.opened
    if player.opened_gui_type == defines.gui_type.entity and opened and opened.valid and opened.name == config.name then
      show_panel(player, opened)
    end
  end
end

return hole_drill
