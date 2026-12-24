-- Core drill and shafts. A core drill wears out drill heads like a tunnel bore
-- (runtime/wear.lua), digging the shaft to the floor below one hit at a time;
-- each hit brings up the shaft's drops. When the shaft is deep enough it breaks
-- through: the drill's site becomes a pit with stairs going down along two of
-- its rims (shaft top), the floor below gets a small landing platform where the
-- same stairs arrive (shaft bottom), and the drill moves down onto the landing
-- with everything in it, ready to dig the next, harder shaft.
--
-- Players travel by walking along the stairs: down to their low end on a shaft
-- top to descend, up to their high end on a shaft bottom to ascend.
local shaft_config = require("shared.shaft")
local holes = require("runtime.holes")
local layers = require("runtime.layers")
local research = require("runtime.research")
local tunnel = require("runtime.tunnel")
local veins = require("runtime.veins")
local wear = require("runtime.wear")
local signals = require("runtime.signals")
local entity_settings = require("runtime.entity_settings")

local drill_name = shaft_config.drill_name
local half = shaft_config.size / 2
local teleport_cooldown = 35

-- Shaft entity name -> {top = is a top, axis = stair axis}.
local shaft_kinds = {}
local shaft_names = {}
for _, axis in ipairs(shaft_config.axes) do
  shaft_kinds[shaft_config.top_name(axis)] = {top = true, axis = axis}
  shaft_kinds[shaft_config.bottom_name(axis)] = {top = false, axis = axis}
end
for name in pairs(shaft_kinds) do
  shaft_names[#shaft_names + 1] = name
end

local shaft = {}

-- Circuit network ---------------------------------------------------------------
-- What a wired core drill can put on its wires (the depth panel's options),
-- through a hidden combinator (runtime/signals.lua): its inputs (drill heads,
-- waiting ones too, and fuel), its outputs (the shaft's drops in it), the
-- hits dug into the shaft so far and the hits left to the floor below.
shaft.circuit_options = {"read_inputs", "read_outputs", "read_hits_done", "read_hits_left"}
shaft.hits_done_signal = {type = "virtual", name = "signal-D"}
shaft.hits_left_signal = {type = "virtual", name = "signal-H"}

local function add_contents(totals, contents)
  for _, item in ipairs(contents) do
    totals[item.name] = (totals[item.name] or 0) + item.count
  end
end

function shaft.output_signals(state)
  local drill = state.entity
  if not (drill and drill.valid) then
    return
  end
  local outputs = {}
  local items = {}
  if state.read_inputs then
    add_contents(items, drill.get_inventory(defines.inventory.crafter_input).get_contents())
    add_contents(items, drill.get_fuel_inventory().get_contents())
    add_contents(items, state.waiting_heads or {})
  end
  if state.read_outputs then
    add_contents(items, drill.get_output_inventory().get_contents())
  end
  local names = {}
  for name in pairs(items) do
    names[#names + 1] = name
  end
  table.sort(names)
  for _, name in ipairs(names) do
    outputs[#outputs + 1] = {{type = "item", name = name}, items[name]}
  end
  local below = layers.below(drill.surface)
  local hits = math.floor(state.hits or 0)
  if state.read_hits_done and below then
    outputs[#outputs + 1] = {shaft.hits_done_signal, hits}
  end
  if state.read_hits_left and below then
    outputs[#outputs + 1] = {shaft.hits_left_signal, math.max(0, below.shaft.hits - hits)}
  end
  -- Another list of signals than last time: emptied first, so none is
  -- left behind or asked into a slot another still holds.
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

local function drills()
  storage.ttc.core_drills = storage.ttc.core_drills or {}
  return storage.ttc.core_drills
end

-- Shaft links by "<surface index>:<x>:<y>": `down` is where a shaft top
-- there leads, `up` where a shaft bottom there leads. A floor's landing and
-- its next shaft share a spot, so one spot can have both.
local links_version = 2

local function links()
  storage.ttc.shafts = storage.ttc.shafts or {}
  return storage.ttc.shafts
end

local function link_key(surface, position)
  return surface.index .. ":" .. position.x .. ":" .. position.y
end

local function link(surface, position)
  local key = link_key(surface, position)
  links()[key] = links()[key] or {}
  return links()[key]
end

local function connect(upper, lower, position)
  link(upper, position).down = lower.index
  link(lower, position).up = upper.index
end

-- Rebuilds every link from the shaft tops on the map: each shaft has one,
-- on the floor it was dug from.
local function rebuild_links()
  storage.ttc.shafts = {}
  local top_names = {}
  for _, axis in ipairs(shaft_config.axes) do
    top_names[#top_names + 1] = shaft_config.top_name(axis)
  end
  for _, surface in pairs(game.surfaces) do
    local below = layers.below(surface)
    local lower = below and game.surfaces[below.surface_name]
    if lower then
      for _, top in pairs(surface.find_entities_filtered({name = top_names})) do
        connect(surface, lower, top.position)
      end
    end
  end
  storage.ttc.shaft_links_version = links_version
end

local function set_status(entity, status_key, diode, ...)
  entity.disabled_by_script = diode == defines.entity_status_diode.red
  entity.custom_status = status_key and {
    diode = diode,
    label = {"ttc-status." .. status_key, ...}
  } or nil
end

-- Loaders ------------------------------------------------------------------

-- A loader in the middle of each side of the drill without stairs: across
-- the axis of the shaft that reached its floor (on the starting surface,
-- across the "we" axis). Inputs at first, feeding the drill its heads and
-- fuel; a player may turn them to empty it, far faster than inserters could.
-- Off unless "Use loaders" is ticked in the depth panel.
-- Red, so the drill's output isn't held up.
local loader_name = require("shared.bore").fast_loader_entity

local function loader_spots(drill)
  local _, index = layers.of_surface(drill.surface)
  local axis = shaft_config.axis(index or 0)
  local position = drill.position
  local reach = math.floor(shaft_config.size / 2)
  local spots = {}
  for _, side in ipairs({-1, 1}) do
    if axis == "ns" then
      spots[#spots + 1] = {
        position = {x = position.x + side * reach, y = position.y},
        -- Facing the drill: an input loader's belt runs into it.
        direction = side > 0 and defines.direction.west or defines.direction.east
      }
    else
      spots[#spots + 1] = {
        position = {x = position.x, y = position.y + side * reach},
        direction = side > 0 and defines.direction.north or defines.direction.south
      }
    end
  end
  return spots
end

-- Creates the loaders that are missing, where there's room: like a bore's,
-- one appears once its spot is dug out (and free).
local destroy_loaders

local function attach_loaders(state)
  if not state.use_loaders then
    if state.loaders and next(state.loaders) then
      destroy_loaders(state)
    end
    return
  end
  local drill = state.entity
  local surface = drill.surface
  state.loaders = state.loaders or {}
  for index, spot in ipairs(loader_spots(drill)) do
    local loader = state.loaders[index]
    -- Saves from when the drill used the base game's loader get the mod's.
    if loader and loader.valid and loader.name ~= loader_name then
      loader.destroy()
    end
    if not (loader and loader.valid) then
      local placed = {name = loader_name, position = spot.position, direction = spot.direction, force = drill.force}
      loader = nil
      if surface.can_place_entity(placed) then
        placed.type = "input"
        loader = surface.create_entity(placed)
        loader.destructible = false
        loader.minable_flag = false
      end
      state.loaders[index] = loader
    end
  end
end

-- Removes the drill's loaders. What's on them goes into `into` (item name ->
-- count) when given, else onto the ground.
function destroy_loaders(state, into)
  for _, loader in pairs(state.loaders or {}) do
    if loader.valid then
      for line = 1, loader.get_max_transport_line_index() do
        for _, item in pairs(loader.get_transport_line(line).get_contents()) do
          if into then
            into[item.name] = (into[item.name] or 0) + item.count
          else
            loader.surface.spill_item_stack({position = loader.position, stack = item, allow_belts = false})
          end
        end
      end
      loader.destroy()
    end
  end
  state.loaders = {}
end

function shaft.register(entity)
  local state = wear.new_state(entity)
  state.entity = entity
  state.hits = 0
  state.full_hits = true
  state.use_loaders = false
  drills()[entity.unit_number] = state
  attach_loaders(state)
  return state
end

-- buffer: the mined-entity buffer, if any, which takes heads still waiting
-- to go in (else they are spilled).
function shaft.unregister(entity, buffer)
  local state = drills()[entity.unit_number]
  if state then
    destroy_loaders(state)
    signals.remove(state)
    for _, item in ipairs(state.waiting_heads or {}) do
      local moved = buffer and buffer.insert(item) or 0
      if moved < item.count then
        entity.surface.spill_item_stack({position = entity.position,
          stack = {name = item.name, count = item.count - moved, quality = item.quality}, allow_belts = false})
      end
    end
  end
  drills()[entity.unit_number] = nil
end

local shaft_entity_names = {}
for _, axis in ipairs(shaft_config.axes) do
  shaft_entity_names[shaft_config.top_name(axis)] = true
  shaft_entity_names[shaft_config.bottom_name(axis)] = true
  shaft_entity_names[shaft_config.stair_blocker_name(axis)] = true
end

-- Clears the square of `size` tiles around `position` for a shaft: whatever
-- was built there is mined (with the usual events, so bores and chutes clean
-- up) and dropped on the ground beside it with its contents; trees and rocks
-- are cleared away and players moved aside. Tunnel walls and shafts stay.
local function clear_site(surface, position, size)
  local half_size = size / 2
  local beside = {x = position.x, y = position.y + half_size + 1}
  local dropped = game.create_inventory(64)
  for _, entity in pairs(surface.find_entities_filtered({
    area = {{position.x - half_size, position.y - half_size}, {position.x + half_size, position.y + half_size}}
  })) do
    if entity.valid and not shaft_entity_names[entity.name]
      and not tunnel.is_wall(entity) and entity.type ~= "resource" then
      if entity.type == "character" then
        local target = surface.find_non_colliding_position("character", beside, 10, 0.5)
        if target then
          entity.teleport(target)
        end
      elseif entity.type == "item-entity" then
        entity.teleport(surface.find_non_colliding_position("item-on-ground", beside, 10, 0.5) or beside)
      elseif entity.force.name == "neutral"
        or not entity.mine({inventory = dropped, force = true, ignore_minable = true}) then
        -- Trees and rocks are simply cleared away.
        entity.destroy({raise_destroy = true})
      end
    end
  end
  for _, item in ipairs(dropped.get_contents()) do
    surface.spill_item_stack({
      position = beside,
      stack = {name = item.name, count = item.count, quality = item.quality},
      allow_belts = false
    })
  end
  dropped.destroy()
end

-- A pit's 5x5 becomes holes onto the landing below (runtime/holes.lua), with
-- a fence along each side the stairs run on: those sides lead down the
-- stairs. On the surface the other two lead straight into the hole; on a
-- floor they're where the stairs up from the landing arrive, so they're
-- fenced too.
local fence_colour = {r = 0.55, g = 0.45, b = 0.3}
local pit_reach = 2

local function fence_pit(surface, position, axis)
  local name = shaft_config.fence_name(axis)
  local edge = pit_reach + 0.5
  for _, side in ipairs({-1, 1}) do
    local spot = axis == "ns" and {x = position.x, y = position.y + side * edge}
      or {x = position.x + side * edge, y = position.y}
    if not surface.find_entity(name, spot) then
      local fence = surface.create_entity({name = name, position = spot})
      local from = axis == "ns" and {-edge, 0} or {0, -edge}
      local to = axis == "ns" and {edge, 0} or {0, edge}
      rendering.draw_line({color = fence_colour, width = 4, from = {entity = fence, offset = from},
        to = {entity = fence, offset = to}, surface = surface})
      for step = 0, 5 do
        local offset = axis == "ns" and {-edge + step, 0} or {0, -edge + step}
        rendering.draw_circle({color = fence_colour, radius = 0.08, filled = true,
          target = {entity = fence, offset = offset}, surface = surface})
      end
    end
  end
end

local function open_pit(surface, position, axis)
  local tiles = {}
  for dx = -pit_reach, pit_reach do
    for dy = -pit_reach, pit_reach do
      tiles[#tiles + 1] = {x = position.x + dx, y = position.y + dy}
    end
  end
  holes.open(surface, tiles)
  fence_pit(surface, position, axis)
  if layers.of_surface(surface) then
    fence_pit(surface, position, axis == "ns" and "we" or "ns")
  end
end

-- The strips that keep buildings off a shaft's stairs.
local function block_stairs(surface, position, axis)
  local name = shaft_config.stair_blocker_name(axis)
  for _, stair in ipairs(shaft_config.stairs[axis]) do
    local middle = {
      x = position.x + (stair.high.x + stair.low.x) / 2,
      y = position.y + (stair.high.y + stair.low.y) / 2
    }
    if not surface.find_entity(name, middle) then
      surface.create_entity({name = name, position = middle})
    end
  end
end

-- Tile offsets from a shaft's centre tile: the drill's 5x5, plus for each
-- stairway its 5-tile strip and `platform_margin` rows beyond it, as wide as
-- the drill. The other two sides stay rock, so each side is reached by its
-- own stairs.
local function landing_tiles(axis)
  local offsets = {}
  for x = -2, 2 do
    for y = -2, 2 do
      offsets[#offsets + 1] = {x = x, y = y}
    end
  end
  local outer = 3 + shaft_config.platform_margin
  for across = -2, 2 do
    for along = 3, outer do
      for _, side in ipairs({-1, 1}) do
        if axis == "ns" then
          offsets[#offsets + 1] = {x = across, y = side * along}
        else
          offsets[#offsets + 1] = {x = side * along, y = across}
        end
      end
    end
  end
  return offsets
end

local function open_tiles(surface, position, offsets, tile)
  local positions = {}
  for _, offset in ipairs(offsets) do
    positions[#positions + 1] = {x = position.x + offset.x, y = position.y + offset.y}
  end
  tunnel.open(surface, positions, tile)
end

-- Saves from before pits were holes get their holes and fences once, and
-- from before floors' pits were fenced all round, their fences.
local function ensure_pit_holes()
  if storage.ttc.pit_holes and storage.ttc.pit_fenced_round then
    return
  end
  storage.ttc.pit_holes = true
  storage.ttc.pit_fenced_round = true
  for _, axis in ipairs(shaft_config.axes) do
    for _, surface in pairs(game.surfaces) do
      for _, top in pairs(surface.find_entities_filtered({name = shaft_config.top_name(axis)})) do
        open_pit(surface, top.position, axis)
      end
    end
  end
end

-- Saves from before stairs kept buildings off get their blockers once.
local function ensure_stair_blockers()
  if storage.ttc.stair_blockers then
    return
  end
  storage.ttc.stair_blockers = true
  local kinds = {}
  for _, axis in ipairs(shaft_config.axes) do
    kinds[shaft_config.top_name(axis)] = axis
    kinds[shaft_config.bottom_name(axis)] = axis
  end
  local names = {}
  for name in pairs(kinds) do
    names[#names + 1] = name
  end
  for _, surface in pairs(game.surfaces) do
    for _, entity in pairs(surface.find_entities_filtered({name = names})) do
      block_stairs(surface, entity.position, kinds[entity.name])
    end
  end
end

-- The landing opens with plain wall all round: the first ring of rock is
-- never a vein, so the new floor's veins aren't on show from the start.
local function open_landing(surface, position, layer, axis)
  local offsets = landing_tiles(axis)
  local open, ring = {}, {}
  for _, offset in ipairs(offsets) do
    open[offset.x .. "," .. offset.y] = true
  end
  for _, offset in ipairs(offsets) do
    for dx = -1, 1 do
      for dy = -1, 1 do
        local key = (offset.x + dx) .. "," .. (offset.y + dy)
        if not open[key] then
          open[key] = true
          ring[#ring + 1] = {x = position.x + offset.x + dx, y = position.y + offset.y + dy}
        end
      end
    end
  end
  veins.make_plain(surface, ring)
  open_tiles(surface, position, offsets, layer.tunnel_tile)
  local name = shaft_config.bottom_name(axis)
  if not surface.find_entity(name, position) then
    surface.create_entity({name = name, position = position})
  end
  block_stairs(surface, position, axis)
end

-- On a floor, the next shaft's stairs are cut into the rock beside its pit,
-- one tile longer at each end so they join the ground around them.
local function open_pit_stairs(surface, position, axis)
  local layer = layers.of_surface(surface)
  if layer then
    local offsets = {}
    for _, stair in ipairs(shaft_config.stairs[axis]) do
      local steps = math.abs(stair.low.x - stair.high.x) + math.abs(stair.low.y - stair.high.y)
      for step = -1, steps + 1 do
        local t = step / steps
        offsets[#offsets + 1] = {
          x = stair.high.x + (stair.low.x - stair.high.x) * t,
          y = stair.high.y + (stair.low.y - stair.high.y) * t
        }
      end
    end
    open_tiles(surface, position, offsets, layer.tunnel_tile)
  end
end

local function break_through(state, below, below_index)
  local drill = state.entity
  local surface, force = drill.surface, drill.force
  local position = {x = drill.position.x, y = drill.position.y}
  local lower = layers.surface(below)
  local axis = shaft_config.axis(below_index)

  open_landing(lower, position, below, axis)
  clear_site(lower, position, shaft_config.size)
  if not lower.can_place_entity({name = drill_name, position = position, force = force}) then
    return false
  end

  -- Everything moves down: the heads (the one being worn keeps its wear),
  -- the shaft's drops and the fuel.
  local heads = drill.get_inventory(defines.inventory.crafter_input).get_contents()
  local current = drill.get_recipe()
  local worn
  if current and drill.is_crafting() then
    worn = {name = current.ingredients[1].name, recipe = current.name, progress = drill.crafting_progress}
  end
  for _, item in ipairs(state.waiting_heads or {}) do
    heads[#heads + 1] = item
  end
  state.waiting_heads = nil
  local pending = state.pending
  for _, item in ipairs(drill.get_output_inventory().get_contents()) do
    pending[item.name] = (pending[item.name] or 0) + item.count
  end
  -- So does what's on its loaders.
  destroy_loaders(state, pending)
  local fuel = drill.get_fuel_inventory().get_contents()
  local burner = drill.burner
  local burning = burner.currently_burning
  local remaining = burner.remaining_burning_fuel
  local health = drill.health

  shaft.unregister(drill)
  drill.destroy()
  clear_site(surface, position, shaft_config.size)
  open_pit_stairs(surface, position, axis)
  surface.create_entity({name = shaft_config.top_name(axis), position = position})
  block_stairs(surface, position, axis)
  open_pit(surface, position, axis)

  local moved = lower.create_entity({name = drill_name, position = position, force = force})
  moved.health = health
  for _, item in ipairs(fuel) do
    moved.get_fuel_inventory().insert(item)
  end
  if burning then
    moved.burner.currently_burning = burning
    moved.burner.remaining_burning_fuel = remaining
  end
  -- The worn head goes in first, to be dug with again; the others wait for
  -- the slot if they are another kind.
  local input = moved.get_inventory(defines.inventory.crafter_input)
  if worn then
    input.insert({name = worn.name, count = 1})
  end
  local waiting = {}
  for _, item in ipairs(heads) do
    local inserted = input.insert(item)
    if inserted < item.count then
      waiting[#waiting + 1] = {name = item.name, count = item.count - inserted, quality = item.quality}
    end
  end
  -- The output only takes drops once the drill digs again.
  local moved_state = shaft.register(moved)
  moved_state.pending = pending
  moved_state.waiting_heads = waiting[1] and waiting or nil
  moved_state.worn_head = worn
  -- It keeps its loader and circuit settings on the new floor.
  moved_state.use_loaders = state.use_loaders
  for _, key in ipairs(shaft.circuit_options) do
    moved_state[key] = state[key]
  end
  attach_loaders(moved_state)

  connect(surface, lower, position)
  for _, technology in ipairs(below.reached_unlocks or {}) do
    research.unlock(force, technology)
  end
  force.print({"ttc.shaft-reached", {"ttc-layer-name." .. below.name}})
  -- A hint at the ground the next shaft has to go through.
  force.print({"ttc-ground-below." .. below.name})
  return true
end

-- Draws the fluid for the hits just dealt, and any still owed. Returns
-- whether it has all it needs; else the drill stops until more comes in.
-- (A crafting machine's fluid input can't be given a filter: piped the wrong
-- fluid, it just goes on needing the right one.)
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
  attach_loaders(state)
  local below, below_index = layers.below(drill.surface)
  if not below then
    set_status(drill, "deepest-layer", defines.entity_status_diode.red)
    return
  end

  local _, floor = layers.of_surface(drill.surface)
  -- Heads brought down from the floor above: the one that was being worn
  -- gets its wear back as soon as it is dug with again (that wear was dealt
  -- above, so it deals no hits here), and the rest go in as there's room.
  if state.worn_head and drill.is_crafting() then
    local recipe = drill.get_recipe()
    if recipe and recipe.name == state.worn_head.recipe then
      drill.crafting_progress = state.worn_head.progress
      wear.update(state, drill, shaft_config.recipe_heads, floor or 0)
    end
    state.worn_head = nil
  end
  if state.waiting_heads then
    local input = drill.get_inventory(defines.inventory.crafter_input)
    for index = #state.waiting_heads, 1, -1 do
      local item = state.waiting_heads[index]
      item.count = item.count - input.insert(item)
      if item.count <= 0 then
        table.remove(state.waiting_heads, index)
      end
    end
    state.waiting_heads = state.waiting_heads[1] and state.waiting_heads or nil
  end
  local fluid = below.shaft.fluid
  local dealt, whole = wear.update(state, drill, shaft_config.recipe_heads, floor or 0)
  state.hits = state.hits + dealt
  if whole > 0 then
    wear.roll(state, below.shaft.drops, whole)
  end
  if not wear.deliver(state, drill) and drill.get_recipe() then
    set_status(drill, "output-full", defines.entity_status_diode.red)
    return
  end
  -- Out of the shaft's fluid: stops (a moment's worth may be owed) until
  -- more is piped in.
  if fluid and not draw_fluid(state, drill, fluid, dealt) then
    set_status(drill, "needs-fluid", defines.entity_status_diode.red, "[fluid=" .. fluid.name .. "]",
      {"fluid-name." .. fluid.name})
    return
  end

  for _, unlock in ipairs(below.shaft.unlocks or {}) do
    if state.hits >= unlock.progress * below.shaft.hits and research.unlock(drill.force, unlock.technology) then
      drill.force.print({unlock.message})
    end
  end

  if state.hits + 0.001 >= below.shaft.hits then
    if not break_through(state, below, below_index) then
      set_status(drill, "landing-blocked", defines.entity_status_diode.red)
    end
    return
  end

  if drill.status == defines.entity_status.working then
    set_status(drill, "shaft-progress", defines.entity_status_diode.green,
      math.floor(state.hits), below.shaft.hits, {"ttc-layer-name." .. below.name})
  else
    set_status(drill, nil)
  end
end

-- Depth bar ------------------------------------------------------------------

-- A panel beside the core drill's window: the crafting bar there is the drill
-- head's wear, so the shaft's depth gets its own bar.
-- (Its circuit options are below: shaft.output_signals.)
local depth_frame = "ttc-core-drill-depth"

-- The panel stays in the player's GUI between saves: bump this whenever what
-- it holds changes, so panels built by an older version are built anew.
local depth_panel_version = 3

local function depth_panel(player)
  local frame = player.gui.relative[depth_frame]
  if frame and frame.tags.version ~= depth_panel_version then
    frame.destroy()
    frame = nil
  end
  if not frame then
    frame = player.gui.relative.add({
      type = "frame",
      name = depth_frame,
      caption = {"ttc.shaft-depth-title"},
      direction = "vertical",
      anchor = {
        gui = defines.relative_gui_type.furnace_gui,
        position = defines.relative_gui_position.right,
        name = drill_name
      },
      tags = {version = depth_panel_version}
    })
    frame.add({type = "label", name = "depth"})
    frame.add({type = "progressbar", name = "bar"}).style.width = 220
    frame.add({type = "line"})
    frame.add({type = "checkbox", name = "ttc-core-drill-use-loaders", state = false,
      caption = {"ttc.bore-use-loaders"}})
    local circuit = frame.add({type = "flow", name = "circuit", direction = "vertical"})
    circuit.add({type = "line"})
    circuit.add({type = "label", caption = {"ttc.bore-circuit-title"}, style = "caption_label"})
    for _, option in ipairs(shaft.circuit_options) do
      circuit.add({type = "checkbox", name = "ttc-core-drill-" .. option:gsub("_", "-"), state = false,
        caption = {"ttc.core-drill-" .. option:gsub("_", "-")}, tags = {setting = option}})
    end
  end
  return frame
end

local function show_depth(player, drill)
  local frame = depth_panel(player)
  local state = drills()[drill.unit_number]
  frame["ttc-core-drill-use-loaders"].state = state and state.use_loaders or false
  -- Its circuit options once it's wired.
  frame.circuit.visible = state ~= nil and signals.wired(drill)
  for _, option in ipairs(shaft.circuit_options) do
    frame.circuit["ttc-core-drill-" .. option:gsub("_", "-")].state = state and state[option] or false
  end
  local below = layers.below(drill.surface)
  if not (state and below) then
    frame.depth.caption = {"ttc-status.deepest-layer"}
    frame.bar.value = 0
    return
  end
  frame.depth.caption = {"ttc.shaft-depth", math.floor(state.hits), below.shaft.hits, {"ttc-layer-name." .. below.name}}
  frame.bar.value = math.min(1, state.hits / below.shaft.hits)
end

function shaft.on_gui_opened(event)
  local entity = event.entity
  if entity and entity.valid and entity.name == drill_name then
    show_depth(game.get_player(event.player_index), entity)
  end
end

-- What the depth panel sets: use_loaders and the circuit options. For
-- scenarios and the engine test too.
function shaft.set_options(unit_number, options)
  local state = drills()[unit_number]
  if not state then
    return
  end
  if options.use_loaders ~= nil then
    state.use_loaders = options.use_loaders
    attach_loaders(state)
  end
  for _, key in ipairs(shaft.circuit_options) do
    if options[key] ~= nil then
      state[key] = options[key]
    end
  end
  shaft.output_signals(state)
end

function shaft.on_gui_changed(event)
  local element = event.element
  if not (element.valid and element.name:find("^ttc%-core%-drill%-")) then
    return
  end
  local player = game.get_player(event.player_index)
  local opened = player.opened
  if player.opened_gui_type == defines.gui_type.entity and opened and opened.valid and opened.name == drill_name then
    if element.name == "ttc-core-drill-use-loaders" then
      shaft.set_options(opened.unit_number, {use_loaders = element.state})
    elseif element.tags.setting then
      shaft.set_options(opened.unit_number, {[element.tags.setting] = element.state})
    end
  end
end

-- Settings live on in copy-paste and blueprints (runtime/entity_settings.lua).
entity_settings.register("ttc_core_drill", {
  names = {drill_name},
  keys = {
    use_loaders = entity_settings.boolean,
    read_inputs = entity_settings.boolean,
    read_outputs = entity_settings.boolean,
    read_hits_done = entity_settings.boolean,
    read_hits_left = entity_settings.boolean
  },
  get = function(entity)
    local state = drills()[entity.unit_number]
    if not state then
      return nil
    end
    local settings = {use_loaders = state.use_loaders}
    for _, key in ipairs(shaft.circuit_options) do
      settings[key] = state[key]
    end
    return settings
  end,
  set = function(entity, settings)
    shaft.set_options(entity.unit_number, settings)
  end
})

local function refresh_depth_panels()
  for _, player in pairs(game.connected_players) do
    local opened = player.opened
    if player.opened_gui_type == defines.gui_type.entity and opened and opened.valid and opened.name == drill_name then
      show_depth(player, opened)
    end
  end
end

-- Saves from before links were kept per direction get theirs rebuilt.
local function ensure_links()
  if storage.ttc.shaft_links_version ~= links_version then
    rebuild_links()
  end
end

-- A loader turned to take items in feeds the drill: drill heads into its
-- input as usual (the game does that), anything else into its output, so
-- what comes in on one side goes out on the other.
local head_items = {}
for _, head in pairs(require("shared.bore").heads) do
  head_items[head.item] = true
end

function shaft.feed_back()
  for _, state in pairs(drills()) do
    local drill = state.entity
    if drill.valid and state.loaders then
      local output
      for _, loader in pairs(state.loaders) do
        if loader.valid and loader.loader_type == "input" then
          output = output or drill.get_output_inventory()
          for line = 1, loader.get_max_transport_line_index() do
            local transport_line = loader.get_transport_line(line)
            for _, item in pairs(transport_line.get_contents()) do
              if not head_items[item.name] then
                local moved = output.insert(item)
                if moved > 0 then
                  transport_line.remove_item({name = item.name, count = moved, quality = item.quality})
                end
              end
            end
          end
        end
      end
    end
  end
end

function shaft.tick()
  ensure_links()
  ensure_stair_blockers()
  ensure_pit_holes()
  -- Over a copy: a drill breaking through registers itself again on the floor
  -- below, and a table can't gain keys while pairs() walks it.
  local states = {}
  for unit_number, state in pairs(drills()) do
    states[unit_number] = state
  end
  for unit_number, state in pairs(states) do
    if drills()[unit_number] ~= state then
      -- Gone since the copy was taken.
    elseif state.entity.valid then
      update(state)
      -- Gone if it broke through (the drill below has a state of its own).
      if state.entity.valid then
        shaft.output_signals(state)
      end
    else
      destroy_loaders(state)
      drills()[unit_number] = nil
    end
  end
  refresh_depth_panels()
end

function shaft.rescan()
  local known = drills()
  for unit_number, state in pairs(known) do
    if not (state.entity and state.entity.valid) then
      known[unit_number] = nil
    elseif state.use_loaders == nil then
      -- Saves from before the option: a drill that has loaders keeps them.
      local has_loaders = false
      for _, loader in pairs(state.loaders or {}) do
        has_loaders = has_loaders or loader.valid
      end
      state.use_loaders = has_loaders
    end
    if state.entity and state.entity.valid and not state.full_hits then
      -- Saves from when a head lasted a fifth of its hits and shafts were a
      -- fifth as deep.
      state.full_hits = true
      for _, key in ipairs({"hits", "dealt", "total", "paid"}) do
        state[key] = state[key] * 5
      end
    end
  end
  for _, surface in pairs(game.surfaces) do
    for _, entity in pairs(surface.find_entities_filtered({name = drill_name})) do
      if not known[entity.unit_number] then
        shaft.register(entity)
      end
    end
  end
end

-- Travel ---------------------------------------------------------------------

local function sign(value)
  return value > 0 and 1 or value < 0 and -1 or 0
end

local function walk_vector(direction)
  local angle = direction / 16 * 2 * math.pi
  return {x = math.sin(angle), y = -math.cos(angle)}
end

-- Where walking in `direction` at `position` on `surface` takes a player:
-- returns the target surface and position, or nil. Walking down a top's
-- stairs past their middle, or up a bottom's, leads to the middle of the same
-- stairs on the other floor, where the player carries on the same way.
function shaft.travel_target(surface, position, direction)
  local walk = walk_vector(direction)
  for _, entity in pairs(surface.find_entities_filtered({
    name = shaft_names,
    position = position,
    radius = half + 1
  })) do
    local kind = shaft_kinds[entity.name]
    local entry = links()[link_key(surface, entity.position)] or {}
    local index = kind.top and entry.down or entry.up
    local other = index and game.surfaces[index]
    if other then
      local center = entity.position
      for _, stair in ipairs(shaft_config.stairs[kind.axis]) do
        -- u runs down the stairs, n across them.
        local u = {x = sign(stair.low.x - stair.high.x), y = sign(stair.low.y - stair.high.y)}
        local n = {x = u.y, y = -u.x}
        local length = math.abs(stair.low.x - stair.high.x) + math.abs(stair.low.y - stair.high.y)
        local dx = position.x - center.x - stair.high.x
        local dy = position.y - center.y - stair.high.y
        local along = dx * u.x + dy * u.y
        local across = dx * n.x + dy * n.y
        local heading = walk.x * u.x + walk.y * u.y
        if math.abs(across) <= 0.5 then
          local half_way = length / 2
          local middle = {
            x = center.x + (stair.high.x + stair.low.x) / 2 + n.x * across,
            y = center.y + (stair.high.y + stair.low.y) / 2 + n.y * across
          }
          if kind.top and heading > 0.5 and along >= half_way and along <= length + 0.7 then
            return other, middle
          elseif not kind.top and heading < -0.5 and along <= half_way and along >= -0.7 then
            return other, middle
          end
        end
      end
    end
  end
end

local function check_player(player)
  local walking = player.walking_state
  if not walking.walking or not player.character
    or game.tick - (storage.ttc.last_teleport[player.index] or 0) < teleport_cooldown then
    return
  end

  local surface, position = shaft.travel_target(player.surface, player.position, walking.direction)
  if not surface then
    return
  end
  local target = surface.find_non_colliding_position("character", position, 2, 0.1) or position
  if player.teleport(target, surface) then
    storage.ttc.last_teleport[player.index] = game.tick
  end
end

function shaft.check_travel()
  ensure_links()
  for _, player in pairs(game.connected_players) do
    check_player(player)
  end
end

shaft.drill_name = drill_name

return shaft
