-- Pushers: every finished craft is one push. A pusher on mobile floor pushes
-- the whole connected platform; otherwise itself and the building in front,
-- if there is one.
-- A blocked push pauses the pusher until it can go.
local builder = require("runtime.builder")
local deconstructor = require("runtime.deconstructor")
local external = require("runtime.hooks")
local entity_settings = require("runtime.entity_settings")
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
  storage.pushers = storage.pushers or {}
  return storage.pushers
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

-- Registers a pusher found on the map, unless known.
function pusher.adopt(entity)
  if not pushers()[entity.unit_number] then
    pusher.register(entity)
  end
end

function pusher.unregister(entity)
  local state = pushers()[entity.unit_number]
  if state then
    signals.remove(state)
    pushers()[entity.unit_number] = nil
  end
end

-- The pulse option, also on ghosts and in blueprints.
local tag_key = "ttc_pusher"

entity_settings.register(tag_key, {
  names = names,
  keys = {read_moved = entity_settings.boolean, moved_signal = entity_settings.signal},
  get = function(entity)
    local state = pushers()[entity.unit_number]
    return state and {read_moved = state.read_moved or false, moved_signal = state.moved_signal}
  end,
  set = function(entity, settings)
    local state = pushers()[entity.unit_number]
    if state then
      if settings.read_moved ~= nil then
        state.read_moved = settings.read_moved
      end
      state.moved_signal = settings.moved_signal or state.moved_signal
    end
  end
})

-- After a move: what this mod keeps beside its buildings follows them, and
-- other mods' hooks (runtime/hooks.lua) do the same for theirs.
local function after_move(entity)
  if pusher.handles(entity) then
    local state = pushers()[entity.unit_number]
    if state then
      signals.follow(state)
    end
  elseif builder.handles(entity) then
    builder.after_move(entity)
  elseif deconstructor.handles(entity) then
    deconstructor.after_move(entity)
  end
  external.after(entity)
end

local hooks = {
  before = external.before,
  after = after_move,
  carried = external.carried
}
-- For the rotator (runtime/rotator.lua), which moves things too.
pusher.move_hooks = hooks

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
  local can, reason, blocker = platform.can_move(surface, squares, entities, vector, hooks.carried(entities), entity.force)
  if not can then
    -- Named, for the status: what can't move, or is in the way.
    return "push-" .. reason, blocker and blocker.valid and blocker.localised_name or nil
  end
  platform.move(surface, squares, entities, vector, platform.connected(surface, entity.position) ~= nil, hooks)
  return nil
end

local function set_status(entity, status_key, ...)
  entity.disabled_by_script = status_key ~= nil
  entity.custom_status = status_key and {
    diode = defines.entity_status_diode.yellow,
    label = {"mobile-platforms-status." .. status_key, ...}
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
  local stop, blocker = push(state)
  if blocker then
    set_status(entity, stop, blocker)
  else
    set_status(entity, stop)
  end
  if not stop then
    state.waiting = false
    if state.read_moved then
      signals.pulse(state, state.moved_signal, 1)
    end
  end
end

-- The pulse option, in a panel beside the pusher's window once it's wired.
local panel_name = "ttc-pusher-panel"

local anchor = {
  gui = defines.relative_gui_type.assembling_machine_gui,
  position = defines.relative_gui_position.right,
  names = names,
  ghost_mode = "both"
}

local function panel(player)
  local frame = player.gui.relative[panel_name]
  if frame and frame.get_mod() ~= script.mod_name then
    -- Made by To the Core, from a save before this mod was split out of it:
    -- its captions are To the Core's keys, and its events go to To the Core.
    frame.destroy()
    frame = nil
  end
  if frame then
    -- Panels from before ghosts had settings.
    frame.anchor = anchor
  else
    frame = player.gui.relative.add({
      type = "frame",
      name = panel_name,
      caption = {"mobile-platforms.circuit-title"},
      direction = "horizontal",
      anchor = anchor
    })
    frame.style.vertical_align = "center"
    frame.add({type = "checkbox", name = "ttc-pusher-read-moved", state = false, caption = {"mobile-platforms.pusher-read-moved"}})
    frame.add({type = "choose-elem-button", name = "ttc-pusher-signal-moved", elem_type = "signal",
      style = "slot_button_in_shallow_frame"})
  end
  return frame
end

-- Shown once a pusher is wired; on a ghost always, as its wires may come
-- later.
local function show_panel(player, entity)
  local frame = panel(player)
  local settings = entity_settings.get(entity)
  frame.visible = settings ~= nil and (entity_settings.is_ghost(entity) or signals.wired(entity))
  if settings then
    frame["ttc-pusher-read-moved"].state = settings.read_moved or false
    frame["ttc-pusher-signal-moved"].elem_value = settings.moved_signal or pusher_config.moved_signal
  end
end

function pusher.on_gui_opened(event)
  local entity = event.entity
  if entity_settings.is(entity, tag_key) then
    show_panel(game.get_player(event.player_index), entity)
  end
end

function pusher.on_gui_changed(event)
  local element = event.element
  if not (element.valid and element.name:find("^ttc%-pusher%-")) then
    return
  end
  local opened = entity_settings.opened(game.get_player(event.player_index), tag_key)
  if not opened then
    return
  end
  if element.type == "checkbox" then
    entity_settings.set(opened, {read_moved = element.state})
  else
    entity_settings.set(opened, {moved_signal = element.elem_value or pusher_config.moved_signal})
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
    local opened = entity_settings.opened(player, tag_key)
    if opened then
      show_panel(player, opened)
    end
  end
end

return pusher
