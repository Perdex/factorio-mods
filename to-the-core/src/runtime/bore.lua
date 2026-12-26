-- Tunnel bore: a furnace (burning fuel, or electric for the electric and
-- large bores) whose dig recipe wears out drill heads; the inserted head
-- picks the recipe (runtime/wear.lua). Each hit brings out some of the rock it lands on. One craft is one head's whole
-- life: its hits land on the wall ahead as the craft progresses, one tile at
-- a time in turn (see face()). A bore doesn't move itself: once nothing is left
-- standing in front it waits for a pusher (runtime/pusher.lua). Only the hidden
-- lane bore moves on by itself, laying its own belt lanes (see step()).
local layers = require("shared.layers")
local bore_config = require("shared.bore")
local deep = require("runtime.deep")
local entity_settings = require("runtime.entity_settings")
local signals = require("runtime.signals")
local tunnel = require("runtime.tunnel")
local veins = require("runtime.veins")
local wear = require("runtime.wear")

-- The loader a bore uses: yellow, or red for the large bore.
local function loader_name_of(entity)
  local tier = bore_config.tiers[entity.name]
  return tier and tier.loader or bore_config.loader_entity
end
local wire_ids = {defines.wire_connector_id.circuit_red, defines.wire_connector_id.circuit_green}
-- bore.tick runs every this many ticks (runtime/init.lua).
local update_ticks = 10

local layers_by_surface = {}
local floor_of = {}
for index, layer in ipairs(layers) do
  layers_by_surface[layer.surface_name] = layer
  floor_of[layer.surface_name] = index
end

local forward_vectors = {
  [defines.direction.north] = {x = 0, y = -1},
  [defines.direction.east] = {x = 1, y = 0},
  [defines.direction.south] = {x = 0, y = 1},
  [defines.direction.west] = {x = -1, y = 0}
}

local bore_names = {}
for name in pairs(bore_config.tiers) do
  bore_names[#bore_names + 1] = name
end

local bore = {}

local function bores()
  storage.ttc.bores = storage.ttc.bores or {}
  return storage.ttc.bores
end

local function opposite(direction)
  return (direction + 8) % 16
end

-- Position relative to the bore's center: along its facing, and across to its right.
local function relative(entity, along, across)
  local forward = forward_vectors[entity.direction]
  return {
    x = entity.position.x + forward.x * along - forward.y * across,
    y = entity.position.y + forward.y * along + forward.x * across
  }
end

local function width_of(entity)
  return bore_config.tiers[entity.name].width or 2
end

-- From the bore's centre to the middle of the tiles just past its front (or
-- back): half its length, plus half a tile.
local function reach_of(entity)
  return (bore_config.tiers[entity.name].length or 2) / 2 + 0.5
end

local function front_tiles(entity)
  local width = width_of(entity)
  local tiles = {}
  for i = 0, width - 1 do
    tiles[#tiles + 1] = relative(entity, reach_of(entity), i - (width - 1) / 2)
  end
  return tiles
end

-- The rear left loader's tile, the rear right one's, and the middle's.
local function rear_tiles(entity)
  local half = (width_of(entity) - 1) / 2
  local back = -reach_of(entity)
  return relative(entity, back, -half), relative(entity, back, half), relative(entity, back, 0)
end

-- Stops the bore with a red status, or (status_key nil) lets it run.
local function set_status(state, status_key, ...)
  local entity = state.entity
  entity.disabled_by_script = status_key ~= nil
  entity.custom_status = status_key and {
    diode = (status_key == "waiting-push" or status_key == "mud-half-speed" or status_key == "soft-rock")
      and defines.entity_status_diode.yellow
      or defines.entity_status_diode.red,
    label = {"ttc-status." .. status_key, ...}
  } or nil
end

-- Mk2 and Mk3 have two loaders at their rear, left and right, each
-- switched on and off in the wall panel. They are kept under their old names:
-- input_loader is the left one, output_loader the right one; both are
-- inputs until a player turns them. A bore (or a blueprint) from before they
-- were separate has one switch for both, use_loaders. A new bore's loaders
-- are off unless its tier says loaders_on.
local LOADER_SWITCH = {input_loader = "use_left_loader", output_loader = "use_right_loader"}

local function uses_loader(state, key)
  if not state.has_loaders then
    return false
  end
  local own = state[LOADER_SWITCH[key]]
  if own ~= nil then
    return own
  end
  return state.use_loaders == true
end

-- Remembers which way the loader was turned (a player may flip it), so it
-- comes back the same.
local function destroy_loader(state, key)
  local loader = state[key]
  if loader and loader.valid then
    state[key .. "_type"] = loader.loader_type
    loader.destroy()
  end
  state[key] = nil
end

local function destroy_loaders(state)
  for key in pairs(LOADER_SWITCH) do
    destroy_loader(state, key)
  end
end

local function create_loader(entity, position, loader_type)
  local surface = entity.surface
  local direction = loader_type == "input" and entity.direction or opposite(entity.direction)
  local loader_name = loader_name_of(entity)
  if not surface.can_place_entity({
    name = loader_name,
    position = position,
    direction = direction,
    force = entity.force
  }) then
    return nil
  end

  local loader = surface.create_entity({
    name = loader_name,
    position = position,
    direction = direction,
    force = entity.force,
    type = loader_type
  })
  if loader then
    loader.minable_flag = false
    loader.destructible = false
  end
  return loader
end

local function attach_loaders(state)
  local entity = state.entity
  local left, right = rear_tiles(entity)
  local positions = {input_loader = left, output_loader = right}
  -- Saves from when bores used another loader (the base game's, or yellow
  -- on a large bore) get the right one.
  local loader_name = loader_name_of(entity)
  for key, position in pairs(positions) do
    local loader = state[key]
    if not uses_loader(state, key) then
      destroy_loader(state, key)
    else
      if loader and loader.valid and loader.name ~= loader_name then
        loader.destroy()
      end
      if not (state[key] and state[key].valid) then
        state[key] = create_loader(entity, position, state[key .. "_type"] or "input")
      end
    end
  end
end

-- Sets the bore's own circuit outputs (shared by the wall panel's options).
local function output_signals(state, remaining, rock_ahead)
  signals.output(state, {
    {state.read_hits and state.hits_signal or nil, remaining},
    {state.read_blocked and rock_ahead and state.blocked_signal or nil, 1}
  })
end

-- Hits dealt to wall tiles not yet broken, by surface and tile, so a tile
-- keeps its progress whichever bore works on it (or after turning).
local function tile_hits(surface)
  storage.ttc.wall_hits = storage.ttc.wall_hits or {}
  storage.ttc.wall_hits[surface.index] = storage.ttc.wall_hits[surface.index] or {}
  return storage.ttc.wall_hits[surface.index]
end

local function tile_key(position)
  return math.floor(position.x) .. "," .. math.floor(position.y)
end

-- The wall in front of the bore, tile by tile. Each hit lands on one tile, in
-- turn, and a tile takes the floor's hits per tile (times a vein's hardness)
-- whatever the bore, so a face that is half open takes half the hits and a
-- wider bore's face more. Returns the solid tiles
-- (with their front index, needed hits, hits so far and drops), the hits
-- left on the face, and the tile with the most left (a vein wins a tie).
local function face(entity, layer)
  local surface = entity.surface
  local dealt = tile_hits(surface)
  local rock, remaining, hardest = {}, 0, nil
  for index, position in ipairs(front_tiles(entity)) do
    if tunnel.is_void(surface, position) then
      local vein = veins.at(surface, position)
      local key = tile_key(position)
      local tile = {
        index = index,
        position = position,
        key = key,
        vein = vein,
        needed = layer.hits_per_tile * (vein and vein.hardness or 1),
        hits = dealt[key] or 0,
        drops = vein and vein.drops or layer.drops
      }
      tile.left = math.max(0, math.ceil(tile.needed - tile.hits - 0.001))
      remaining = remaining + tile.left
      rock[#rock + 1] = tile
      if not hardest or tile.left > hardest.left or (tile.left == hardest.left and vein and not hardest.vein) then
        hardest = tile
      end
    end
  end
  return rock, remaining, hardest
end

-- Hits that went into tiles already broken out of a bore's face. They are
-- kept by the spot the bore stands on and the way it faces, not by the bore,
-- so a bore taken away and put back still counts the face's whole wall. A
-- bore forgets the record of a spot it moves or turns away from.
local function broken_hits(state)
  local entity = state.entity
  local position = entity.position
  local key = entity.surface.index .. ":" .. entity.name .. ":" .. position.x .. "," .. position.y .. ":"
    .. entity.direction
  storage.ttc.face_broken = storage.ttc.face_broken or {}
  local records = storage.ttc.face_broken
  if state.face_key ~= key then
    if state.face_key then
      records[state.face_key] = nil
    end
    state.face_key = key
  end
  return records, key
end

-- The hits a tile takes in all, as whole hits.
local function whole_hits(tile)
  return math.ceil(tile.needed - 0.001)
end

-- The face's progress as hits dealt and hits needed, counting the tiles
-- already broken out of it; the two are equal once the face is gone. A lane
-- bore still has its step to make, which one hit is enough for.
local function face_progress(state, layer)
  local rock, remaining, hardest = face(state.entity, layer)
  local records, key = broken_hits(state)
  local hits = records[key] or 0
  for _, tile in ipairs(rock) do
    hits = hits + whole_hits(tile) - tile.left
  end
  return hits, hits + math.max(remaining, state.lays_belts and 1 or 0), hardest
end

-- The hits left on the tiles in front the bore is set to dig (its wall
-- panel's mine walls and mine veins): what its hits-remaining signal reads.
local function hits_to_dig(state, layer)
  local left = 0
  for _, tile in ipairs(face(state.entity, layer)) do
    if state[tile.vein and "mine_veins" or "mine_walls"] ~= false then
      left = left + tile.left
    end
  end
  -- A lane bore still has its step to make.
  return math.max(left, state.lays_belts and 1 or 0)
end

-- Chips of rock flying off the wall ahead, one burst per hit.
local function hit_effect(entity)
  local surface = entity.surface
  local forward = forward_vectors[entity.direction]
  for _, position in ipairs(front_tiles(entity)) do
    for _ = 1, 4 do
      surface.create_particle({
        name = "stone-particle",
        position = position,
        -- Back from the wall and a little to the sides, not far.
        movement = {
          -forward.x * 0.03 + (math.random() - 0.5) * 0.04,
          -forward.y * 0.03 + (math.random() - 0.5) * 0.04
        },
        height = 0.6,
        vertical_speed = 0.05 + math.random() * 0.05,
        frame_speed = 1
      })
    end
  end
end

-- Opens the rock at positions. Breaking into a vein that holds a resource (a
-- gas fissure) leaves it there, once per vein; breaking into a cavern or a
-- magma pocket opens all of it (runtime/deep.lua).
local function break_rock(surface, positions, layer)
  local dealt = tile_hits(surface)
  for _, position in ipairs(positions) do
    dealt[tile_key(position)] = nil
  end
  local springs, breaches, plain = {}, {}, {}
  for _, position in ipairs(positions) do
    local vein, key, center, radius
    tunnel.ensure_generated(surface, position)
    if tunnel.is_void(surface, position) then
      vein, key, center, radius = veins.at(surface, position)
    end
    if deep.is_special(vein) then
      breaches[#breaches + 1] = {vein = vein, key = key, center = center, radius = radius, position = position}
    else
      plain[#plain + 1] = position
      if vein and vein.resource then
        springs[#springs + 1] = {vein = vein, key = key, position = position}
      end
    end
  end
  tunnel.open(surface, plain, layer.tunnel_tile)
  storage.ttc.vein_resources = storage.ttc.vein_resources or {}
  for _, spring in ipairs(springs) do
    if not storage.ttc.vein_resources[spring.key] then
      storage.ttc.vein_resources[spring.key] = true
      deep.add_fissure(surface.create_entity({
        name = spring.vein.resource.name,
        position = {x = math.floor(spring.position.x) + 0.5, y = math.floor(spring.position.y) + 0.5},
        amount = spring.vein.resource.amount
      }))
    end
  end
  for _, breach in ipairs(breaches) do
    deep.breach(surface, layer, breach.vein, breach.key, breach.center, breach.radius, breach.position)
  end
end

bore.break_rock = break_rock

function bore.register(entity)
  local state = wear.new_state(entity)
  state.entity = entity
  state.has_loaders = bore_config.tiers[entity.name].has_loaders
  state.use_loaders = bore_config.tiers[entity.name].loaders_on == true
  state.coolant = bore_config.tiers[entity.name].coolant
  state.hits_signal = bore_config.hits_signal
  state.blocked_signal = bore_config.blocked_signal
  state.lays_belts = bore_config.tiers[entity.name].lays_belts
  state.belt_stock = 0
  state.moved_signal = bore_config.moved_signal
  bores()[entity.unit_number] = state
  attach_loaders(state)
end

-- buffer: the mined-entity buffer, which receives a lane bore's belt stock.
function bore.unregister(entity, buffer)
  local state = bores()[entity.unit_number]
  if state then
    if buffer and state.belt_stock and state.belt_stock > 0 then
      buffer.insert({name = bore_config.paving_item, count = state.belt_stock})
    end
    destroy_loaders(state)
    signals.remove(state)
    bores()[entity.unit_number] = nil
  end
end

-- A bore's loaders that are there.
function bore.loaders(entity)
  local state = bores()[entity.unit_number]
  local loaders = {}
  for _, key in ipairs({"input_loader", "output_loader"}) do
    local loader = state and state[key]
    if loader and loader.valid then
      loaders[#loaders + 1] = loader
    end
  end
  return loaders
end

-- Pushing: the loaders can't be moved, so they come off before and go back
-- on after, and the new wall ahead starts from scratch.
function bore.before_move(entity)
  local state = bores()[entity.unit_number]
  if state then
    destroy_loaders(state)
  end
end

function bore.after_move(entity)
  local state = bores()[entity.unit_number]
  if state then
    state.next_tile = 0
    signals.follow(state)
    attach_loaders(state)
  end
end

-- A turned bore faces a new wall; tiles it already hit keep their progress.
function bore.on_rotated(entity)
  local state = bores()[entity.unit_number]
  if state then
    state.next_tile = 0
    destroy_loaders(state)
    attach_loaders(state)
  end
end

-- While running, shows wall progress in place of the plain "Working" status.
local function progress_label(state, layer)
  local hits, needed, hardest = face_progress(state, layer)
  local vein = hardest and hardest.vein
  local vein_name = vein and {"ttc-vein-name." .. vein.name}
  if vein then
    return {"ttc-status.digging-vein", hits, needed, vein_name}
  end
  return {"ttc-status.digging", hits, needed}
end

-- While digging, a head too soft for the rock (shared/bore.lua) turns the
-- status yellow and says so after the progress.
local function show_progress(state, layer)
  local entity = state.entity
  if entity.status == defines.entity_status.working then
    local head = bore_config.recipe_heads[wear.recipe_name(entity)]
    local soft = head and bore_config.too_soft(head, floor_of[entity.surface.name])
    local label = progress_label(state, layer)
    entity.custom_status = {
      diode = soft and defines.entity_status_diode.yellow or defines.entity_status_diode.green,
      label = soft and {"ttc-status.head-too-soft", label} or label
    }
  else
    entity.custom_status = nil
  end
end

-- Settings ---------------------------------------------------------------------

-- Crushing veins (the wall panel) waits for its technology.
local function can_crush(force)
  local technology = force.technologies[bore_config.crush_technology]
  return technology ~= nil and technology.researched
end

-- The wall panel's settings, and which way the loaders are turned; also on
-- ghosts and in blueprints (runtime/entity_settings.lua).
local tag_key = "ttc_bore"
local loader_type = entity_settings.one_of("input", "output")
local setting_keys = {
  read_hits = entity_settings.boolean,
  read_blocked = entity_settings.boolean,
  hits_signal = entity_settings.signal,
  blocked_signal = entity_settings.signal,
  mine_walls = entity_settings.boolean,
  mine_veins = entity_settings.boolean,
  crush_veins = entity_settings.boolean,
  use_loaders = entity_settings.boolean,
  use_left_loader = entity_settings.boolean,
  use_right_loader = entity_settings.boolean,
  read_moved = entity_settings.boolean,
  stop_without_stock = entity_settings.boolean,
  input_loader_type = loader_type,
  output_loader_type = loader_type
}

local function current_loader_type(state, key)
  local loader = state[key]
  if loader and loader.valid then
    return loader.loader_type
  end
  return state[key .. "_type"]
end

-- Sets the bore's circuit outputs again from its settings.
local function refresh_signals(state)
  local layer = layers_by_surface[state.entity.surface.name]
  if layer then
    output_signals(state, hits_to_dig(state, layer), #face(state.entity, layer) > 0)
  end
end

entity_settings.register(tag_key, {
  names = bore_names,
  keys = setting_keys,
  get = function(entity)
    local state = bores()[entity.unit_number]
    if not state then
      return nil
    end
    local settings = {}
    for key in pairs(setting_keys) do
      settings[key] = state[key]
    end
    settings.input_loader_type = current_loader_type(state, "input_loader")
    settings.output_loader_type = current_loader_type(state, "output_loader")
    return settings
  end,
  set = function(entity, settings)
    local state = bores()[entity.unit_number]
    if not state then
      return
    end
    -- Loaders turned another way are put back turned that way.
    for _, key in ipairs({"input_loader", "output_loader"}) do
      local wanted = settings[key .. "_type"]
      if wanted and wanted ~= current_loader_type(state, key) then
        destroy_loaders(state)
      end
    end
    for key, value in pairs(settings) do
      state[key] = value
    end
    attach_loaders(state)
    refresh_signals(state)
  end
})

-- Wall bar ---------------------------------------------------------------------

-- A panel beside the bore's window, like the core drill's depth bar: the
-- crafting bar there is the drill head's wear, so the wall ahead gets its own
-- bar, with the vein's resource shown when the bore is in one.
local wall_frame = "ttc-bore-wall"

local wall_anchor = {
  gui = defines.relative_gui_type.furnace_gui,
  position = defines.relative_gui_position.right,
  names = bore_names,
  ghost_mode = "both"
}

-- The panel stays in the player's GUI between saves: bump this whenever what
-- it holds changes, so panels built by an older version are built anew.
local wall_panel_version = 3

local function wall_panel(player)
  local frame = player.gui.relative[wall_frame]
  if frame and frame.tags.version ~= wall_panel_version then
    frame.destroy()
    frame = nil
  end
  if not frame then
    frame = player.gui.relative.add({
      type = "frame",
      name = wall_frame,
      caption = {"ttc.bore-wall-title"},
      direction = "vertical",
      anchor = wall_anchor,
      tags = {version = wall_panel_version}
    })
    local row = frame.add({type = "flow", name = "row", direction = "horizontal"})
    row.style.vertical_align = "center"
    row.add({type = "sprite", name = "vein"})
    row.add({type = "label", name = "wall"})
    frame.add({type = "progressbar", name = "bar"}).style.width = 220
    local stops = frame.add({type = "flow", name = "stops", direction = "vertical"})
    stops.add({type = "line"})
    stops.add({type = "checkbox", name = "ttc-bore-mine-walls", state = true,
      caption = {"ttc.bore-mine-walls"}, tags = {setting = "mine_walls"}})
    stops.add({type = "checkbox", name = "ttc-bore-mine-veins", state = true,
      caption = {"ttc.bore-mine-veins"}, tags = {setting = "mine_veins"}})
    stops.add({type = "checkbox", name = "ttc-bore-crush-veins", state = false,
      caption = {"ttc.bore-crush-veins"}, tooltip = {"ttc.bore-crush-veins-tooltip"},
      tags = {setting = "crush_veins"}})
    stops.add({type = "checkbox", name = "ttc-bore-use-left-loader", state = true,
      caption = {"ttc.bore-use-left-loader"}, tags = {setting = "use_left_loader"}})
    stops.add({type = "checkbox", name = "ttc-bore-use-right-loader", state = true,
      caption = {"ttc.bore-use-right-loader"}, tags = {setting = "use_right_loader"}})
    local circuit = frame.add({type = "flow", name = "circuit", direction = "vertical"})
    circuit.add({type = "line"})
    circuit.add({type = "label", caption = {"ttc.bore-circuit-title"}, style = "caption_label"})
    for _, option in ipairs({"hits", "blocked"}) do
      local option_row = circuit.add({type = "flow", name = option, direction = "horizontal"})
      option_row.style.vertical_align = "center"
      option_row.add({type = "checkbox", name = "ttc-bore-read-" .. option, state = false,
        caption = {"ttc.bore-read-" .. option}, tags = {option = option}})
      option_row.add({type = "empty-widget"}).style.horizontally_stretchable = true
      option_row.add({type = "choose-elem-button", name = "ttc-bore-signal-" .. option, elem_type = "signal",
        style = "slot_button_in_shallow_frame", tags = {option = option}})
    end
    local hint = circuit.add({type = "label", caption = {"ttc.bore-circuit-hint"}})
    hint.style.single_line = false
    hint.style.maximal_width = 220
  end
  return frame
end

-- On a ghost only the settings: the circuit ones always, as its wires may
-- come later.
local function show_wall(player, entity)
  local frame = wall_panel(player)
  local ghost = entity_settings.is_ghost(entity)
  local settings = entity_settings.get(entity)
  local state = not ghost and bores()[entity.unit_number]
  local layer = layers_by_surface[entity.surface.name]
  local row = frame.row
  frame.circuit.visible = settings ~= nil and (ghost or signals.wired(entity))
  frame.stops.visible = settings ~= nil
  if settings then
    frame.stops["ttc-bore-mine-walls"].state = settings.mine_walls ~= false
    frame.stops["ttc-bore-mine-veins"].state = settings.mine_veins ~= false
    local crush = frame.stops["ttc-bore-crush-veins"]
    crush.state = settings.crush_veins or false
    crush.enabled = settings.mine_veins ~= false
    crush.visible = can_crush(entity.force)
    local tier = bore_config.tiers[ghost and entity.ghost_name or entity.name]
    local use_loaders = settings.use_loaders
    if use_loaders == nil then
      use_loaders = tier.loaders_on == true
    end
    for key, switch in pairs(LOADER_SWITCH) do
      local box = frame.stops["ttc-bore-" .. switch:gsub("_", "-")]
      box.visible = tier.has_loaders or false
      box.state = uses_loader({has_loaders = true, use_loaders = use_loaders, [switch] = settings[switch]}, key)
    end
    for _, option in ipairs({"hits", "blocked"}) do
      frame.circuit[option]["ttc-bore-read-" .. option].state = settings["read_" .. option] or false
      frame.circuit[option]["ttc-bore-signal-" .. option].elem_value = settings[option .. "_signal"]
        or bore_config[option .. "_signal"]
    end
  end
  row.visible = not ghost
  frame.bar.visible = not ghost
  if ghost then
    return
  end
  if not (state and layer) then
    row.vein.visible = false
    row.wall.caption = {"ttc-status.not-underground"}
    frame.bar.value = 0
    return
  end
  local hits, needed, hardest = face_progress(state, layer)
  local vein = hardest and hardest.vein
  row.vein.visible = vein ~= nil
  if hits == needed then
    row.wall.caption = {"ttc.bore-wall-done"}
    frame.bar.value = 1
    return
  end
  if vein then
    row.vein.sprite = veins.sprite(vein)
    row.wall.caption = {"ttc.bore-wall-vein", hits, needed, {"ttc-vein-name." .. vein.name}}
  else
    row.wall.caption = {"ttc.bore-wall", hits, needed}
  end
  frame.bar.value = math.min(1, hits / needed)
end

function bore.on_gui_opened(event)
  local entity = event.entity
  if entity_settings.is(entity, tag_key) then
    show_wall(game.get_player(event.player_index), entity)
  end
end

-- The panel's options apply to the bore (or ghost) the player has open.
function bore.on_gui_changed(event)
  local element = event.element
  if not (element.valid and element.name:find("^ttc%-bore%-")) then
    return
  end
  local option, setting = element.tags.option, element.tags.setting
  local opened = (option or setting) and entity_settings.opened(game.get_player(event.player_index), tag_key)
  if not opened then
    return
  end
  if setting then
    entity_settings.set(opened, {[setting] = element.state})
    -- Crushing veins only means something while veins are mined.
    show_wall(game.get_player(event.player_index), opened)
  elseif element.type == "checkbox" then
    entity_settings.set(opened, {["read_" .. option] = element.state})
  else
    -- An emptied signal button falls back to the default signal.
    entity_settings.set(opened, {[option .. "_signal"] = element.elem_value or bore_config[option .. "_signal"]})
  end
end

-- What the wall panel sets: read_hits, read_blocked, mine_walls, mine_veins,
-- crush_veins, use_left_loader and use_right_loader (use_loaders sets both);
-- for a lane bore also read_moved and stop_without_stock, which have no panel.
-- Options left out keep their setting.
function bore.set_options(unit_number, options)
  local state = bores()[unit_number]
  if state then
    if options.use_loaders ~= nil then
      state.use_left_loader, state.use_right_loader = nil, nil
    end
    for _, key in ipairs({"read_hits", "read_blocked", "mine_walls", "mine_veins", "crush_veins", "use_loaders",
      "use_left_loader", "use_right_loader", "read_moved", "stop_without_stock"}) do
      if options[key] ~= nil then
        state[key] = options[key]
      end
    end
    attach_loaders(state)
  end
end

local function refresh_wall_panels()
  for _, player in pairs(game.connected_players) do
    local opened = entity_settings.opened(player, tag_key)
    if opened then
      show_wall(player, opened)
    end
  end
end

-- Lane bore --------------------------------------------------------------------

-- Moves belts that reached the input loader into the bore's stock, up to its
-- limit. The loader can't insert them (they are no dig recipe ingredient), so
-- once the stock is full they back up their lane while the other lane keeps
-- delivering heads and fuel.
local function collect_belts(state)
  local loader = state.input_loader
  if not (state.lays_belts and loader and loader.valid) then
    return
  end
  for index = 1, loader.get_max_transport_line_index() do
    local line = loader.get_transport_line(index)
    local count = math.min(line.get_item_count(bore_config.paving_item), bore_config.belt_stock_limit - state.belt_stock)
    if count > 0 then
      state.belt_stock = state.belt_stock + line.remove_item({name = bore_config.paving_item, count = count})
    end
  end
end

local function lay_belt(entity, position, direction)
  local surface = entity.surface
  local belt = {name = bore_config.paving_item, position = position, direction = direction, force = entity.force}
  if surface.can_place_entity(belt) then
    local created = surface.create_entity(belt)
    if created then
      return created
    end
  end
  surface.spill_item_stack({
    position = position,
    stack = {name = bore_config.paving_item, count = 1},
    force = entity.force,
    allow_belts = false
  })
end

-- What the bore's red and green wires are connected to, by wire.
local function circuit_targets(entity)
  local targets = {}
  for _, id in ipairs(wire_ids) do
    local connector = entity.get_wire_connector(id, false)
    if connector then
      for _, connection in pairs(connector.connections) do
        if connection.origin == defines.wire_origin.player then
          targets[id] = targets[id] or {}
          table.insert(targets[id], connection.target)
        end
      end
    end
  end
  return targets
end

-- Keeps the bore wired as it moves: the newly laid supply belt takes over
-- the bore's connections and the bore connects to that belt, so the wire
-- runs along the supply lane back to wherever it was attached.
local function carry_wires(entity, targets, belt)
  for id, wired in pairs(targets) do
    local bore_connector = entity.get_wire_connector(id, true)
    local belt_connector = belt.get_wire_connector(id, true)
    for _, target in ipairs(wired) do
      if target.valid and belt_connector.connect_to(target) then
        bore_connector.disconnect_from(target)
      end
    end
    bore_connector.connect_to(belt_connector)
  end
end

-- Net turn signal on the bore's network: clockwise against anticlockwise.
local function turn_wanted(entity)
  local red, green = wire_ids[1], wire_ids[2]
  return entity.get_signal(bore_config.clockwise_signal, red, green)
    - entity.get_signal(bore_config.anticlockwise_signal, red, green)
end

local function front_blocker(entity, layer)
  local surface = entity.surface
  local tiles = front_tiles(entity)
  local left_top = {x = math.huge, y = math.huge}
  local right_bottom = {x = -math.huge, y = -math.huge}
  for _, tile in ipairs(tiles) do
    left_top = {x = math.min(left_top.x, tile.x - 0.45), y = math.min(left_top.y, tile.y - 0.45)}
    right_bottom = {x = math.max(right_bottom.x, tile.x + 0.45), y = math.max(right_bottom.y, tile.y + 0.45)}
  end
  local blockers = surface.find_entities_filtered({
    area = {left_top, right_bottom},
    type = {"resource", "item-entity", "entity-ghost", "tile-ghost", "corpse", "highlight-box"},
    invert = true
  })
  -- Things nothing collides with (rock walls, vein ore, the landing under a
  -- core drill) don't stand in the way.
  for _, blocker in pairs(blockers) do
    if next(blocker.prototype.collision_mask.layers) then
      return "front-blocked"
    end
  end

  for _, position in ipairs(tiles) do
    local tile = surface.get_tile(position)
    if tile.name ~= tunnel.void_tile and tile.name ~= layer.tunnel_tile
      and tile.collides_with("player") then
      return "front-blocked"
    end
  end
end

-- Moves the bore one tile forward. Returns false if it could not move.
local function advance(state, layer)
  local entity = state.entity
  local forward = forward_vectors[entity.direction]
  break_rock(entity.surface, front_tiles(entity), layer)

  local input_position, output_position = rear_tiles(entity)
  local wires = circuit_targets(entity)
  destroy_loaders(state)
  if not entity.teleport({
    x = entity.position.x + forward.x,
    y = entity.position.y + forward.y
  }) then
    attach_loaders(state)
    return false
  end
  signals.follow(state)

  -- Without belts the tunnel is left bare.
  if state.belt_stock >= bore_config.paving_count then
    local supply_belt = lay_belt(entity, input_position, entity.direction)
    lay_belt(entity, output_position, opposite(entity.direction))
    state.belt_stock = state.belt_stock - bore_config.paving_count
    if supply_belt then
      carry_wires(entity, wires, supply_belt)
    end
  end
  attach_loaders(state)
  return true
end

-- Out of belts for the next step (on by default; off, it leaves a bare tunnel):
-- it digs its face out and pauses just before moving on.
local function stock_stop(state)
  if state.stop_without_stock ~= false and state.belt_stock < bore_config.paving_count then
    return "needs-belts"
  end
end

-- Moves the bore on once nothing in front of it is left standing, then lets
-- turn signals turn it. Returns the status to stop with, if it can't move.
local function step(state, layer)
  local entity = state.entity
  local short = stock_stop(state)
  if short then
    return short
  end
  if not advance(state, layer) then
    return "front-blocked"
  end
  state.next_tile = 0
  state.moved = true
  local turn = turn_wanted(entity)
  if turn ~= 0 and entity.rotate({reverse = turn < 0}) then
    bore.on_rotated(entity)
  end
end

-- The tiles the bore may dig, set in its wall panel (plain walls and veins,
-- both on by default).
local function minable(state, rock)
  local tiles = {}
  for _, tile in ipairs(rock) do
    if state[tile.vein and "mine_veins" or "mine_walls"] ~= false then
      tiles[#tiles + 1] = tile
    end
  end
  return tiles
end

-- The most hits a second the bore may deal: two of its floor's wall tiles'
-- worth (shared/bore.lua), veins or not; nil with nothing it may dig.
local function hit_cap(layer, tiles)
  return layer and #tiles > 0 and bore_config.max_tiles_per_second * layer.hits_per_tile or nil
end

-- With rock in front but none it may dig, the bore stops before hitting it.
local function rock_stop(rock, tiles)
  if #rock > 0 and #tiles == 0 then
    if rock[1].vein then
      return "vein-ahead"
    end
    return "wall-ahead"
  end
end

-- Deals `count` hits. Each lands on the next solid tile in front, in turn,
-- skipping open ones, and brings out that tile's drops; a tile breaks once it
-- has taken its needed hits. Crushing veins (off by default), a hit on a
-- vein counts as bore_config.crush_damage hits but still brings out one
-- hit's drops: the vein is gone that much sooner, and that much is lost. Returns the status to stop with, if any: with
-- nothing left in front the bore waits for a pusher, while a lane bore steps
-- forward, every hit on open ground. Checked even when no hit lands, so a
-- stopped bore starts again.
local function dig(state, layer, count)
  local entity = state.entity
  for hit = 0, count do
    local blocker = state.lays_belts and front_blocker(entity, layer)
    if blocker then
      return blocker
    end
    local rock = face(entity, layer)
    if #rock == 0 and not state.lays_belts then
      return "waiting-push"
    end
    local tiles = minable(state, rock)
    local stop = rock_stop(rock, tiles) or (#rock == 0 and stock_stop(state))
    if stop then
      return stop
    end
    if hit > 0 and #rock == 0 then
      stop = step(state, layer)
      if stop then
        return stop
      end
    elseif hit > 0 then
      -- The next solid tile after the last one hit.
      local target = tiles[1]
      for _, tile in ipairs(tiles) do
        if tile.index > (state.next_tile or 0) then
          target = tile
          break
        end
      end
      state.next_tile = target.index
      local dealt = tile_hits(entity.surface)
      local damage = (target.vein and state.crush_veins and can_crush(entity.force)) and bore_config.crush_damage or 1
      local total = math.min(target.hits + damage, whole_hits(target))
      dealt[target.key] = total
      -- Mining productivity works on veins, as on base game ore.
      wear.roll(state, target.drops, 1, target.vein and wear.vein_bonus(entity.force) or 0)
      if total >= target.needed - 0.001 then
        local records, key = broken_hits(state)
        records[key] = (records[key] or 0) + whole_hits(target)
        break_rock(entity.surface, {target.position}, layer)
        if state.lays_belts and #face(entity, layer) == 0 then
          stop = step(state, layer)
          if stop then
            return stop
          end
        end
      end
    end
  end
end

-- The drops a bore brings out of what it faces, as rough rates while it digs,
-- in its tooltip. Its hits land on the solid tiles it may dig in turn, so each
-- tile's drops count for its share of the hits. No head, nothing to dig: no
-- rates.
local head_of_item = {}
for _, head in pairs(bore_config.heads) do
  head_of_item[head.item] = head
end

-- The head digging, else the one waiting in the slot.
local function digging_head(entity)
  local head = bore_config.recipe_heads[wear.recipe_name(entity)]
  if head then
    return head
  end
  local input = entity.get_inventory(defines.inventory.crafter_input)
  return not input.is_empty() and head_of_item[input[1].name] or nil
end

local function format_rate(per_minute)
  if per_minute >= 10 then
    return string.format("%d", math.floor(per_minute + 0.5))
  elseif per_minute >= 1 then
    return string.format("%.1f", per_minute)
  end
  return string.format("%.2f", per_minute)
end

-- Item name -> drops a minute, and the names in the order they first come.
function bore.drop_rates(entity, state, rock)
  local tiles = minable(state, rock)
  local head = digging_head(entity)
  local rates, order = {}, {}
  if not head or #tiles == 0 then
    return rates, order
  end
  -- The machine's own speed: modules and beacons count.
  local hits_per_minute = 60 * entity.crafting_speed
    * bore_config.head_factor(head, floor_of[entity.surface.name]) / head.hit_time
  local cap = hit_cap(layers_by_surface[entity.surface.name], tiles)
  if cap then
    hits_per_minute = math.min(hits_per_minute, 60 * cap)
  end
  local vein_bonus = wear.vein_bonus(entity.force)
  for _, tile in ipairs(tiles) do
    local bonus = tile.vein and vein_bonus or 0
    for _, drop in ipairs(tile.drops) do
      if not rates[drop.name] then
        order[#order + 1] = drop.name
      end
      rates[drop.name] = (rates[drop.name] or 0)
        + hits_per_minute / #tiles * drop.chance * (drop.minimum + drop.maximum) / 2 * (1 + bonus)
    end
  end
  return rates, order
end

local function show_rates(state, layer)
  local entity = state.entity
  local rates, order = bore.drop_rates(entity, state, face(entity, layer))
  local shown = {}
  for index, name in ipairs(order) do
    shown[index] = name .. "=" .. format_rate(rates[name])
  end
  local key = table.concat(shown, ",")
  if key == state.rates_key then
    return
  end
  state.rates_key = key
  entity.clear_tooltip_fields()
  if #order == 0 then
    return
  end
  entity.set_tooltip_field({name = {"ttc.bore-rates-title"}, value = {"ttc.bore-rates-unit"}, order = 0})
  for index, name in ipairs(order) do
    local item = prototypes.item[name]
    entity.set_tooltip_field({
      name = {"ttc.bore-rate-name", name, item and item.localised_name or name},
      value = {"ttc.bore-rate", format_rate(rates[name])},
      order = math.min(index, 255)
    })
  end
end

-- Like the out-of-fuel icon: a blinking drill head over a bore that has
-- none left, neither in its slot nor wearing down. It follows the bore.
local function show_no_head(state)
  local entity = state.entity
  local empty = entity.get_inventory(defines.inventory.crafter_input).is_empty() and not entity.is_crafting()
  local icon = state.no_head_icon
  if empty and not (icon and icon.valid) then
    state.no_head_icon = rendering.draw_sprite({
      sprite = bore_config.no_head_sprite,
      target = entity,
      surface = entity.surface,
      x_scale = 0.5,
      y_scale = 0.5,
      render_layer = "entity-info-icon-above",
      blink_interval = 30
    })
  elseif not empty and icon then
    if icon.valid then
      icon.destroy()
    end
    state.no_head_icon = nil
  end
end

local function update(state)
  local entity = state.entity
  show_no_head(state)
  local layer = layers_by_surface[entity.surface.name]
  if not layer then
    set_status(state, "not-underground")
    return
  end

  -- Hot floors need a coolant-cooled bore.
  if layer.needs_coolant and not state.coolant then
    set_status(state, "too-hot")
    return
  end

  -- Coolant-cooled bores stop without coolant: they use it at a fixed rate
  -- while digging, whatever the head.
  local per_update = state.coolant and bore_config.tiers[entity.name].coolant * update_ticks / 60
  local coolant = per_update and entity.get_fluid(1)
  if per_update and (not coolant or coolant.amount < per_update
    or (coolant.name ~= bore_config.coolant_fluid and coolant.name ~= bore_config.mud_fluid)) then
    set_status(state, "needs-coolant")
    return
  end
  -- On drilling mud it digs every other update: half speed (and half the
  -- mud a second).
  if coolant and coolant.name == bore_config.mud_fluid then
    state.mud_rest = not state.mud_rest
    if state.mud_rest then
      set_status(state, "mud-half-speed")
      return
    end
  end

  -- A head faster than the floor allows (two wall tiles a second) rests in turn:
  -- hits over the cap are owed, and paid off by waiting.
  local cap = hit_cap(layer, minable(state, face(entity, layer)))
  local allowed = cap and cap * update_ticks / 60
  if allowed and (state.hit_debt or 0) > 0 then
    state.hit_debt = math.max(0, state.hit_debt - allowed)
    set_status(state, "soft-rock")
    return
  end

  local dealt, whole = wear.update(state, entity, bore_config.recipe_heads, floor_of[entity.surface.name])
  state.hit_debt = allowed and math.max(0, (state.hit_debt or 0) + dealt - allowed) or 0
  if coolant and dealt > 0 then
    entity.remove_fluid(1, per_update)
  end
  if whole > 0 then
    hit_effect(entity)
  end
  -- Before digging: stepping takes the loaders off, and what's on them with it.
  collect_belts(state)
  local stop = dig(state, layer, whole)
  attach_loaders(state)
  show_rates(state, layer)
  output_signals(state, hits_to_dig(state, layer), stop ~= "waiting-push")
  if state.moved then
    state.moved = nil
    if state.read_moved then
      signals.pulse(state, state.moved_signal, 3)
    end
  end
  local delivered_all = wear.deliver(state, entity)
  if not delivered_all and entity.get_recipe() then
    set_status(state, "output-full")
    return
  end
  if stop then
    set_status(state, stop)
    return
  end
  set_status(state, nil)
  show_progress(state, layer)
end

function bore.tick()
  -- Over a copy: what a bore builds raises events, and a handler (this mod's
  -- or another's) may register a bore, while a table can't gain keys as
  -- pairs() walks it.
  local states = {}
  for unit_number, state in pairs(bores()) do
    states[unit_number] = state
  end
  for unit_number, state in pairs(states) do
    if bores()[unit_number] ~= state then
      -- Gone since the copy was taken.
    elseif state.entity.valid then
      update(state)
    else
      destroy_loaders(state)
      signals.remove(state)
      bores()[unit_number] = nil
    end
  end
  refresh_wall_panels()
end

-- Rebuilds bore state from the map, e.g. after the bore prototype changed type.
function bore.rescan()
  local known = bores()
  for unit_number, state in pairs(known) do
    if not state.entity or not state.entity.valid then
      known[unit_number] = nil
    else
      if state.stop_at_vein then
        -- Saves from before the mine walls and veins options.
        state.stop_at_vein = nil
        state.mine_veins = false
      end
      if state.use_loaders == nil then
        -- Saves from when loaders started on: the bore keeps them.
        state.use_loaders = true
      end
    end
  end
  for _, surface in pairs(game.surfaces) do
    for _, entity in pairs(surface.find_entities_filtered({name = bore_names})) do
      if not known[entity.unit_number] then
        bore.register(entity)
      end
    end
  end
end

function bore.handles(entity)
  return bore_config.tiers[entity.name] ~= nil
end

return bore
