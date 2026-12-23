-- Pollution: air vents between floors, the damage and alerts high levels
-- bring, a haze over polluted ground; and underground it stays in the
-- dug-out chunks. The game spreads it into the rock around them like
-- anywhere else, and the rock absorbs a little (~6 a minute a chunk), so
-- spread over endless rock it vanished; every second whatever got into a
-- rock chunk next to dug ground goes back into the dug chunks beside it,
-- where only their own rock and ground take it in. Pollution moves only a
-- chunk at a time, about once a second, so it never gets further.
local layers = require("runtime.layers")
local tunnel = require("runtime.tunnel")

local pollution = {}

-- About a second: not 60, which research uses (one handler per interval).
pollution.interval = 61

local function center(x, y)
  return {x = x * 32 + 16, y = y * 32 + 16}
end

local neighbours = {}
for dx = -1, 1 do
  for dy = -1, 1 do
    if dx ~= 0 or dy ~= 0 then
      neighbours[#neighbours + 1] = {dx, dy}
    end
  end
end

-- Adds amount to the dug chunks among (x, y)'s neighbours, shared out; or to
-- `fallback` (a dug chunk) if none is.
local function give_back(surface, dug, x, y, amount, fallback)
  local targets = {}
  for _, offset in ipairs(neighbours) do
    local key = (x + offset[1]) .. "," .. (y + offset[2])
    if dug[key] then
      targets[#targets + 1] = dug[key]
    end
  end
  if #targets == 0 then
    targets = {fallback}
  end
  local share = amount / #targets
  for _, chunk in ipairs(targets) do
    local position = center(chunk.x, chunk.y)
    surface.set_pollution(position, surface.get_pollution(position) + share)
  end
end

local function contain(surface)
  local dug = tunnel.dug_chunks(surface)
  for _, chunk in pairs(dug) do
    for _, offset in ipairs(neighbours) do
      local x, y = chunk.x + offset[1], chunk.y + offset[2]
      if not dug[x .. "," .. y] then
        local position = center(x, y)
        local amount = surface.get_pollution(position)
        if amount > 0 then
          surface.set_pollution(position, 0)
          give_back(surface, dug, x, y, amount, chunk)
        end
      end
    end
  end
end

-- Air vents ------------------------------------------------------------------
-- A hole in the ceiling: every second each side's chunk gives the other 0.8%
-- of its pollution. It needs a floor below, dug out under it.

pollution.vent_name = "ttc-air-vent"
pollution.vent_share = 0.008
-- A shaft's stairwell is wide open: twice a vent's.
pollution.stairs_share = 2 * pollution.vent_share

local function vents()
  storage.ttc.air_vents = storage.ttc.air_vents or {}
  return storage.ttc.air_vents
end

local function surface_below(surface)
  local layer = layers.below(surface)
  return layer and game.surfaces[layer.surface_name]
end

-- Why a vent can't go here, or nil.
local function vent_blocked(entity)
  local below = surface_below(entity.surface)
  if not below then
    return "vent-no-floor-below"
  end
  local box = entity.bounding_box
  for x = math.floor(box.left_top.x + 0.5), math.ceil(box.right_bottom.x - 0.5) - 1 do
    for y = math.floor(box.left_top.y + 0.5), math.ceil(box.right_bottom.y - 0.5) - 1 do
      if not tunnel.is_open(below, {x = x + 0.5, y = y + 0.5}) then
        return "vent-rock-below"
      end
    end
  end
end

function pollution.on_vent_built(entity, player)
  local reason = vent_blocked(entity)
  if reason then
    local surface, position = entity.surface, entity.position
    entity.destroy()
    local stack = {name = pollution.vent_name, count = 1}
    if not (player and player.valid and player.insert(stack) > 0) then
      surface.spill_item_stack({position = position, stack = stack, allow_belts = false})
    end
    if player and player.valid then
      player.create_local_flying_text({text = {"ttc." .. reason}, position = position})
    end
    return
  end
  vents()[entity.unit_number] = entity
  -- What comes down the vent stays in that chunk below.
  local below = surface_below(entity.surface)
  local x, y = math.floor(entity.position.x / 32), math.floor(entity.position.y / 32)
  local dug = tunnel.dug_chunks(below)
  dug[x .. "," .. y] = dug[x .. "," .. y] or {x = x, y = y}
end

-- The stairs of every shaft let air through too, twice as well as a vent:
-- between the pit's chunk and the landing's below.
local function stairs(share)
  for key, link in pairs(storage.ttc.shafts or {}) do
    if link.down then
      local surface_index, x, y = key:match("^(%d+):([%-%d.]+):([%-%d.]+)$")
      local upper, lower = game.surfaces[tonumber(surface_index)], game.surfaces[link.down]
      if upper and lower then
        local position = {x = tonumber(x), y = tonumber(y)}
        local up, down = upper.get_pollution(position), lower.get_pollution(position)
        local moved = share * (up - down)
        upper.set_pollution(position, up - moved)
        lower.set_pollution(position, down + moved)
      end
    end
  end
end

-- Air pumps, exchangers and discharge points -----------------------------------
-- Compressed air (shared/air.lua) is as hot as the air it was drawn from is
-- polluted, and a unit at T carries T / chunk_air pollution:
--   - an air pump, while it runs, draws `flow` a second from its surface
--     chunk, as hot as the chunk's pollution, taking that pollution out;
--   - an air exchanger, while it runs (power, and air coming in), swaps
--     `flow` a second of the air piped in for its chunk's air: out comes air
--     as hot as the chunk's pollution, and the chunk keeps the air that came
--     in, so it loses flow * (pollution - incoming temperature) / chunk_air;
--   - a discharge point lets its air out where it stands, its pollution with
--     it.

local air = require("shared.air")
pollution.exchanger_name = "ttc-air-exchanger"
pollution.discharge_name = "ttc-air-discharge"
pollution.pump_name = "ttc-air-pump"

-- The pollution `amount` units of air at `temperature` carry.
function pollution.air_pollution(amount, temperature)
  return amount * temperature / air.chunk_air
end

local function air_machines()
  storage.ttc.air_machines = storage.ttc.air_machines or {}
  return storage.ttc.air_machines
end

function pollution.handles(entity)
  return entity.name == pollution.exchanger_name or entity.name == pollution.discharge_name
    or entity.name == pollution.pump_name or entity.name == pollution.monitor_name
end

function pollution.register(entity)
  if entity.name == pollution.monitor_name then
    pollution.monitors()[entity.unit_number] = {entity = entity}
    pollution.read_monitor(entity)
    return
  end
  air_machines()[entity.unit_number] = entity
end

-- Pollution monitors ------------------------------------------------------------
-- A constant combinator kept set to its chunk's pollution (rounded down), as
-- the "Pollution" signal, with the value shown above it. Only that: it has no
-- window, and anything else put on it (a pasted combinator's signals, its
-- switch turned off) is undone.

pollution.monitor_name = "ttc-pollution-monitor"
pollution.monitor_signal = {type = "virtual", name = "ttc-pollution", quality = "normal"}

function pollution.monitors()
  storage.ttc.pollution_monitors = storage.ttc.pollution_monitors or {}
  return storage.ttc.pollution_monitors
end

-- Updates a monitor: its signal and its label. Returns the value.
function pollution.read_monitor(entity)
  local record = pollution.monitors()[entity.unit_number]
  local value = math.floor(entity.surface.get_pollution(entity.position))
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
    section.filters = {{value = pollution.monitor_signal, min = value}}
  end
  if record then
    local label = record.label
    if not (label and label.valid) then
      label = rendering.draw_text({
        text = "",
        surface = entity.surface,
        target = {entity = entity, offset = {0, -0.9}},
        color = {r = 0.9, g = 0.8, b = 0.55},
        scale = 1.1,
        alignment = "center",
        vertical_alignment = "middle",
        use_rich_text = true
      })
      record.label = label
    end
    label.text = "[virtual-signal=ttc-pollution] " .. value
  end
  return value
end

-- No window: it isn't a combinator to set.
function pollution.on_gui_opened(event)
  local entity = event.entity
  if entity and entity.valid and entity.name == pollution.monitor_name then
    local player = game.get_player(event.player_index)
    if player and player.opened == entity then
      player.opened = nil
    end
  end
end

-- A combinator's settings pasted onto it: undone at once.
function pollution.on_settings_pasted(event)
  local destination = event.destination
  if destination and destination.valid and destination.name == pollution.monitor_name then
    pollution.read_monitor(destination)
  end
end

local function read_monitors()
  for number, record in pairs(pollution.monitors()) do
    if record.entity.valid then
      pollution.read_monitor(record.entity)
    else
      pollution.monitors()[number] = nil
    end
  end
end

-- A machine's fluid box `index` as {amount, temperature}; nothing if empty.
local function box(entity, index)
  local fluid = entity.get_fluid(index)
  if fluid and fluid.name == air.fluid then
    return fluid.amount, fluid.temperature
  end
  return 0, 0
end

-- The pollution air is drawn at: the chunk's, up to the hottest air there is.
local function drawn_temperature(surface, position)
  return math.min(math.max(surface.get_pollution(position), 0), air.max_temperature)
end

-- What each pump and exchanger had finished, and the incoming air's
-- temperature last seen, by unit number.
local function air_states()
  storage.ttc.air_states = storage.ttc.air_states or {}
  return storage.ttc.air_states
end

-- Crafts finished since last time, counted in air (`flow` a craft).
local function made_since(entity, state)
  local finished = entity.products_finished
  local before = state.finished or finished
  state.finished = finished
  return math.max(0, finished - before) * air.flow
end

-- Warms air the game made at 0 °C to `temperature`. It leaves the machine at
-- once, so the heat (amount x degrees) goes into what the outlet holds and
-- what it feeds straight into: the machine's own box, and the pipe system
-- (or tank, or machine) beyond it, all warmed alike. Mixing is what those do
-- anyway, so the total is kept.
local function warm(entity, index, made, temperature)
  local heat = made * temperature
  if heat <= 0 then
    return
  end
  local stores, seen = {}, {}
  local function add(owner, box_index)
    if owner.has_fluid_segment(box_index) then
      local id = owner.get_fluid_segment_id(box_index)
      if seen[id] then
        return
      end
      seen[id] = true
      local fluid = owner.get_fluid_segment_fluid(box_index)
      if fluid and fluid.name == air.fluid and fluid.amount > 0 then
        stores[#stores + 1] = {owner = owner, index = box_index, segment = true, fluid = fluid}
      end
    else
      local fluid = owner.get_fluid(box_index)
      if fluid and fluid.name == air.fluid and fluid.amount > 0 then
        stores[#stores + 1] = {owner = owner, index = box_index, fluid = fluid}
      end
    end
  end
  add(entity, index)
  for _, neighbour in pairs(entity.get_fluid_box_neighbours(index) or {}) do
    if neighbour.entity and neighbour.entity.valid then
      add(neighbour.entity, neighbour.index)
    end
  end
  local total = 0
  for _, store in ipairs(stores) do
    total = total + store.fluid.amount
  end
  if total <= 0 then
    return
  end
  local rise = heat / total
  for _, store in ipairs(stores) do
    local fluid = {name = air.fluid, amount = store.fluid.amount,
      temperature = math.min(air.max_temperature, store.fluid.temperature + rise)}
    if store.segment then
      store.owner.set_fluid_segment_fluid(store.index, fluid)
    else
      store.owner.set_fluid(store.index, fluid)
    end
  end
end

-- One interval of a pump: what it drew since last time comes out of its
-- chunk, and the air is warmed to the chunk's pollution. Returns the
-- pollution taken.
local function run_pump(pump)
  local state = air_states()[pump.unit_number] or {}
  air_states()[pump.unit_number] = state
  local made = made_since(pump, state)
  if made <= 0 then
    return 0
  end
  local surface, position = pump.surface, pump.position
  local level = surface.get_pollution(position)
  local drawn = drawn_temperature(surface, position)
  local taken = math.min(level, pollution.air_pollution(made, drawn))
  surface.set_pollution(position, level - taken)
  warm(pump, 1, made, drawn)
  return taken
end

-- One interval of an exchanger: what it swapped since last time went in at
-- the incoming air's temperature (sampled) and comes out at its chunk's
-- pollution; the chunk loses the difference (gains it, if the air piped in
-- was dirtier). Returns the pollution taken.
local function run_exchanger(exchanger)
  local state = air_states()[exchanger.unit_number] or {}
  air_states()[exchanger.unit_number] = state
  local made = made_since(exchanger, state)
  local incoming_amount, incoming_temperature = box(exchanger, 1)
  if incoming_amount > 0 then
    state.incoming = incoming_temperature
  end
  if made <= 0 then
    return 0
  end
  local surface, position = exchanger.surface, exchanger.position
  local level = surface.get_pollution(position)
  local drawn = drawn_temperature(surface, position)
  local taken = pollution.air_pollution(made, drawn - (state.incoming or 0))
  surface.set_pollution(position, math.max(0, level - taken))
  warm(exchanger, 2, made, drawn)
  return taken
end

-- One interval of a discharge point: the pollution it let out.
local function run_discharge(point)
  local amount, temperature = box(point, 1)
  if amount <= 0 then
    return 0
  end
  point.clear_fluid(1)
  local released = pollution.air_pollution(amount, temperature)
  if released > 0 then
    point.surface.pollute(point.position, released)
  end
  return released
end

local function run_air_machines()
  -- Pumps and exchangers first: the air they made is warmed before a
  -- discharge point can let any of it out.
  for number, entity in pairs(air_machines()) do
    if not entity.valid then
      air_machines()[number] = nil
    elseif entity.name == pollution.exchanger_name then
      run_exchanger(entity)
    elseif entity.name == pollution.pump_name then
      run_pump(entity)
    end
  end
  for _, entity in pairs(air_machines()) do
    if entity.valid and entity.name == pollution.discharge_name then
      run_discharge(entity)
    end
  end
end

-- For the engine test: one interval of an air pump, exchanger or discharge
-- point.
function pollution.run(entity)
  if entity.name == pollution.exchanger_name then
    return run_exchanger(entity)
  elseif entity.name == pollution.pump_name then
    return run_pump(entity)
  end
  return run_discharge(entity)
end

local function exchange(share)
  for number, vent in pairs(vents()) do
    if not vent.valid then
      vents()[number] = nil
    else
      local below = surface_below(vent.surface)
      if below then
        local position = vent.position
        local up, down = vent.surface.get_pollution(position), below.get_pollution(position)
        local moved = share * (up - down)
        vent.surface.set_pollution(position, up - moved)
        below.set_pollution(position, down + moved)
      end
    end
  end
end

-- Danger -----------------------------------------------------------------------
-- Pollution over 100 hurts: from nothing at 100, 2 health a second more for
-- every 100 above (4 at 300). Any chunk underground that high raises an alert.
-- The damage builds up each interval and lands every `hurt_every` intervals
-- in one hit: not a hit every second, but often enough (under the 600 ticks
-- a character waits after a hit) that health never starts to regenerate.

pollution.harmful = 100
pollution.damage_per_hundred = 2
pollution.hurt_every = 9
pollution.haze_from = 75
local alert_icon = {type = "virtual", name = "signal-skull"}

local function hurt()
  for _, player in pairs(game.connected_players) do
    local character = player.character
    if character and character.valid then
      pollution.hurt_character(character)
    end
  end
  -- Forget characters that are gone.
  for unit_number, owed in pairs(storage.ttc.pollution_owed or {}) do
    if not owed.character.valid then
      storage.ttc.pollution_owed[unit_number] = nil
    end
  end
end

local function chunk_area(chunk)
  return {{chunk.x * 32, chunk.y * 32}, {chunk.x * 32 + 32, chunk.y * 32 + 32}}
end

-- Where underground the air is dangerous: something in each such chunk for
-- an alert to point at.
local function danger_spots()
  local spots = {}
  for _, surface in pairs(game.surfaces) do
    if layers.of_surface(surface) then
      for _, chunk in pairs(tunnel.dug_chunks(surface)) do
        if surface.get_pollution(center(chunk.x, chunk.y)) > pollution.harmful then
          local found = surface.find_entities_filtered({area = chunk_area(chunk), limit = 1})[1]
          if found then
            spots[#spots + 1] = found
          end
        end
      end
    end
  end
  return spots
end

local function alert()
  local spots = danger_spots()
  for _, player in pairs(game.connected_players) do
    player.remove_alert({type = defines.alert_type.custom, icon = alert_icon})
    for _, spot in ipairs(spots) do
      player.add_custom_alert(spot, alert_icon, {"ttc.pollution-dangerous"}, true)
    end
  end
end

-- The haze a chunk at `level` pollution gets each interval: which smoke and
-- how many puffs. Barely there from `haze_from` to harmful (1-2 faint
-- puffs), then clearly thick from harmful on (3 puffs), one more for every
-- 25 above, up to 12 (at 325).
function pollution.haze_puffs(level)
  if level <= pollution.haze_from then
    return nil, 0
  elseif level <= pollution.harmful then
    local share = (level - pollution.haze_from) / (pollution.harmful - pollution.haze_from)
    return "ttc-pollution-haze-faint", 1 + math.floor(share * 1.99)
  end
  return "ttc-pollution-haze", math.min(12, 3 + math.floor((level - pollution.harmful) / 25))
end

-- A brownish haze drifting over polluted ground near players, thicker the
-- more pollution there is.
local function haze()
  local done = {}
  for _, player in pairs(game.connected_players) do
    local surface = player.surface
    local cx, cy = math.floor(player.position.x / 32), math.floor(player.position.y / 32)
    for x = cx - 2, cx + 2 do
      for y = cy - 2, cy + 2 do
        local key = surface.index .. ":" .. x .. "," .. y
        local level = not done[key] and surface.get_pollution(center(x, y)) or 0
        done[key] = true
        if level > pollution.haze_from then
          local name, puffs = pollution.haze_puffs(level)
          for _ = 1, puffs * 2 do
            local position = {x = x * 32 + math.random() * 32, y = y * 32 + math.random() * 32}
            if puffs > 0 and surface.get_tile(position).name ~= tunnel.void_tile then
              surface.create_trivial_smoke({name = name, position = position})
              puffs = puffs - 1
            end
          end
        end
      end
    end
  end
end

-- Ground can be opened by other means than digging (other mods, scenarios):
-- the dug chunks are looked for again now and then.
local rescan_every = 30

function pollution.tick()
  local seconds = pollution.interval / 60
  exchange(pollution.vent_share * seconds)
  stairs(pollution.stairs_share * seconds)
  run_air_machines()
  read_monitors()
  hurt()
  alert()
  haze()
  storage.ttc.pollution_ticks = (storage.ttc.pollution_ticks or 0) + 1
  local rescan = storage.ttc.pollution_ticks % rescan_every == 0
  for _, surface in pairs(game.surfaces) do
    if layers.of_surface(surface) then
      if rescan then
        tunnel.scan_dug_chunks(surface)
      end
      contain(surface)
    end
  end
end

-- One interval's worth of the air where a character stands.
local function breath(character)
  local level = character.surface.get_pollution(character.position)
  if level <= pollution.harmful then
    return 0
  end
  return (level - pollution.harmful) / 100 * pollution.damage_per_hundred * pollution.interval / 60
end

-- One interval for a character (the engine test has no players): adds up
-- what the air does to it, and every `hurt_every` intervals deals it. The
-- damage it took this interval.
function pollution.hurt_character(character)
  storage.ttc.pollution_owed = storage.ttc.pollution_owed or {}
  local all = storage.ttc.pollution_owed
  local owed = all[character.unit_number]
  if not owed then
    owed = {character = character, damage = 0, intervals = 0}
    all[character.unit_number] = owed
  end
  owed.damage = owed.damage + breath(character)
  owed.intervals = owed.intervals + 1
  if owed.intervals < pollution.hurt_every then
    return 0
  end
  local damage = owed.damage
  owed.damage, owed.intervals = 0, 0
  if damage > 0 then
    character.damage(damage, "neutral", "ttc-pollution")
  end
  return damage
end

-- Saves from before: find the dug chunks, and bring back what had spread
-- into the rock further out to the nearest of them.
-- Saves from when tunnels opened onto the base game's ground (which absorbs
-- pollution): the floors' own ground in its place.
local function replace_ground(surface)
  local layer = layers.of_surface(surface)
  storage.ttc.ground_replaced = storage.ttc.ground_replaced or {}
  if not layer or storage.ttc.ground_replaced[surface.index] then
    return
  end
  storage.ttc.ground_replaced[surface.index] = true
  local tiles = {}
  for _, tile in pairs(surface.find_tiles_filtered({name = layer.tunnel_look})) do
    tiles[#tiles + 1] = {name = layer.tunnel_tile, position = tile.position}
  end
  if #tiles > 0 then
    surface.set_tiles(tiles, false, false, false, false)
  end
end

function pollution.initialize()
  for _, surface in pairs(game.surfaces) do
    replace_ground(surface)
    for _, vent in pairs(surface.find_entities_filtered({name = pollution.vent_name})) do
      vents()[vent.unit_number] = vent
    end
    for _, machine in pairs(surface.find_entities_filtered({name = {pollution.exchanger_name,
      pollution.discharge_name, pollution.pump_name}})) do
      air_machines()[machine.unit_number] = machine
    end
  end
  storage.ttc.pollution_contained = storage.ttc.pollution_contained or {}
  for _, surface in pairs(game.surfaces) do
    if layers.of_surface(surface) and not storage.ttc.pollution_contained[surface.index] then
      storage.ttc.pollution_contained[surface.index] = true
      tunnel.scan_dug_chunks(surface)
      local dug = tunnel.dug_chunks(surface)
      if next(dug) then
        for chunk in surface.get_chunks() do
          local position = center(chunk.x, chunk.y)
          local amount = not dug[chunk.x .. "," .. chunk.y] and surface.get_pollution(position) or 0
          if amount > 0 then
            local nearest, best
            for _, candidate in pairs(dug) do
              local distance = (candidate.x - chunk.x) ^ 2 + (candidate.y - chunk.y) ^ 2
              if not best or distance < best then
                nearest, best = candidate, distance
              end
            end
            surface.set_pollution(position, 0)
            local target = center(nearest.x, nearest.y)
            surface.set_pollution(target, surface.get_pollution(target) + amount)
          end
        end
      end
    end
  end
end

return pollution
