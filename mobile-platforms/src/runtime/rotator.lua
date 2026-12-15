-- Rotators (shared/pusher.lua): standing on mobile floor, a rotator turns the
-- whole connected platform a quarter turn about its own tile, with
-- everything on it (runtime/platform.lua). Like a pusher it charges all the
-- time: each craft of its fixed recipe (a second) readies one turn, and then
-- it waits with a full bar until asked: by its panel's buttons, or by a
-- clockwise or anticlockwise arrow signal on its wires, even for a single
-- tick (signals are read every tick, and one request is kept). Blocked, it
-- waits on, full, until it can turn. Off mobile floor it does nothing.
local builder = require("runtime.builder")
local platform = require("runtime.platform")
local pusher = require("runtime.pusher")
local pusher_config = require("shared.pusher")

local config = pusher_config.rotator
local rotator = {}

local function rotators()
  storage.rotators = storage.rotators or {}
  return storage.rotators
end

function rotator.handles(entity)
  return entity.name == config.name
end

function rotator.register(entity)
  rotators()[entity.unit_number] = {entity = entity, finished = entity.products_finished, turns = 0}
end

function rotator.adopt(entity)
  if not rotators()[entity.unit_number] then
    rotator.register(entity)
  end
end

function rotator.unregister(entity)
  rotators()[entity.unit_number] = nil
end

local hooks = {
  before = pusher.move_hooks.before,
  after = pusher.move_hooks.after,
  carried = pusher.move_hooks.carried,
  -- Builders build turned the same way as they are.
  turned = function(entity, clockwise)
    if builder.handles(entity) then
      builder.turn(entity, clockwise)
    end
  end
}

local function set_status(entity, status_key, ...)
  entity.custom_status = status_key and {
    diode = defines.entity_status_diode.yellow,
    label = {"mobile-platforms-status." .. status_key, ...}
  } or nil
end

local red, green = defines.wire_connector_id.circuit_red, defines.wire_connector_id.circuit_green

-- "clockwise", "anticlockwise" or nil: the stronger of the arrow signals.
local function signalled(entity)
  if not (entity.get_circuit_network(red) or entity.get_circuit_network(green)) then
    return nil
  end
  local clockwise = entity.get_signal(config.clockwise_signal, red, green)
  local anticlockwise = entity.get_signal(config.anticlockwise_signal, red, green)
  if clockwise > anticlockwise then
    return "clockwise"
  elseif anticlockwise > clockwise then
    return "anticlockwise"
  end
end

-- Every tick: a signal, however short, becomes the rotator's request, unless
-- it already has one.
function rotator.on_tick()
  for _, state in pairs(rotators()) do
    if not state.request and state.entity.valid then
      state.request = signalled(state.entity)
    end
  end
end

-- Holds the bar full: the craft is done, the turn not yet.
local function hold(entity)
  entity.disabled_by_script = true
  if entity.is_crafting() and entity.crafting_progress < 0.999 then
    entity.crafting_progress = 0.999
  end
end

local function update(state)
  local entity = state.entity
  if not state.ready then
    if entity.products_finished > state.finished or entity.crafting_progress >= 0.99 then
      state.finished = entity.products_finished
      state.ready = true
    else
      entity.disabled_by_script = false
      set_status(entity, nil)
      return
    end
  end
  hold(entity)
  if not state.request then
    set_status(entity, "rotate-idle")
    return
  end
  local turned, reason, blocker = platform.turn(entity.surface, entity.position, state.request == "clockwise",
    hooks, entity.force)
  if not turned then
    if reason == "not-on-platform" then
      set_status(entity, "rotate-off-platform")
    else
      -- The pusher's reasons (push-floor-rock, push-cant-turn ...).
      local status = "push-" .. reason
      if blocker and blocker.valid and blocker.type == "character" and blocker.player then
        set_status(entity, status, blocker.player.name)
      elseif blocker and blocker.valid then
        set_status(entity, status, blocker.localised_name)
      else
        set_status(entity, status)
      end
    end
    return
  end
  state.request = nil
  state.ready = false
  state.turns = (state.turns or 0) + 1
  -- Charge again, from empty.
  if entity.is_crafting() then
    entity.crafting_progress = 0
  end
  entity.disabled_by_script = false
  set_status(entity, nil)
end

function rotator.tick()
  for unit_number, state in pairs(rotators()) do
    if state.entity.valid then
      update(state)
    else
      rotators()[unit_number] = nil
    end
  end
end

-- How many times it has turned, for the engine test.
function rotator.turns(unit_number)
  local state = rotators()[unit_number]
  return state and state.turns or 0
end

-- For the panel's buttons, scenarios and the engine test: turn once,
-- "clockwise" or "anticlockwise".
function rotator.request(unit_number, way)
  local state = rotators()[unit_number]
  if state and (way == "clockwise" or way == "anticlockwise") then
    state.request = way
  end
end

-- The panel beside the rotator's window: a button for each way.
local panel_name = "ttc-rotator-panel"

local function panel(player)
  local frame = player.gui.relative[panel_name]
  if not frame then
    frame = player.gui.relative.add({
      type = "frame",
      name = panel_name,
      caption = {"mobile-platforms.rotator-title"},
      direction = "vertical",
      anchor = {
        gui = defines.relative_gui_type.assembling_machine_gui,
        position = defines.relative_gui_position.right,
        name = config.name
      }
    })
    local buttons = frame.add({type = "flow", name = "buttons", direction = "horizontal"})
    buttons.add({type = "button", name = "ttc-rotator-anticlockwise", caption = {"mobile-platforms.rotator-anticlockwise"}})
    buttons.add({type = "button", name = "ttc-rotator-clockwise", caption = {"mobile-platforms.rotator-clockwise"}})
    local hint = frame.add({type = "label", caption = {"mobile-platforms.rotator-hint"}})
    hint.style.single_line = false
    hint.style.maximal_width = 240
  end
  return frame
end

function rotator.on_gui_opened(event)
  local entity = event.entity
  if entity and entity.valid and rotator.handles(entity) then
    panel(game.get_player(event.player_index))
  end
end

function rotator.on_gui_click(event)
  local element = event.element
  if not (element.valid and element.name:find("^ttc%-rotator%-")) then
    return
  end
  local player = game.get_player(event.player_index)
  local opened = player.opened
  if player.opened_gui_type == defines.gui_type.entity and opened and opened.valid and rotator.handles(opened) then
    rotator.request(opened.unit_number, element.name == "ttc-rotator-clockwise" and "clockwise" or "anticlockwise")
  end
end

return rotator
