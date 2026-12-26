-- Mobile Platforms' events: pushers, rotators, builder and deconstructor
-- inserters and laser rangers register
-- when built and go when removed; their windows' panels; settings on ghosts,
-- in blueprints and copy-paste (runtime/entity_settings.lua).
local builder = require("runtime.builder")
local deconstructor = require("runtime.deconstructor")
local entity_settings = require("runtime.entity_settings")
local laser_ranger = require("runtime.laser_ranger")
local laser_ranger_config = require("shared.laser_ranger")
local platform = require("runtime.platform")
local pusher = require("runtime.pusher")
local pusher_config = require("shared.pusher")
local rotator = require("runtime.rotator")
local signals = require("runtime.signals")

local function on_built(event)
  local entity = event.entity
  if not (entity and entity.valid) then
    return
  end
  if pusher.handles(entity) then
    pusher.register(entity)
  elseif rotator.handles(entity) then
    rotator.register(entity)
  elseif builder.handles(entity) then
    builder.register(entity)
  elseif deconstructor.handles(entity) then
    deconstructor.register(entity)
  elseif laser_ranger.handles(entity) then
    laser_ranger.register(entity)
  end
  -- Built from a ghost or blueprint: its settings come with it.
  if entity.valid then
    entity_settings.on_built(entity, event.tags)
  end
end

local function on_removed(event)
  local entity = event.entity
  if not (entity and entity.valid) then
    return
  end
  -- Its settings, for what may be built over it (a faster tier).
  if event.name == defines.events.on_player_mined_entity or event.name == defines.events.on_robot_mined_entity then
    entity_settings.on_mined(entity)
  end
  if pusher.handles(entity) then
    pusher.unregister(entity)
  elseif rotator.handles(entity) then
    rotator.unregister(entity)
  elseif builder.handles(entity) then
    builder.unregister(entity, event.buffer)
  elseif deconstructor.handles(entity) then
    deconstructor.unregister(entity, event.buffer)
  elseif laser_ranger.handles(entity) then
    laser_ranger.unregister(entity)
  end
end

-- Picks up the buildings already on the map: in a new game none, in a save
-- from before this mod (when they were part of To the Core) all of them, with
-- their settings back to the defaults.
local function rescan()
  local names = {pusher_config.builder, pusher_config.deconstructor, pusher_config.rotator.name,
    laser_ranger_config.name}
  for name in pairs(pusher_config.tiers) do
    names[#names + 1] = name
  end
  for _, surface in pairs(game.surfaces) do
    for _, entity in pairs(surface.find_entities_filtered({name = names})) do
      if pusher.handles(entity) then
        pusher.adopt(entity)
      elseif rotator.handles(entity) then
        rotator.adopt(entity)
      elseif builder.handles(entity) then
        builder.adopt(entity)
      elseif deconstructor.handles(entity) then
        deconstructor.adopt(entity)
      elseif laser_ranger.handles(entity) then
        laser_ranger.adopt(entity)
      end
    end
  end
end

script.on_init(rescan)
script.on_configuration_changed(rescan)

remote.add_interface("mobile-platforms", {
  -- The "push other forces' buildings" setting, for scenarios.
  set_push_foreign = function(enabled)
    settings.global["mobile-platforms-push-foreign"] = {value = enabled}
  end,
  -- What a pusher's panel sets: options = {read_moved}.
  set_pusher_options = function(unit_number, options)
    pusher.set_options(unit_number, options)
  end,
  -- What a builder inserter's panel sets: options = {rotation = 1..4, side, long}.
  set_builder_options = function(unit_number, options)
    builder.set_options(unit_number, options)
  end,
  -- What a deconstructor inserter's panel sets: options = {mark}.
  set_deconstructor_options = function(unit_number, options)
    deconstructor.set_options(unit_number, options)
  end,
  -- What a rotator's buttons do: way = "clockwise" or "anticlockwise".
  rotate_platform = function(unit_number, way)
    rotator.request(unit_number, way)
  end,
  -- How many times a rotator has turned.
  rotator_turns = function(unit_number)
    return rotator.turns(unit_number)
  end,
  -- The panel settings of a builder inserter or pusher, or of its ghost.
  get_settings = function(entity)
    return entity_settings.get(entity)
  end,
  -- What copy-paste does between two of them.
  paste_settings = function(source, destination)
    entity_settings.on_settings_pasted({source = source, destination = destination})
  end,
  -- What setting up a blueprint does: puts their settings in it.
  tag_blueprint = function(blueprint, mapping)
    entity_settings.tag_blueprint(blueprint, mapping)
  end,
  -- A laser ranger measured now: the distance it puts out (nil: nothing
  -- solid within range).
  read_laser_ranger = function(entity)
    return laser_ranger.read(entity)
  end
})

script.on_event({
  defines.events.on_built_entity,
  defines.events.on_robot_built_entity,
  defines.events.script_raised_built,
  defines.events.script_raised_revive
}, on_built)
script.on_event({
  defines.events.on_player_mined_entity,
  defines.events.on_robot_mined_entity,
  defines.events.on_entity_died,
  defines.events.script_raised_destroy
}, on_removed)
-- Mobile floor taken up by hand or robot: what it had moved over comes back.
script.on_event({
  defines.events.on_player_mined_tile,
  defines.events.on_robot_mined_tile
}, function(event)
  local names = platform.forget(event.surface_index, event.tiles)
  local back = {}
  for i, tile in ipairs(event.tiles) do
    if names[i] and tile.old_tile.name == pusher_config.floor_tile then
      back[#back + 1] = {name = names[i], position = tile.position}
    end
  end
  if #back > 0 then
    game.surfaces[event.surface_index].set_tiles(back, true, false, true, true)
  end
end)
-- Anything else built there: what was under the floor is gone.
script.on_event({
  defines.events.on_player_built_tile,
  defines.events.on_robot_built_tile,
  defines.events.script_raised_set_tiles
}, function(event)
  platform.forget(event.surface_index, event.tiles)
end)
script.on_event({
  defines.events.on_surface_deleted,
  defines.events.on_surface_cleared
}, function(event)
  platform.forget_surface(event.surface_index)
end)
script.on_event(defines.events.on_gui_opened, function(event)
  pusher.on_gui_opened(event)
  builder.on_gui_opened(event)
  deconstructor.on_gui_opened(event)
  rotator.on_gui_opened(event)
  laser_ranger.on_gui_opened(event)
end)
script.on_event({
  defines.events.on_gui_checked_state_changed,
  defines.events.on_gui_elem_changed
}, function(event)
  pusher.on_gui_changed(event)
  builder.on_gui_changed(event)
  deconstructor.on_gui_changed(event)
end)
script.on_event(defines.events.on_gui_selection_state_changed, builder.on_selection_changed)
script.on_event(defines.events.on_gui_click, rotator.on_gui_click)
script.on_event(defines.events.on_entity_settings_pasted, function(event)
  entity_settings.on_settings_pasted(event)
  laser_ranger.on_entity_changed(event.destination)
end)
script.on_event(defines.events.on_player_rotated_entity, function(event)
  laser_ranger.on_entity_changed(event.entity)
  builder.on_rotated(event.entity)
end)
script.on_event(defines.events.on_player_setup_blueprint, entity_settings.on_player_setup_blueprint)
script.on_event({
  defines.events.on_pre_player_mined_item,
  defines.events.on_marked_for_deconstruction
}, entity_settings.on_removed_by_player)
script.on_event(defines.events.on_undo_applied, entity_settings.on_undo_applied)
script.on_event(defines.events.on_tick, function()
  signals.end_pulses()
  entity_settings.tag_undo()
  rotator.on_tick()
  deconstructor.on_tick()
end)
script.on_nth_tick(10, function()
  pusher.tick()
  builder.tick()
  deconstructor.tick()
  rotator.tick()
  laser_ranger.tick()
end)
