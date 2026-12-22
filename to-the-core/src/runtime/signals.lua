-- A machine's own circuit signals (bores' hits and "cannot move", pushers'
-- moved pulse): a hidden constant combinator wired to the machine puts them on
-- its circuit network. It only exists while a player has wired the machine and
-- an output is on, so the machine's own circuit settings only show once wired.
-- `state` is the machine's record: `state.entity`, and `state.signals` here.
local bore_config = require("shared.bore")

local signals = {}

local wire_ids = {defines.wire_connector_id.circuit_red, defines.wire_connector_id.circuit_green}

local function signal_value(signal)
  return {type = signal.type or "item", name = signal.name, quality = "normal"}
end

local function pulses()
  storage.ttc.signal_pulses = storage.ttc.signal_pulses or {}
  return storage.ttc.signal_pulses
end

-- Whether a player has wired the machine (not the combinator's own wires).
function signals.wired(entity)
  for _, id in ipairs(wire_ids) do
    local connector = entity.get_wire_connector(id, false)
    if connector then
      for _, connection in pairs(connector.connections) do
        if connection.origin == defines.wire_origin.player then
          return true
        end
      end
    end
  end
  return false
end

function signals.remove(state)
  if state.signals and state.signals.valid then
    state.signals.destroy()
  end
  state.signals = nil
end

local function section(state)
  local entity = state.entity
  local combinator = state.signals
  if not (combinator and combinator.valid) then
    combinator = entity.surface.create_entity({
      name = bore_config.signal_entity,
      position = entity.position,
      force = entity.force
    })
    combinator.destructible = false
    for _, id in ipairs(wire_ids) do
      combinator.get_wire_connector(id, true).connect_to(entity.get_wire_connector(id, true), false,
        defines.wire_origin.script)
    end
    state.signals = combinator
  end
  local behavior = combinator.get_control_behavior()
  return behavior.sections_count > 0 and behavior.get_section(1) or behavior.add_section()
end

-- Sets the machine's output slots: `outputs` is a list of {signal, value},
-- nil to clear that slot. Without a wire or any output the combinator goes.
function signals.output(state, outputs)
  local any = false
  for index = 1, #outputs do
    any = any or outputs[index][1] ~= nil
  end
  if not (any and signals.wired(state.entity)) then
    signals.remove(state)
    return
  end
  local slots = section(state)
  for index, output in ipairs(outputs) do
    if output[1] then
      slots.set_slot(index, {value = signal_value(output[1]), min = output[2]})
    else
      slots.clear_slot(index)
    end
  end
end

-- Empties the combinator's slots (it stays): for a machine whose list of
-- signals changes, as a combinator won't take a signal into one slot while
-- another still holds it.
function signals.clear(state)
  if state.signals and state.signals.valid then
    local behavior = state.signals.get_control_behavior()
    for index = behavior.sections_count, 1, -1 do
      behavior.remove_section(index)
    end
  end
end

-- A one-tick pulse in the slot after those `output` uses.
function signals.pulse(state, signal, slot)
  if not signals.wired(state.entity) then
    return
  end
  section(state).set_slot(slot, {value = signal_value(signal), min = 1})
  pulses()[state.signals.unit_number] = {combinator = state.signals, slot = slot, tick = game.tick}
end

-- Ends the pulses a tick after they started.
function signals.end_pulses()
  local pending = pulses()
  if not next(pending) then
    return
  end
  for key, pulse in pairs(pending) do
    if game.tick > pulse.tick then
      if pulse.combinator.valid then
        pulse.combinator.get_control_behavior().get_section(1).clear_slot(pulse.slot)
      end
      pending[key] = nil
    end
  end
end

-- Keeps the combinator with its machine after a move.
function signals.follow(state)
  if state.signals and state.signals.valid then
    state.signals.teleport(state.entity.position)
  end
end

return signals
