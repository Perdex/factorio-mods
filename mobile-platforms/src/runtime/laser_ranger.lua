-- Laser rangers (shared/laser_ranger.lua): each looks the way it's turned and
-- puts the distance to the nearest thing standing on the ground that way (never
-- a tile) on its wires, as
-- `config.signal` (1 for one right beside it; none within range, no signal),
-- with a red line drawn to it. Measured every few ticks, and at once when
-- built, turned or pasted onto. A ranger on a platform keeps measuring as it
-- moves and turns with it. Nothing else can be set on it: it opens no window,
-- and whatever is put on it like on a combinator is undone.
local config = require("shared.laser_ranger")
local platform = require("runtime.platform")
local pusher_config = require("shared.pusher")

local ranger = {}

local signal = {type = config.signal.type, name = config.signal.name, quality = "normal"}
local laser_color = {r = 0.9, g = 0.08, b = 0.05, a = 0.7}

-- Height lifts a point this many tiles up the screen a tile.
local rise = 0.7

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

-- Not seen: what lies flat or isn't really there (effects, corpses, ore,
-- hidden helpers: what platforms treat as passive; ghosts, items on the
-- ground), except what other mods name in the mod-data (prototypes/base.lua).
local unseen_types = {["entity-ghost"] = true, ["item-entity"] = true}
local seen_names = {}
for _, name in ipairs(prototypes.mod_data[pusher_config.mod_data].data.ranger_seen_names or {}) do
  seen_names[name] = true
end

local function seen(entity, found)
  if found == entity or unseen_types[found.type] then
    return false
  end
  return seen_names[found.name] or not platform.passive(found)
end

-- The distance to the nearest thing standing on the ground the way the
-- ranger looks (1 right beside it), and the point where the laser meets it;
-- nil if none within range. Tiles don't count, whatever they are.
function ranger.measure(entity)
  local step = steps[entity.direction] or steps[defines.direction.north]
  local x, y = math.floor(entity.position.x), math.floor(entity.position.y)
  -- The line through the middle of the tiles 1 to range away, not quite
  -- reaching the ranger's own tile.
  local near = {x = x + 0.5 + step.x * 0.6, y = y + 0.5 + step.y * 0.6}
  local far = {x = x + 0.5 + step.x * (config.range + 0.4), y = y + 0.5 + step.y * (config.range + 0.4)}
  local area = {{math.min(near.x, far.x) - 0.1, math.min(near.y, far.y) - 0.1},
    {math.max(near.x, far.x) + 0.1, math.max(near.y, far.y) + 0.1}}
  local nearest
  for _, found in pairs(entity.surface.find_entities_filtered({area = area})) do
    if seen(entity, found) then
      -- The first tile of it along the line.
      local box = found.bounding_box
      local distance
      if step.x > 0 then
        distance = math.floor(box.left_top.x + 0.01) - x
      elseif step.x < 0 then
        distance = x - math.floor(box.right_bottom.x - 0.01)
      elseif step.y > 0 then
        distance = math.floor(box.left_top.y + 0.01) - y
      else
        distance = y - math.floor(box.right_bottom.y - 0.01)
      end
      distance = math.max(distance, 1)
      if distance <= config.range and (not nearest or distance < nearest) then
        nearest = distance
      end
    end
  end
  if nearest then
    local tx, ty = x + step.x * nearest, y + step.y * nearest
    return nearest, {x = tx + 0.5 - step.x * 0.5, y = ty + 0.5 - step.y * 0.5}
  end
end

-- The laser, level at the lens's height: from the lens (where it shows) to
-- `hit`, both as drawn on the screen.
local function laser_ends(entity, hit)
  local step = steps[entity.direction] or steps[defines.direction.north]
  local lens = config.lens
  local forward = entity.direction == defines.direction.north and lens.clear or lens.forward
  local lift = lens.height * rise
  return {entity = entity, offset = {step.x * forward, step.y * forward - lift}}, {x = hit.x, y = hit.y - lift}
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
    local from, to = laser_ends(entity, hit)
    if laser and laser.valid and laser.surface == entity.surface then
      -- It may have turned since.
      laser.from = from
      laser.to = to
    else
      if laser and laser.valid then
        laser.destroy()
      end
      record.laser = rendering.draw_line({color = laser_color, width = 1, from = from, to = to,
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
