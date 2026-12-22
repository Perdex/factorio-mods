-- Laser rangers (shared/laser_ranger.lua): each looks the way it's turned and
-- puts the distance to the nearest solid tile that way on its wires, as
-- `config.signal` (1 for one right beside it; none within range, no signal),
-- with a red line drawn to it. Measured every few ticks, and at once when
-- built, turned or pasted onto. A ranger on a platform keeps measuring as it
-- moves and turns with it. Nothing else can be set on it: it opens no window,
-- and whatever is put on it like on a combinator is undone.
local config = require("shared.laser_ranger")

local ranger = {}

local signal = {type = config.signal.type, name = config.signal.name, quality = "normal"}
local laser_color = {r = 0.9, g = 0.08, b = 0.05, a = 0.7}

local steps = {
  [defines.direction.north] = {x = 0, y = -1},
  [defines.direction.east] = {x = 1, y = 0},
  [defines.direction.south] = {x = 0, y = 1},
  [defines.direction.west] = {x = -1, y = 0}
}

local function rangers()
  storage.laser_rangers = storage.laser_rangers or {}
  return storage.laser_rangers
end

function ranger.handles(entity)
  return entity.name == config.name
end

-- Solid: a tile a character can't walk on, or ground not made yet.
local function solid(surface, x, y)
  if not surface.is_chunk_generated({x = math.floor(x / 32), y = math.floor(y / 32)}) then
    return true
  end
  return surface.get_tile(x, y).collides_with("player")
end

-- The distance to the nearest solid tile the way the ranger looks, and the
-- point where the laser meets it; nil if none within range.
function ranger.measure(entity)
  local step = steps[entity.direction] or steps[defines.direction.north]
  local x, y = math.floor(entity.position.x), math.floor(entity.position.y)
  for distance = 1, config.range do
    local tx, ty = x + step.x * distance, y + step.y * distance
    if solid(entity.surface, tx, ty) then
      return distance, {x = tx + 0.5 - step.x * 0.5, y = ty + 0.5 - step.y * 0.5}
    end
  end
end

-- Measures and shows it: its signal and its laser. Returns the distance.
function ranger.read(entity)
  local record = rangers()[entity.unit_number]
  if not record then
    record = {entity = entity}
    rangers()[entity.unit_number] = record
  end
  local distance, hit = ranger.measure(entity)
  local behavior = entity.get_control_behavior()
  if behavior then
    behavior.enabled = true
    for index = behavior.sections_count, 2, -1 do
      behavior.remove_section(index)
    end
    local section = behavior.sections_count > 0 and behavior.get_section(1) or behavior.add_section()
    if section.group ~= "" then
      section.group = ""
    end
    section.active = true
    section.filters = distance and {{value = signal, min = distance}} or {}
  end
  local laser = record.laser
  if hit then
    if laser and laser.valid and laser.surface == entity.surface then
      laser.to = hit
    else
      if laser and laser.valid then
        laser.destroy()
      end
      record.laser = rendering.draw_line({color = laser_color, width = 1, from = entity, to = hit,
        surface = entity.surface})
    end
  elseif laser and laser.valid then
    laser.destroy()
    record.laser = nil
  end
  return distance
end

function ranger.register(entity)
  ranger.read(entity)
end

function ranger.adopt(entity)
  ranger.read(entity)
end

function ranger.unregister(entity)
  local record = rangers()[entity.unit_number]
  if record and record.laser and record.laser.valid then
    record.laser.destroy()
  end
  rangers()[entity.unit_number] = nil
end

function ranger.tick()
  for number, record in pairs(rangers()) do
    if record.entity.valid then
      ranger.read(record.entity)
    else
      if record.laser and record.laser.valid then
        record.laser.destroy()
      end
      rangers()[number] = nil
    end
  end
end

-- Turned by a player, or a combinator's settings pasted onto it: at once.
function ranger.on_entity_changed(entity)
  if entity and entity.valid and ranger.handles(entity) then
    ranger.read(entity)
  end
end

-- No window: there's nothing on it to set.
function ranger.on_gui_opened(event)
  local entity = event.entity
  if entity and entity.valid and ranger.handles(entity) then
    local player = game.get_player(event.player_index)
    if player and player.opened == entity then
      player.opened = nil
    end
  end
end

return ranger
