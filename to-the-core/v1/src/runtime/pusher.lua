-- Pushers: every finished craft is one push. A pusher on mobile floor pushes
-- the whole connected platform; otherwise itself and the building in front,
-- if there is one.
-- A blocked push pauses the pusher until it can go.
local bore = require("runtime.bore")
local builder = require("runtime.builder")
local platform = require("runtime.platform")
local pusher_config = require("shared.pusher")
local signals = require("runtime.signals")

local pusher = {}

local vectors = {
  [defines.direction.north] = {x = 0, y = -1},
  [defines.direction.east] = {x = 1, y = 0},
  [defines.direction.south] = {x = 0, y = 1},
  [defines.direction.west] = {x = -1, y = 0}
}

local names = {}
for name in pairs(pusher_config.tiers) do
  names[#names + 1] = name
end

local function pushers()
  storage.ttc.pushers = storage.ttc.pushers or {}
  return storage.ttc.pushers
end

function pusher.handles(entity)
  return pusher_config.tiers[entity.name] ~= nil
end

function pusher.register(entity)
  pushers()[entity.unit_number] = {
    entity = entity,
    finished = entity.products_finished,
    moved_signal = pusher_config.moved_signal
  }
end

function pusher.unregister(entity)
  local state = pushers()[entity.unit_number]
  if state then
    signals.remove(state)
    pushers()[entity.unit_number] = nil
  end
end

local function after_move(entity)
  if bore.handles(entity) then
    bore.after_move(entity)
  elseif pusher.handles(entity) then
    local state = pushers()[entity.unit_number]
    if state then
      signals.follow(state)
    end
  elseif builder.handles(entity) then
    builder.after_move(entity)
  end
end

local hooks = {
  before = function(entity)
    if bore.handles(entity) then
      bore.before_move(entity)
    end
  end,
  after = after_move
}

-- Tries one push. Returns a status key if it can't.
local function push(state)
  local entity = state.entity
  local surface = entity.surface
  local vector = vectors[entity.direction]
  local squares = platform.connected(surface, entity.position)
  local entities
  if squares then
    entities = platform.riders(surface, squares)
  else
    local ahead = {x = entity.position.x + vector.x, y = entity.position.y + vector.y}
    local target = platform.building_at(surface, ahead, entity)
    entities = target and {entity, target} or {entity}
    squares = platform.squares_under(entities)
  end
  if not platform.can_move(surface, squares, entities, vector) then
    return "push-blocked"
  end
  platform.move(surface, squares, entities, vector, platform.connected(surface, entity.position) ~= nil, hooks)
  return nil
end

local function set_status(entity, status_key)
  entity.disabled_by_script = status_key ~= nil
  entity.custom_status = status_key and {
    diode = defines.entity_status_diode.yellow,
    label = {"ttc-status." .. status_key}
  } or nil
end

local function update(state)
  local entity = state.entity
  if entity.products_finished > state.finished then
    state.finished = entity.products_finished
    state.waiting = true
  end
  if not state.waiting then
    return
  end
  local behavior = entity.get_control_behavior()
  if behavior and behavior.disabled then
    set_status(entity, nil)
    return
  end
  local stop = push(state)
  set_status(entity, stop)
  if not stop then
    state.waiting = false
    if state.read_moved then
      signals.pulse(state, state.moved_signal, 1)
    end
  end
end

-- The pulse option, in a panel beside the pusher's window once it's wired.
local panel_name = "ttc-pusher-panel"

local function panel(player)
  local frame = player.gui.relative[panel_name]
  if not frame then
    frame = player.gui.relative.add({
      type = "frame",
      name = panel_name,
      caption = {"ttc.bore-circuit-title"},
      direction = "horizontal",
      anchor = {
        gui = defines.relative_gui_type.assembling_machine_gui,
        position = defines.relative_gui_position.right,
        names = names
      }
    })
    frame.style.vertical_align = "center"
    frame.add({type = "checkbox", name = "ttc-pusher-read-moved", state = false, caption = {"ttc.pusher-read-moved"}})
    frame.add({type = "choose-elem-button", name = "ttc-pusher-signal-moved", elem_type = "signal",
      style = "slot_button_in_shallow_frame"})
  end
  return frame
end

local function show_panel(player, entity)
  local frame = panel(player)
  local state = pushers()[entity.unit_number]
  frame.visible = state ~= nil and signals.wired(entity)
  if state then
    frame["ttc-pusher-read-moved"].state = state.read_moved or false
    frame["ttc-pusher-signal-moved"].elem_value = state.moved_signal
  end
end

function pusher.on_gui_opened(event)
  local entity = event.entity
  if entity and entity.valid and pusher.handles(entity) then
    show_panel(game.get_player(event.player_index), entity)
  end
end

function pusher.on_gui_changed(event)
  local element = event.element
  if not (element.valid and element.name:find("^ttc%-pusher%-")) then
    return
  end
  local player = game.get_player(event.player_index)
  local opened = player.opened
  local state = player.opened_gui_type == defines.gui_type.entity and opened and opened.valid
    and pushers()[opened.unit_number]
  if not state then
    return
  end
  if element.type == "checkbox" then
    state.read_moved = element.state
  else
    state.moved_signal = element.elem_value or pusher_config.moved_signal
  end
end

-- For scenarios and the engine test: options = {read_moved}.
function pusher.set_options(unit_number, options)
  local state = pushers()[unit_number]
  if state and options.read_moved ~= nil then
    state.read_moved = options.read_moved
  end
end

function pusher.tick()
  for unit_number, state in pairs(pushers()) do
    if state.entity.valid then
      update(state)
    else
      signals.remove(state)
      pushers()[unit_number] = nil
    end
  end
  for _, player in pairs(game.connected_players) do
    local opened = player.opened
    if player.opened_gui_type == defines.gui_type.entity and opened and opened.valid and pusher.handles(opened) then
      show_panel(player, opened)
    end
  end
end

return pusher
