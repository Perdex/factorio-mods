-- Builder inserters: an inserter that only picks up what it can build in front
-- of it: buildings, and tiles (on natural ground only; mobile floor over placed tiles too). The script sets its filter to the first such item at its pickup spot
-- (and holds it still if there is none); it drops into a hidden chest on the
-- tile in front, and the script builds from that. Settings: the rotation to
-- build at, which side a wide building reaches to, and long-handed: picking up
-- two tiles behind and building two tiles in front, as a long-handed inserter
-- reaches, over the square in between. A pole it builds carries
-- on the red and green wires of the poles it connects to; when it or the
-- pole is on a platform, wires from the platform's poles to poles off it go
-- through the new pole instead.
-- The settings also live on its ghosts and in blueprints
-- (runtime/entity_settings.lua).
local entity_settings = require("runtime.entity_settings")
local pusher_config = require("shared.pusher")
local platform = require("runtime.platform")

local builder = {}

local belt_types = {["transport-belt"] = true, ["underground-belt"] = true, ["splitter"] = true, ["loader-1x1"] = true,
  ["loader"] = true, ["linked-belt"] = true}

local function builders()
  storage.builders = storage.builders or {}
  return storage.builders
end

function builder.handles(entity)
  return entity.name == pusher_config.builder
end

local wire_ids = {defines.wire_connector_id.circuit_red, defines.wire_connector_id.circuit_green}

local rotations = {
  defines.direction.north, defines.direction.east, defines.direction.south, defines.direction.west
}

function builder.register(entity)
  -- Still until the first update has picked a filter, or it grabs anything.
  entity.disabled_by_script = true
  builders()[entity.unit_number] = {entity = entity, rotation = 1, side = "left", reach = 1}
end

function builder.adopt(entity)
  if not builders()[entity.unit_number] then
    builder.register(entity)
  end
end

local tag_key = "ttc_builder"

-- The inserter's own facing as a quarter turn from north: 0 to 3.
local function facing(entity)
  return math.floor(entity.direction / 4) % 4
end

entity_settings.register(tag_key, {
  names = {pusher_config.builder},
  keys = {
    rotation = function(value)
      return rotations[value] ~= nil
    end,
    -- In tags: the rotation as quarter turns from the inserter's own facing,
    -- so it turns with a turned blueprint. Older tags have `rotation`.
    turn = entity_settings.one_of(0, 1, 2, 3),
    side = entity_settings.one_of("left", "right"),
    long = entity_settings.boolean
  },
  from_tags = function(entity, settings)
    if settings.turn then
      settings.rotation = (settings.turn + facing(entity)) % 4 + 1
      settings.turn = nil
    end
    return settings
  end,
  to_tags = function(entity, settings)
    local tags = {side = settings.side, long = settings.long}
    if settings.rotation then
      tags.turn = (settings.rotation - 1 - facing(entity)) % 4
    end
    return tags
  end,
  get = function(entity)
    local state = builders()[entity.unit_number]
    return state and {rotation = state.rotation, side = state.side, long = state.reach == 2}
  end,
  set = function(entity, settings)
    builder.set_options(entity.unit_number, settings)
  end
})

local function remove_chest(state)
  if state.chest and state.chest.valid then
    state.chest.destroy()
  end
  state.chest = nil
end

function builder.unregister(entity, buffer)
  local state = builders()[entity.unit_number]
  if state then
    if state.chest and state.chest.valid then
      for _, item in ipairs(state.chest.get_inventory(defines.inventory.chest).get_contents()) do
        if buffer then
          buffer.insert(item)
        else
          entity.surface.spill_item_stack({position = state.chest.position, stack = item, allow_belts = false})
        end
      end
    end
    remove_chest(state)
    builders()[entity.unit_number] = nil
  end
end

-- The prototype's hand vector (facing north) for a builder facing `entity`'s
-- way, a tile longer for each extra tile of reach.
local function hand_vector(entity, vector, reach)
  local x, y = vector.x or vector[1], vector.y or vector[2]
  if math.abs(x) > math.abs(y) then
    x = x + (x > 0 and 1 or -1) * (reach - 1)
  else
    y = y + (y > 0 and 1 or -1) * (reach - 1)
  end
  for _ = 1, facing(entity) do
    x, y = -y, x
  end
  return {x = entity.position.x + x, y = entity.position.y + y}
end

local function near(a, b)
  return math.abs(a.x - b.x) < 0.01 and math.abs(a.y - b.y) < 0.01
end

-- Its hand reaches as far as set: set again whenever it was turned or moved.
local function hold_reach(state)
  local entity = state.entity
  local prototype = entity.prototype
  local pickup = hand_vector(entity, prototype.inserter_pickup_position, state.reach or 1)
  local drop = hand_vector(entity, prototype.inserter_drop_position, state.reach or 1)
  if not near(entity.pickup_position, pickup) then
    entity.pickup_position = pickup
  end
  if not near(entity.drop_position, drop) then
    entity.drop_position = drop
  end
end

-- Unit vector from the inserter to where it drops.
local function drop_vector(entity)
  local dx, dy = entity.drop_position.x - entity.position.x, entity.drop_position.y - entity.position.y
  if math.abs(dx) > math.abs(dy) then
    return {x = dx > 0 and 1 or -1, y = 0}
  end
  return {x = 0, y = dy > 0 and 1 or -1}
end

-- Where it builds: the square in front, or two in front when long-handed.
local function build_spot(state)
  local entity = state.entity
  local vector = drop_vector(entity)
  local reach = state.reach or 1
  return {x = entity.position.x + vector.x * reach, y = entity.position.y + vector.y * reach}, vector, reach
end

-- The hidden chest on the square it builds on, kept there as the builder
-- moves or turns.
local function chest_of(state)
  local entity = state.entity
  hold_reach(state)
  local spot = build_spot(state)
  local chest = state.chest
  if not (chest and chest.valid) then
    -- One already there (a builder from an older save) is taken over.
    chest = entity.surface.find_entity(pusher_config.builder_chest, spot)
      or entity.surface.create_entity({name = pusher_config.builder_chest, position = spot, force = entity.force})
    chest.destructible = false
    state.chest = chest
  elseif chest.position.x ~= spot.x or chest.position.y ~= spot.y then
    chest.teleport(spot)
  end
  if entity.drop_target ~= chest then
    entity.drop_target = chest
  end
  return chest
end

-- Where a tile goes: the tile in front, as the item would place it by hand
-- (its condition and tile condition), but only over natural ground: never in
-- place of a placed tile (one that can be mined, or mobile floor), so no tile
-- is lost, and never under a building that would collide with it. Mobile floor
-- goes over placed tiles too: they wait under it (runtime/platform.lua).
local function tile_placement(state, item)
  local entity = state.entity
  local result = item.place_as_tile_result
  local tile = result.result
  local spot = build_spot(state)
  local x, y = math.floor(spot.x), math.floor(spot.y)
  local surface = entity.surface
  local current = surface.get_tile(x, y)
  if not current.valid or current.name == tile.name or current.name == pusher_config.floor_tile
    or current.prototype.mineable_properties.minable and tile.name ~= pusher_config.floor_tile then
    return nil
  end
  local layers = current.prototype.collision_mask.layers
  local hits = false
  for layer in pairs(result.condition.layers) do
    if layers[layer] then
      hits = true
      break
    end
  end
  if hits ~= result.invert then
    return nil
  end
  if result.tile_condition and #result.tile_condition > 0 then
    local allowed = false
    for _, prototype in ipairs(result.tile_condition) do
      if prototype.name == current.name then
        allowed = true
        break
      end
    end
    if not allowed then
      return nil
    end
  end
  local colliding = {}
  for layer in pairs(tile.collision_mask.layers) do
    colliding[#colliding + 1] = layer
  end
  if #colliding > 0 and surface.count_entities_filtered({area = {{x + 0.01, y + 0.01}, {x + 0.99, y + 0.99}},
    collision_mask = colliding}) > 0 then
    return nil
  end
  return {tile = tile.name, position = {x, y}}
end

-- Where a building goes: its near edge on the tile in front, reaching forward
-- and, if wider than a tile, to the chosen side. Or, for an item that places
-- a tile, where that goes ({tile, position}).
local function placement(state, name)
  local entity = state.entity
  local item = prototypes.item[name]
  if item and item.place_as_tile_result then
    return tile_placement(state, item)
  end
  local result = item and item.place_result
  if not result then
    return nil
  end
  local spot, vector = build_spot(state)
  local direction = rotations[state.rotation]
  local width, height = result.tile_width, result.tile_height
  if direction == defines.direction.east or direction == defines.direction.west then
    width, height = height, width
  end
  local along, across = height, width
  if vector.x ~= 0 then
    along, across = width, height
  end
  local side = state.side == "left" and {x = vector.y, y = -vector.x} or {x = -vector.y, y = vector.x}
  local spec = {
    name = result.name,
    position = {
      x = spot.x + vector.x * (along - 1) / 2 + side.x * (across - 1) / 2,
      y = spot.y + vector.y * (along - 1) / 2 + side.y * (across - 1) / 2
    },
    direction = direction,
    force = entity.force
  }
  if entity.surface.can_place_entity(spec) then
    return spec
  end
end

local pole_wire_ids = {defines.wire_connector_id.pole_copper, defines.wire_connector_id.circuit_red,
  defines.wire_connector_id.circuit_green}

-- The platform (squares by key) under the builder and under the pole it
-- built; nil if neither is on mobile floor.
local function platform_of(builder_entity, pole)
  local squares = platform.connected(builder_entity.surface, builder_entity.position)
  local under_pole = platform.connected(pole.surface, pole.position)
  if squares and under_pole then
    for k, square in pairs(under_pole) do
      squares[k] = square
    end
  end
  return squares or under_pole
end

local function on(squares, entity)
  return squares[math.floor(entity.position.x) .. "," .. math.floor(entity.position.y)] ~= nil
end

-- Wires between a pole on the platform and one off it, both within the new
-- pole's reach, go through the new pole instead: A-B becomes A-pole-B, so the
-- platform's link to the poles it left behind runs through the last one laid.
-- A wire stays as it was if the new pole can't take both ends.
local function reroute_wires(builder_entity, pole)
  local squares = platform_of(builder_entity, pole)
  if not squares then
    return
  end
  local radius = pole.prototype.get_max_wire_distance(pole.quality) + 1
  for _, near in pairs(pole.surface.find_entities_filtered({type = "electric-pole", position = pole.position,
    radius = radius})) do
    if near ~= pole and on(squares, near) then
      for _, id in ipairs(pole_wire_ids) do
        local from = near.get_wire_connector(id, false)
        local through = pole.get_wire_connector(id, true)
        for _, connection in pairs(from and from.real_connections or {}) do
          local to, origin = connection.target, connection.origin
          local far = to.owner
          if far ~= pole and far.type == "electric-pole" and not on(squares, far)
            and to.wire_connector_id == id then
            local had_from, had_to = through.is_connected_to(from, origin), through.is_connected_to(to, origin)
            local made_from = had_from or through.connect_to(from, true, origin)
            local made_to = made_from and (had_to or through.connect_to(to, true, origin))
            if made_from and made_to then
              from.disconnect_from(to, origin)
            elseif made_from and not had_from then
              through.disconnect_from(from, origin)
            end
          end
        end
      end
    end
  end
end

-- Wires a newly built pole to the nearest pole it connected to that has a wire
-- of that colour. Only the nearest, so two networks don't merge. Not for a
-- colour it already has (from rerouting).
local function carry_wires(pole)
  local copper = pole.get_wire_connector(defines.wire_connector_id.pole_copper, false)
  for _, id in ipairs(wire_ids) do
    local own = pole.get_wire_connector(id, false)
    local nearest, best = nil, math.huge
    for _, connection in pairs((not own or own.connection_count == 0) and copper and copper.connections or {}) do
      local other = connection.target.owner
      local wire = other.get_wire_connector(id, false)
      local away = (other.position.x - pole.position.x) ^ 2 + (other.position.y - pole.position.y) ^ 2
      if wire and wire.connection_count > 0 and away < best then
        nearest, best = wire, away
      end
    end
    if nearest then
      pole.get_wire_connector(id, true).connect_to(nearest, false)
    end
  end
end

-- What's at the pickup spot, as item names.
local function offered(entity)
  local names = {}
  -- Looked up by position: `pickup_target` stays empty while the inserter is
  -- held still.
  for _, target in pairs(entity.surface.find_entities_filtered({position = entity.pickup_position})) do
    if belt_types[target.type] then
      for index = 1, target.get_max_transport_line_index() do
        for _, item in pairs(target.get_transport_line(index).get_contents()) do
          names[#names + 1] = item.name
        end
      end
    elseif target.type ~= "character" then
      local inventory = target.get_inventory(defines.inventory.chest) or target.get_output_inventory()
      for _, item in pairs(inventory and inventory.get_contents() or {}) do
        names[#names + 1] = item.name
      end
    end
  end
  return names
end

local function update(state)
  local entity = state.entity
  local chest = chest_of(state)
  local inventory = chest.get_inventory(defines.inventory.chest)
  for _, item in ipairs(inventory.get_contents()) do
    local spec = placement(state, item.name)
    if spec and spec.tile == pusher_config.floor_tile then
      platform.lay_floor(entity.surface, {spec.position}, true)
      inventory.remove({name = item.name, count = 1})
    elseif spec and spec.tile then
      entity.surface.set_tiles({{name = spec.tile, position = spec.position}}, true, false, true, true)
      inventory.remove({name = item.name, count = 1})
    elseif spec then
      spec.raise_built = true
      local built = entity.surface.create_entity(spec)
      inventory.remove({name = item.name, count = 1})
      if built and built.type == "electric-pole" then
        reroute_wires(entity, built)
        carry_wires(built)
      end
    end
  end
  if entity.held_stack.valid_for_read then
    entity.disabled_by_script = false
    return
  end
  for _, name in ipairs(inventory.is_empty() and offered(entity) or {}) do
    if placement(state, name) then
      entity.use_filters = true
      entity.set_filter(1, {name = name})
      entity.disabled_by_script = false
      return
    end
  end
  entity.disabled_by_script = true
end

function builder.tick()
  for unit_number, state in pairs(builders()) do
    if state.entity.valid then
      update(state)
    else
      remove_chest(state)
      builders()[unit_number] = nil
    end
  end
end

-- Turned with a platform: it builds turned the same way.
function builder.turn(entity, clockwise)
  local state = builders()[entity.unit_number]
  if state then
    state.rotation = (state.rotation - 1 + (clockwise and 1 or 3)) % 4 + 1
  end
end

function builder.after_move(entity)
  local state = builders()[entity.unit_number]
  if state then
    chest_of(state)
  end
end

-- The settings, in a panel beside the inserter's window.
local panel_name = "ttc-builder-panel"

local anchor = {
  gui = defines.relative_gui_type.inserter_gui,
  position = defines.relative_gui_position.right,
  name = pusher_config.builder,
  ghost_mode = "both"
}

local function show_panel(player, entity)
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
      caption = {"mobile-platforms.builder-title"},
      direction = "vertical",
      anchor = anchor
    })
    frame.add({type = "label", caption = {"mobile-platforms.builder-rotation"}})
    frame.add({type = "drop-down", name = "ttc-builder-rotation", items = {
      {"mobile-platforms.builder-north"}, {"mobile-platforms.builder-east"}, {"mobile-platforms.builder-south"}, {"mobile-platforms.builder-west"}
    }, selected_index = 1})
    frame.add({type = "label", caption = {"mobile-platforms.builder-side"}})
    frame.add({type = "drop-down", name = "ttc-builder-side", items = {{"mobile-platforms.builder-left"}, {"mobile-platforms.builder-right"}},
      selected_index = 1})
  end
  if not frame["ttc-builder-long"] then
    -- Missing from panels made before it existed.
    frame.add({type = "checkbox", name = "ttc-builder-long", state = false, caption = {"mobile-platforms.builder-long"},
      tooltip = {"mobile-platforms.builder-long-tooltip"}})
  end
  local settings = entity_settings.get(entity)
  if settings then
    frame["ttc-builder-rotation"].selected_index = settings.rotation or 1
    frame["ttc-builder-side"].selected_index = settings.side == "right" and 2 or 1
    frame["ttc-builder-long"].state = settings.long == true
  end
end

function builder.on_gui_opened(event)
  local entity = event.entity
  if entity_settings.is(entity, tag_key) then
    show_panel(game.get_player(event.player_index), entity)
  end
end

function builder.on_selection_changed(event)
  local element = event.element
  if not (element.valid and element.name:find("^ttc%-builder%-")) then
    return
  end
  local opened = entity_settings.opened(game.get_player(event.player_index), tag_key)
  if not opened then
    return
  end
  if element.name == "ttc-builder-rotation" then
    entity_settings.set(opened, {rotation = element.selected_index})
  else
    entity_settings.set(opened, {side = element.selected_index == 1 and "left" or "right"})
  end
end

function builder.on_gui_changed(event)
  local element = event.element
  if not (element.valid and element.name == "ttc-builder-long") then
    return
  end
  local opened = entity_settings.opened(game.get_player(event.player_index), tag_key)
  if opened then
    entity_settings.set(opened, {long = element.state})
  end
end

-- Rotated by a player: its hand turns back to the set reach.
function builder.on_rotated(entity)
  local state = entity.valid and builders()[entity.unit_number]
  if state then
    chest_of(state)
  end
end

-- For scenarios and the engine test: options = {rotation = 1..4, side, long}.
function builder.set_options(unit_number, options)
  local state = builders()[unit_number]
  if state then
    state.rotation = options.rotation or state.rotation
    state.side = options.side or state.side
    if options.long ~= nil then
      state.reach = options.long and 2 or 1
      if state.entity.valid then
        chest_of(state)
      end
    end
  end
end

return builder
