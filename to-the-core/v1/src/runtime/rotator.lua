-- Rotators (shared/pusher.lua): standing on mobile floor, a rotator turns the
-- whole connected platform a quarter turn about its own tile, with
-- everything on it (runtime/platform.lua), when asked: by its panel's
-- buttons, or by the clockwise and anticlockwise arrow signals on its wires.
-- Each turn is one craft of its fixed recipe, so it turns at most once a
-- second, and it crafts only while a turn is wanted. Off mobile floor it
-- does nothing.
local builder = require("runtime.builder")
local platform = require("runtime.platform")
local pusher = require("runtime.pusher")
local pusher_config = require("shared.pusher")

local config = pusher_config.rotator
local rotator = {}

local function rotators()
  storage.ttc.rotators = storage.ttc.rotators or {}
  return storage.ttc.rotators
end

function rotator.handles(entity)
  return entity.name == config.name
end

function rotator.register(entity)
  entity.disabled_by_script = true
  rotators()[entity.unit_number] = {entity = entity, finished = entity.products_finished}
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
    label = {"ttc-status." .. status_key, ...}
  } or nil
end

-- "clockwise", "anticlockwise" or nil: a button press, else the stronger of
-- the arrow signals.
local function wanted(state)
  if state.request then
    return state.request
  end
  local entity = state.entity
  local red, green = defines.wire_connector_id.circuit_red, defines.wire_connector_id.circuit_green
  local clockwise = entity.get_signal(config.clockwise_signal, red, green)
  local anticlockwise = entity.get_signal(config.anticlockwise_signal, red, green)
  if clockwise > anticlockwise then
    return "clockwise"
  elseif anticlockwise > clockwise then
    return "anticlockwise"
  end
end

local function update(state)
  local entity = state.entity
  if entity.products_finished > state.finished then
    state.finished = entity.products_finished
    state.turning = wanted(state)
  end
  if state.turning then
    local turned, reason, blocker = platform.turn(entity.surface, entity.position, state.turning == "clockwise",
      hooks)
    if not turned then
      -- Held, and tried again, until it can go.
      entity.disabled_by_script = true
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
    state.turning = nil
    state.request = nil
  end
  local want = wanted(state)
  if want and not platform.connected(entity.surface, entity.position) then
    entity.disabled_by_script = true
    set_status(entity, "rotate-off-platform")
    return
  end
  entity.disabled_by_script = want == nil
  set_status(entity, want == nil and "rotate-idle" or nil)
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
      caption = {"ttc.rotator-title"},
      direction = "vertical",
      anchor = {
        gui = defines.relative_gui_type.assembling_machine_gui,
        position = defines.relative_gui_position.right,
        name = config.name
      }
    })
    local buttons = frame.add({type = "flow", name = "buttons", direction = "horizontal"})
    buttons.add({type = "button", name = "ttc-rotator-anticlockwise", caption = {"ttc.rotator-anticlockwise"}})
    buttons.add({type = "button", name = "ttc-rotator-clockwise", caption = {"ttc.rotator-clockwise"}})
    local hint = frame.add({type = "label", caption = {"ttc.rotator-hint"}})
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
