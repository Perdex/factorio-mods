-- Deconstructor inserters: the builder inserter's opposite. It takes apart the
-- building at its pickup spot and drops what it was made of, and what it
-- held, at its drop spot (on a belt, into a chest, or on the ground).
-- First it empties the building, a handful a swing: every inventory (inputs,
-- outputs, fuel, modules, ...) or a belt's lanes. Only once it's empty does it
-- mine it, and hands out the building and anything left over the same way.
-- With no building there, it takes up the placed tile under its pickup spot
-- (mobile floor, concrete, ...: any tile that can be mined), leaving the ground
-- it covered, if nothing stands on it.
-- Optionally (on by default, its window's checkbox), the building is marked
-- for deconstruction as the first handful is taken: that stops it working,
-- and if robots get to it first, it's taken apart all the same.
-- The script fills the inserter's hand. The inserter never grabs anything on
-- its own: it's filtered to an item that never exists, and its pickup target
-- is a hidden empty chest on its pickup spot, not the building (an inserter
-- whose pickup target is marked for deconstruction stands still, and the
-- engine would pick the building again as soon as it was cleared). The setting
-- also lives on its ghosts and in blueprints (runtime/entity_settings.lua).
local entity_settings = require("runtime.entity_settings")
local platform = require("runtime.platform")
local pusher_config = require("shared.pusher")

local deconstructor = {}

local belt_types = {["transport-belt"] = true, ["underground-belt"] = true, ["splitter"] = true, ["loader-1x1"] = true,
  ["loader"] = true, ["linked-belt"] = true}
-- Never taken apart: these aren't buildings, or aren't anyone's to take.
local skipped_types = {["character"] = true, ["entity-ghost"] = true, ["tile-ghost"] = true,
  ["item-request-proxy"] = true, ["resource"] = true, ["corpse"] = true, ["character-corpse"] = true,
  ["deconstructible-tile-proxy"] = true, ["cliff"] = true}
-- Stand on a tile without being in the way of taking it up.
local rider_types = {["character"] = true, ["car"] = true, ["spider-vehicle"] = true, ["item-entity"] = true,
  ["entity-ghost"] = true}
-- What mining it gives, plus what it still held, fits in this many slots.
local buffer_size = 64

local function deconstructors()
  storage.deconstructors = storage.deconstructors or {}
  return storage.deconstructors
end

function deconstructor.handles(entity)
  return entity.name == pusher_config.deconstructor
end

function deconstructor.register(entity)
  entity.disabled_by_script = true
  entity.use_filters = true
  entity.inserter_filter_mode = "whitelist"
  entity.set_filter(1, {name = pusher_config.deconstructor_nothing})
  deconstructors()[entity.unit_number] = {entity = entity, mark = true}
end

function deconstructor.adopt(entity)
  if not deconstructors()[entity.unit_number] then
    deconstructor.register(entity)
  end
end

local tag_key = "ttc_deconstructor"

entity_settings.register(tag_key, {
  names = {pusher_config.deconstructor},
  keys = {mark = entity_settings.boolean},
  get = function(entity)
    local state = deconstructors()[entity.unit_number]
    return state and {mark = state.mark}
  end,
  set = function(entity, settings)
    local state = deconstructors()[entity.unit_number]
    if state and settings.mark ~= nil then
      state.mark = settings.mark
    end
  end
})

local function remove_chest(state)
  if state.chest and state.chest.valid then
    state.chest.destroy()
  end
  state.chest = nil
end

-- The hidden chest on the pickup spot, kept there as the inserter moves or
-- turns, and kept as its pickup target.
local function hold_pickup(state)
  local entity = state.entity
  local spot = entity.pickup_position
  local chest = state.chest
  if not (chest and chest.valid) then
    chest = entity.surface.create_entity({name = pusher_config.deconstructor_chest, position = spot,
      force = entity.force})
    chest.destructible = false
    state.chest = chest
  elseif chest.position.x ~= spot.x or chest.position.y ~= spot.y then
    chest.teleport(spot)
  end
  if entity.pickup_target ~= chest then
    entity.pickup_target = chest
  end
end

local function release_buffer(state, entity, buffer)
  local held = state.buffer
  if held and held.valid then
    for slot = 1, #held do
      local stack = held[slot]
      if stack.valid_for_read then
        if buffer then
          buffer.insert(stack)
        else
          entity.surface.spill_item_stack({position = entity.position, stack = stack, allow_belts = false})
        end
      end
    end
    held.destroy()
  end
  state.buffer = nil
end

function deconstructor.unregister(entity, buffer)
  local state = deconstructors()[entity.unit_number]
  if state then
    release_buffer(state, entity, buffer)
    remove_chest(state)
    deconstructors()[entity.unit_number] = nil
  end
end

-- The building at the pickup spot that it may take apart: its own force's,
-- or neutral (trees, rocks), minable, and not one of a mod's hidden helpers.
-- First what covers the pickup spot itself, then anything over its tile:
-- trees and rocks stand anywhere, and a tree's trunk is small.
local function target_of(entity)
  local spot = entity.pickup_position
  local x, y = math.floor(spot.x), math.floor(spot.y)
  for _, search in ipairs({{position = spot}, {area = {{x + 0.05, y + 0.05}, {x + 0.95, y + 0.95}}}}) do
    for _, found in pairs(entity.surface.find_entities_filtered(search)) do
      local prototype = found.prototype
      if found ~= entity and not skipped_types[found.type] and found.minable_flag
        and prototype.mineable_properties.minable and not prototype.flags["not-deconstructable"]
        and (found.force == entity.force or found.force.name == "neutral") then
        return found
      end
    end
  end
end

-- The placed tile under the pickup spot that it may take up, as {x, y}: one
-- that can be mined, with nothing on it but what a platform passes by (and,
-- unless the ground under it is solid, people and vehicles).
local function tile_target_of(entity)
  local surface = entity.surface
  local x, y = math.floor(entity.pickup_position.x), math.floor(entity.pickup_position.y)
  local tile = surface.get_tile(x, y)
  if not (tile.valid and tile.prototype.mineable_properties.minable) then
    return nil
  end
  local solid_under = prototypes.tile[platform.covered(surface, x, y)].collision_mask.layers.player
  for _, found in pairs(surface.find_entities_filtered({area = {{x + 0.01, y + 0.01}, {x + 0.99, y + 0.99}}})) do
    if found ~= entity and not platform.passive(found) and (solid_under or not rider_types[found.type]) then
      return nil
    end
  end
  return {x, y}
end

-- How many items a swing carries.
local function hand_size(entity)
  return 1 + entity.force.inserter_stack_size_bonus
end

-- Puts up to a handful of `stack` in the hand: the stack itself (keeping
-- what's on it: a blueprint, an armor's equipment) when it all fits.
local function take(entity, stack)
  local hand = entity.held_stack
  local size = hand_size(entity)
  if stack.count <= size then
    return hand.transfer_stack(stack)
  end
  if hand.set_stack({name = stack.name, quality = stack.quality, count = size}) then
    stack.count = stack.count - size
    return true
  end
  return false
end

local function take_from_inventories(entity, target)
  for index = 1, target.get_max_inventory_index() do
    local inventory = target.get_inventory(index)
    if inventory then
      for slot = 1, #inventory do
        local stack = inventory[slot]
        if stack.valid_for_read and take(entity, stack) then
          return true
        end
      end
    end
  end
  return false
end

local function take_from_belt(entity, target)
  for line_index = 1, target.get_max_transport_line_index() do
    local line = target.get_transport_line(line_index)
    for _, item in pairs(line.get_contents()) do
      local count = math.min(item.count, hand_size(entity))
      if entity.held_stack.set_stack({name = item.name, quality = item.quality, count = count}) then
        line.remove_item({name = item.name, quality = item.quality, count = count})
        return true
      end
    end
  end
  return false
end

-- A handful from what mining gave.
local function take_from_buffer(entity, state)
  local held = state.buffer
  if not (held and held.valid) then
    return false
  end
  for slot = 1, #held do
    local stack = held[slot]
    if stack.valid_for_read and take(entity, stack) then
      return true
    end
  end
  held.destroy()
  state.buffer = nil
  return false
end

-- The building is empty: mined into the buffer, and away.
local function mine(state, target)
  local held = state.buffer
  if not (held and held.valid) then
    held = game.create_inventory(buffer_size)
    state.buffer = held
  end
  return target.mine({inventory = held, force = true, raise_destroyed = true})
end

-- The tile is taken up: what mining it gives into the buffer, and the ground
-- it covered back.
local function mine_tile(state, entity, square)
  local surface = entity.surface
  local tile = surface.get_tile(square[1], square[2])
  local held = state.buffer
  if not (held and held.valid) then
    held = game.create_inventory(buffer_size)
    state.buffer = held
  end
  for _, product in pairs(tile.prototype.mineable_properties.products or {}) do
    if product.type == "item" and (not product.probability or math.random() < product.probability) then
      local count = product.amount or math.random(product.amount_min or 1, product.amount_max or 1)
      if count > 0 then
        held.insert({name = product.name, count = count})
      end
    end
  end
  for _, proxy in pairs(surface.find_entities_filtered({type = "deconstructible-tile-proxy",
    position = {square[1] + 0.5, square[2] + 0.5}})) do
    proxy.destroy()
  end
  surface.set_tiles({{name = platform.covered(surface, square[1], square[2]), position = square}}, true, false, true,
    true)
  return true
end

-- Whether its hand waits at the pickup spot, ready for a handful.
local function at_pickup(entity)
  local hand, pickup = entity.held_stack_position, entity.pickup_position
  return (hand.x - pickup.x) ^ 2 + (hand.y - pickup.y) ^ 2 < 0.04
end

local function update(state)
  local entity = state.entity
  hold_pickup(state)
  if entity.held_stack.valid_for_read or not at_pickup(entity) then
    -- Carrying a handful, or coming back for the next.
    entity.disabled_by_script = false
    return
  end
  local filled = take_from_buffer(entity, state)
  if not filled then
    local target = target_of(entity)
    if target then
      if belt_types[target.type] then
        filled = take_from_belt(entity, target)
      else
        filled = take_from_inventories(entity, target)
      end
      if filled and state.mark and not target.to_be_deconstructed() then
        -- Stops it working; robots that get there first take it apart.
        target.order_deconstruction(entity.force)
      end
      if not filled and mine(state, target) then
        filled = take_from_buffer(entity, state)
      end
    else
      local square = tile_target_of(entity)
      if square and mine_tile(state, entity, square) then
        filled = take_from_buffer(entity, state)
      end
    end
  end
  entity.disabled_by_script = not filled
end

-- Kept on its hidden chest every tick, so it never takes the building for
-- its pickup target in between.
function deconstructor.on_tick()
  for _, state in pairs(deconstructors()) do
    local entity, chest = state.entity, state.chest
    if entity.valid and chest and chest.valid and entity.pickup_target ~= chest then
      entity.pickup_target = chest
    end
  end
end

function deconstructor.tick()
  for unit_number, state in pairs(deconstructors()) do
    if state.entity.valid then
      update(state)
    else
      if state.buffer and state.buffer.valid then
        state.buffer.destroy()
      end
      remove_chest(state)
      deconstructors()[unit_number] = nil
    end
  end
end

-- The setting, in a panel beside the inserter's window.
local panel_name = "ttc-deconstructor-panel"

local anchor = {
  gui = defines.relative_gui_type.inserter_gui,
  position = defines.relative_gui_position.right,
  name = pusher_config.deconstructor,
  ghost_mode = "both"
}

local function show_panel(player, entity)
  local frame = player.gui.relative[panel_name]
  if not frame then
    frame = player.gui.relative.add({
      type = "frame",
      name = panel_name,
      caption = {"mobile-platforms.deconstructor-title"},
      direction = "vertical",
      anchor = anchor
    })
    frame.add({type = "checkbox", name = "ttc-deconstructor-mark", state = true,
      caption = {"mobile-platforms.deconstructor-mark"}, tooltip = {"mobile-platforms.deconstructor-mark-tooltip"}})
  end
  local settings = entity_settings.get(entity)
  if settings then
    frame["ttc-deconstructor-mark"].state = settings.mark ~= false
  end
end

function deconstructor.on_gui_opened(event)
  local entity = event.entity
  if entity_settings.is(entity, tag_key) then
    show_panel(game.get_player(event.player_index), entity)
  end
end

function deconstructor.on_gui_changed(event)
  local element = event.element
  if not (element.valid and element.name == "ttc-deconstructor-mark") then
    return
  end
  local opened = entity_settings.opened(game.get_player(event.player_index), tag_key)
  if opened then
    entity_settings.set(opened, {mark = element.state})
  end
end

-- For scenarios and the engine test: options = {mark}.
-- Moved or turned with a platform: the hidden chest goes along.
function deconstructor.after_move(entity)
  local state = deconstructors()[entity.unit_number]
  if state then
    hold_pickup(state)
  end
end

function deconstructor.set_options(unit_number, options)
  local state = deconstructors()[unit_number]
  if state and options.mark ~= nil then
    state.mark = options.mark
  end
end

return deconstructor
