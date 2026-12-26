local bore = require("runtime.bore")
local bore_config = require("shared.bore")
local deep = require("runtime.deep")
local eggs = require("runtime.eggs")
local entity_settings = require("runtime.entity_settings")
local layers = require("runtime.layers")
local holes = require("runtime.holes")
local hole_drill = require("runtime.hole_drill")
local silo = require("runtime.silo")
local silo_config = require("shared.silo")
local progression = require("runtime.progression")
local radar = require("runtime.radar")
local pollution = require("runtime.pollution")
local radiation = require("runtime.radiation")
local radar_config = require("shared.radar")
local shaft = require("runtime.shaft")
local signals = require("runtime.signals")
local stairs = require("runtime.stairs")
local stranded = require("runtime.stranded")
local transfer = require("runtime.transfer")
local build_preview = require("runtime.build_preview")
local low_pipe = require("runtime.low_pipe")
local tunnel = require("runtime.tunnel")
local unloader = require("runtime.unloader")
local layer_configs = require("shared.layers")
local veins = require("runtime.veins")
local winnower = require("runtime.winnower")

-- A normal start has nothing but what survived the crash: the player's pistol
-- and a magazine's worth of ammunition, the core drill, a few wooden drill
-- heads and resource radars for floors 1 and 2 in the ship, and in the
-- wreckage a little coal to start the drill with, 15 iron plates salvaged
-- from the hull and a resource radar for floor 3. Wood and stone come from
-- trees and rocks.
local starter = {
  player = {pistol = 1, ["firearm-magazine"] = 10},
  ship = {["ttc-core-drill"] = 1, ["ttc-wooden-drill-head"] = 5, [radar_config.radars[1].item] = 1,
    [radar_config.radars[2].item] = 1},
  debris = {coal = 2, ["iron-plate"] = 15, [radar_config.radars[3].item] = 1}
}

local function state()
  storage.ttc = storage.ttc or {}
  storage.ttc.bores = storage.ttc.bores or {}
  storage.ttc.core_drills = storage.ttc.core_drills or {}
  storage.ttc.shafts = storage.ttc.shafts or {}
  storage.ttc.last_teleport = storage.ttc.last_teleport or {}
  return storage.ttc
end

local function enable_starter_recipes(force)
  local names = {}
  -- A bore takes any drill head; saves from when dig recipes were locked
  -- behind technologies get them enabled here.
  for head_name in pairs(bore_config.heads) do
    names[#names + 1] = bore_config.recipe_name(head_name)
  end
  for _, name in ipairs(names) do
    local recipe = force.recipes[name]
    if recipe then
      recipe.enabled = true
    end
  end
end

-- Freeplay hands out the kit through its crash site; other scenarios get it
-- straight into the first player's inventory.
local function set_up_crash_site()
  if not remote.interfaces["freeplay"] then
    return
  end
  local items = starter
  remote.call("freeplay", "set_created_items", items.player)
  remote.call("freeplay", "set_ship_items", items.ship)
  remote.call("freeplay", "set_debris_items", items.debris)
  -- Freeplay's intro (after the crash cutscene) tells this world's story,
  -- not "this is Factorio freeplay".
  remote.call("freeplay", "set_custom_intro_message", {"ttc.starter-instructions"})
  storage.ttc.crash_site_kit = true
end

local function on_player_created(event)
  local player = game.get_player(event.player_index)
  if not player then
    return
  end

  if not storage.ttc.crash_site_kit and not storage.ttc.kit_given then
    storage.ttc.kit_given = true
    for _, part in pairs(starter) do
      for name, count in pairs(part) do
        player.insert({name = name, count = count})
      end
    end
  end
  enable_starter_recipes(player.force)
  radiation.equip(player)
  -- Also in the chat log, unless freeplay's intro already put it there
  -- (in multiplayer it prints instead of showing a dialog).
  if not (storage.ttc.crash_site_kit and game.is_multiplayer()) then
    player.print({"ttc.starter-instructions"})
  end
end

-- Winnowers let the wind carry dust away, and rockets need somewhere to fly:
-- both need open sky, so on a floor they are taken back down.
local function needs_open_sky(entity, player)
  if not layers.of_surface(entity.surface) then
    return
  end
  local surface, position, name = entity.surface, entity.position, entity.name
  local localised_name = entity.prototype.localised_name
  local items = entity.prototype.items_to_place_this
  local stack = {name = items and items[1] and items[1].name or name, count = 1}
  entity.destroy()
  if not (player and player.insert(stack) > 0) then
    surface.spill_item_stack({position = position, stack = stack, allow_belts = false})
  end
  if player then
    player.create_local_flying_text({text = {"ttc.needs-open-sky", localised_name}, position = position})
  end
end

-- `from_below`: as built by a player building from below (for the engine
-- test, which has no players).
local function on_built(event, from_below)
  local entity = event.entity
  if not (entity and entity.valid) then
    return
  end

  -- Built by a player or robot on the radioactive surface: kept, but what
  -- isn't made for it slowly breaks (runtime/radiation.lua).
  local by_hand = event.name == defines.events.on_built_entity or event.name == defines.events.on_robot_built_entity
  if by_hand then
    radiation.on_built(entity, event.player_index and game.get_player(event.player_index))
  end
  -- The silo's stake, however it's built; the shaft it reserves keeps out
  -- what players and robots build (runtime/silo.lua).
  if entity.valid and (by_hand or entity.name == silo_config.stake) then
    if not silo.on_built(entity, event.player_index and game.get_player(event.player_index)) then
      return
    end
  end
  if not entity.valid then
    return
  end
  -- Stairs go beside holes, their partner below (runtime/stairs.lua).
  -- Built from below, the flight up and its flight down above.
  if entity.name == stairs.names[1] then
    local player = event.player_index and game.get_player(event.player_index)
    from_below = from_below or (by_hand and transfer.builds_from_below(player))
    -- Built from below, what was placed makes way for the pair (made by
    -- script): nothing more to do with it.
    if not stairs.on_built(entity, player, from_below) or not entity.valid then
      return
    end
  end

  if entity.type == "entity-ghost" then
    transfer.on_ghost_built(entity, event.player_index and game.get_player(event.player_index))
    if entity.valid then
      low_pipe.on_built(entity)
    end
    return
  end

  if entity.name == shaft.drill_name then
    shaft.register(entity)
  elseif bore.handles(entity) then
    bore.register(entity)
  elseif unloader.handles(entity) then
    unloader.register(entity)
  elseif hole_drill.handles(entity) then
    hole_drill.register(entity)
  elseif transfer.handles(entity) then
    transfer.on_built(entity, event.player_index and game.get_player(event.player_index))
  elseif entity.name == pollution.vent_name then
    pollution.on_vent_built(entity, event.player_index and game.get_player(event.player_index))
  elseif entity.name == pollution.pump_name then
    -- Only up top; there it draws air (runtime/pollution.lua).
    needs_open_sky(entity, event.player_index and game.get_player(event.player_index))
    if entity.valid then
      pollution.register(entity)
    end
  elseif pollution.handles(entity) then
    pollution.register(entity)
  elseif entity.name == "ttc-winnower" or entity.name == "ttc-electric-duster" or entity.type == "rocket-silo" then
    needs_open_sky(entity, event.player_index and game.get_player(event.player_index))
  end
  if entity.valid then
    winnower.on_changed(entity)
    low_pipe.on_built(entity)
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

  if shaft.handles(entity) then
    shaft.unregister(entity, event.buffer)
  elseif bore.handles(entity) then
    bore.unregister(entity)
  elseif hole_drill.handles(entity) then
    hole_drill.unregister(entity)
  elseif transfer.handles(entity) then
    transfer.on_removed(entity, event.buffer, transfer.is_replaced(entity, event))
  elseif entity.name == stairs.names[1] or entity.name == stairs.names[2] then
    stairs.on_removed(entity)
  else
    silo.on_removed(entity)
  end
  winnower.on_changed(entity)
  -- Its neighbours' looks, once it's gone.
  low_pipe.later(entity)
end

local function on_rotated(event)
  local entity = event.entity
  if entity and entity.valid then
    winnower.on_changed(entity)
    low_pipe.later(entity)
  end
  if entity and entity.valid and bore.handles(entity) then
    bore.on_rotated(entity)
  elseif entity and entity.valid and unloader.handles(entity) then
    -- Turned to load: back to unloading.
    unloader.check(entity)
  elseif entity and entity.valid and (transfer.handles(entity) or entity.type == "entity-ghost") then
    -- R on a belt end (or its ghost) turns its link the other way.
    transfer.on_rotated(entity, event.player_index and game.get_player(event.player_index), event.previous_direction)
  elseif entity and entity.valid and (entity.name == stairs.names[1] or entity.name == stairs.names[2]) then
    -- Stairs keep the way they were built: their partner and holes match it.
    entity.direction = event.previous_direction
  end
end

-- Bumped when the walls' look changes: saves from before get theirs rebuilt
-- (the old pieces are gone with their prototypes).
local wall_style = 2

-- Saves from when pushers, rotators and builder inserters were part of this
-- mod: Mobile Platforms has taken them over (and picks them up itself); the
-- old records go, and the pushers' signal combinators with them.
local function hand_over_platforms()
  for _, state in pairs(storage.ttc.pushers or {}) do
    signals.remove(state)
  end
  storage.ttc.pushers, storage.ttc.rotators, storage.ttc.builders = nil, nil, nil
end

local function initialize()
  state()
  hand_over_platforms()
  bore.rescan()
  unloader.rescan()
  shaft.rescan()
  hole_drill.rescan()
  holes.migrate_manholes()
  transfer.migrate()
  radiation.initialize()
  pollution.initialize()
  low_pipe.migrate_risers()
  low_pipe.rescan()
  for _, layer in ipairs(layer_configs) do
    local surface = game.surfaces[layer.surface_name]
    if surface then
      layers.allow_enemies(surface)
    end
  end
  if storage.ttc.wall_style ~= wall_style then
    for _, layer in ipairs(layer_configs) do
      local surface = game.surfaces[layer.surface_name]
      if surface then
        tunnel.rebuild_all(surface)
      end
    end
    storage.ttc.wall_style = wall_style
  end
  -- Saves from before the silo's technologies: what stands keeps going.
  silo.research_built_stages()
  for _, force in pairs(game.forces) do
    -- Recipes match the researched technologies again, should an update
    -- have moved an unlock.
    force.reset_technology_effects()
    enable_starter_recipes(force)
  end
end

-- Lets other mods (and the engine test) ask where shaft stairs lead.
remote.add_interface("to-the-core", {
  -- Turns ore veins on or off, e.g. for tests and scenarios.
  set_veins = function(enabled)
    storage.veins_off = not enabled or nil
  end,
  -- A placed through-floor piece (or its ghost) as a player building from
  -- below would have it: its top end, returned, goes on the floor above.
  build_up = function(entity)
    return transfer.build_up(entity)
  end,
  -- A placed belt end as a player's R would leave it: its link going the
  -- other way. Returns the new top end.
  turn_belt_round = function(entity)
    return transfer.turn_round(entity)
  end,
  -- Placed stairs as a player building from below would have them (the
  -- flight up there, the flight down above): whether they were kept.
  build_stairs_up = function(entity)
    local surface, position = entity.surface, entity.position
    on_built({name = defines.events.on_built_entity, entity = entity}, true)
    return surface.find_entity(stairs.names[2], position) ~= nil
  end,
  -- Opens holes at positions on a surface, as a hole drill would: the count
  -- opened.
  open_holes = function(surface_index, positions)
    return holes.open(game.surfaces[surface_index], positions)
  end,
  -- The hits dealt so far to a tile not yet broken through.
  hole_tile_hits = function(surface_index, tile)
    return hole_drill.tile_hits(game.surfaces[surface_index], tile)
  end,
  -- What a hole drill's panel sets (its circuit options).
  hole_drill_options = function(unit_number, options)
    hole_drill.set_options(unit_number, options)
  end,
  -- Drops an entity standing on a hole through it now, without waiting for
  -- the next look: the surface it landed on.
  fall = function(entity)
    local target = holes.fall(entity)
    return target and target.name
  end,
  -- Whether a character is stranded below (runtime/stranded.lua), and
  -- since when.
  stranded = function(character)
    return stranded.state(character)
  end,
  -- What loading a save does to its manholes: each becomes a 2x2 hole.
  migrate_manholes = function()
    holes.migrate_manholes()
  end,
  -- Whether any floor has magma at a position (the stake's red preview).
  silo_magma_at = function(position)
    return silo.magma_at(position)
  end,
  -- An entity put through what a player building it meets in a silo's
  -- reserved shaft: whether it's still there.
  build_as_player = function(entity)
    return silo.on_built(entity, nil)
  end,
  -- For the engine test: a story's section put at a stage, and the
  -- sections' upkeep run once.
  silo_set_stage = function(force_index, story, stage)
    return silo.set_stage(silo.of_force(game.forces[force_index]), story, stage)
  end,
  -- What a launch from a silo does (the exhaust), without the launch.
  silo_launched = function(rocket_silo)
    silo.on_rocket_launched({rocket_silo = rocket_silo})
  end,
  silo_tend = function(force_index)
    silo.tend(silo.of_force(game.forces[force_index]))
  end,
  -- What the silo window says for each story of a force's silo.
  silo_rows = function(force_index)
    local record = silo.of_force(game.forces[force_index])
    local rows = {}
    for _, entry in ipairs(record and silo.progress(record) or {}) do
      rows[#rows + 1] = silo.row_text(entry)
    end
    return rows
  end,
  -- A force's silo: its stake's position, whether it's locked, and each
  -- story's progress.
  silo = function(force_index)
    local record = silo.of_force(game.forces[force_index])
    return record and {position = record.position, locked = record.locked == true,
      stake_story = record.stake_story or 0, stories = silo.progress(record)}
  end,
  vein_at = function(surface_index, position)
    local vein = veins.at(game.surfaces[surface_index], position)
    return vein and vein.name
  end,
  -- A floor's surface, made as a shaft breaking through would make it
  -- (enemies allowed, at the floor's evolution).
  floor_surface = function(floor)
    local surface = layers.surface(layer_configs[floor])
    layers.allow_enemies(surface)
    return surface.index
  end,
  -- Breaks the rock at positions as a bore's last hit on them would.
  break_rock = function(surface_index, positions)
    local surface = game.surfaces[surface_index]
    bore.break_rock(surface, positions, layers.of_surface(surface))
  end,
  -- Which single vein the rock at position belongs to.
  vein_key_at = function(surface_index, position)
    local _, key = veins.at(game.surfaces[surface_index], position)
    return key
  end,
  -- What a bore's wall panel sets: options = {read_hits, mine_walls,
  -- mine_veins, crush_veins}.
  set_bore_options = function(unit_number, options)
    bore.set_options(unit_number, options)
  end,
  -- One interval of the surface's radiation for a character (the engine
  -- test has no players): the damage it took.
  expose_to_radiation = function(character)
    return radiation.expose(character)
  end,
  -- One interval of the air where a character stands: the damage it took
  -- (it lands every few intervals, all at once).
  breathe = function(character)
    return pollution.hurt_character(character)
  end,
  -- The haze a chunk at `level` pollution gets: its smoke and puffs.
  haze_puffs = function(level)
    return {pollution.haze_puffs(level)}
  end,
  -- Whether the other floor refuses an item at a position (the build
  -- preview's red), as for a player not building from below.
  build_preview_refused = function(item, surface_index, position)
    return build_preview.refused(nil, item, game.surfaces[surface_index], position)
  end,
  -- What's drawn for a low pipe: {sprite, render_layer}.
  low_pipe_drawing = function(entity)
    return low_pipe.drawing(entity)
  end,
  -- A pollution monitor read now: the value it shows and outputs.
  read_pollution_monitor = function(entity)
    return pollution.read_monitor(entity)
  end,
  -- One interval of an air pump, exchanger or discharge point: the
  -- pollution it moved.
  run_air_machine = function(entity)
    return pollution.run(entity)
  end,
  -- As if built by a player: whether it's harmed up there (and now watched).
  built_on_surface = function(entity)
    return radiation.on_built(entity, nil)
  end,
  -- One interval of radiation damage to the buildings harmed up there.
  irradiate_buildings = function()
    radiation.damage_buildings()
  end,
  -- How far a force is towards a milestone technology's goal, in the
  -- goal's count (runtime/progression.lua).
  milestone_progress = function(force_index, technology)
    return progression.progress(game.forces[force_index], technology)
  end,
  -- What the core drill's depth panel sets: options = {use_loaders}.
  set_core_drill_options = function(unit_number, options)
    shaft.set_options(unit_number, options)
  end,
  -- Mobile Platforms' hooks (prototypes/platforms.lua): the core drill's
  -- loaders come off before it moves and go back on after, and come along; a
  -- bore faces a new wall.
  mobile_platforms_before_move = function(entity)
    if entity.valid and shaft.handles(entity) then
      shaft.before_move(entity)
    end
    -- Low pipes: where it was and where it goes, once the move is done.
    if entity.valid then
      low_pipe.later(entity)
    end
  end,
  mobile_platforms_after_move = function(entity)
    if entity.valid and bore.handles(entity) then
      bore.after_move(entity)
    elseif entity.valid and shaft.handles(entity) then
      shaft.after_move(entity)
    elseif entity.valid and hole_drill.handles(entity) then
      hole_drill.after_move(entity)
    end
    if entity.valid then
      low_pipe.later(entity)
    end
  end,
  mobile_platforms_carried = function(entities)
    local carried = {}
    for _, moving in ipairs(entities) do
      if moving.valid and shaft.handles(moving) then
        for _, loader in ipairs(shaft.loaders(moving)) do
          carried[#carried + 1] = loader
        end
      end
    end
    return carried
  end,
  -- The panel settings of a bore, or of its ghost.
  get_settings = function(entity)
    return entity_settings.get(entity)
  end,
  -- What copy-paste does between two of them.
  paste_settings = function(source, destination)
    entity_settings.on_settings_pasted({source = source, destination = destination})
    pollution.on_settings_pasted({source = source, destination = destination})
  end,
  -- What choosing a signal in a pollution monitor's window does (nil: the
  -- Pollution signal).
  set_pollution_monitor_signal = function(entity, signal)
    pollution.set_monitor_signal(entity, signal)
  end,
  -- What setting up a blueprint does: puts their settings in it.
  tag_blueprint = function(blueprint, mapping)
    entity_settings.tag_blueprint(blueprint, mapping)
  end,
  -- Uses a resource radar (made for `floor`, or any if nil) at position: the
  -- revealed tile, the vein's name and the direction, or why it found nothing.
  locate_vein = function(surface_index, position, floor)
    local tile, vein, direction = radar.locate(game.surfaces[surface_index], position, floor)
    if not tile then
      return {reason = vein}
    end
    return {position = tile, vein = vein.name, direction = direction}
  end,
  rerun_inner_stairs = function()
    shaft.rerun_inner_stairs()
  end,
  travel_target = function(surface_index, position, direction)
    local surface, target = shaft.travel_target(game.surfaces[surface_index], position, direction)
    return surface and {surface_index = surface.index, position = target}
  end
})

script.on_init(function()
  initialize()
  set_up_crash_site()
end)
script.on_configuration_changed(initialize)

script.on_event(defines.events.on_player_created, on_player_created)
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
script.on_event(defines.events.on_player_rotated_entity, on_rotated)
-- Platforms move belts, unloaders too, by cloning them.
script.on_event(defines.events.on_entity_cloned, function(event)
  if event.destination.valid and unloader.handles(event.destination) then
    unloader.register(event.destination)
  end
end)
-- Milestone research: the script moves the bars (runtime/progression.lua).
script.on_event({
  defines.events.on_research_started,
  defines.events.on_research_cancelled
}, progression.on_research_changed)
script.on_event(defines.events.on_research_finished, function(event)
  progression.on_research_changed(event)
  -- The silo's stages wait for their technologies (runtime/silo.lua).
  silo.on_research_finished(event)
end)
script.on_nth_tick(progression.interval, progression.tick)
script.on_nth_tick(require("shared.radiation").interval, radiation.tick)
script.on_nth_tick(pollution.interval, pollution.tick)
script.on_nth_tick(deep.interval, deep.tick)
script.on_event(defines.events.on_gui_opened, function(event)
  shaft.on_gui_opened(event)
  bore.on_gui_opened(event)
  silo.on_gui_opened(event)
  hole_drill.on_gui_opened(event)
end)
-- A pollution monitor's window (runtime/pollution.lua).
script.on_event("ttc-open-pollution-monitor", pollution.on_open_input)
script.on_event(defines.events.on_gui_closed, pollution.on_gui_closed)
script.on_event(defines.events.on_gui_click, function(event)
  pollution.on_gui_click(event)
  silo.on_gui_click(event)
end)
script.on_event(defines.events.on_player_used_capsule, radar.on_player_used_capsule)
script.on_event(defines.events.on_chunk_generated, layers.on_chunk_generated)
script.on_event(defines.events.on_trigger_created_entity, eggs.on_trigger_created_entity)
script.on_event(defines.events.on_player_pipette, transfer.on_player_pipette)
script.on_event(defines.events.on_pre_build, transfer.on_pre_build)
-- Building through-floor pieces from below: the hotkey and the shortcut.
local build_from_below = require("shared.transfer").build_from_below
script.on_event(build_from_below, function(event)
  transfer.toggle_build_from_below(game.get_player(event.player_index))
  build_preview.on_player_event(event)
end)
script.on_event(defines.events.on_lua_shortcut, function(event)
  if event.prototype_name == build_from_below then
    transfer.toggle_build_from_below(game.get_player(event.player_index))
    build_preview.on_player_event(event)
  end
end)
-- The red "can't build here" for buildings that reach another floor.
script.on_nth_tick(build_preview.interval, build_preview.tick)
script.on_event(defines.events.on_player_cursor_stack_changed, function(event)
  -- Building from below, the piece in hand shows as its bottom end.
  transfer.refresh_cursor(game.get_player(event.player_index))
  build_preview.on_player_event(event)
end)
script.on_event(defines.events.on_player_changed_surface, build_preview.on_player_event)
script.on_event(defines.events.on_player_main_inventory_changed, function(event)
  transfer.on_inventory_changed(game.get_player(event.player_index))
end)
script.on_event({
  defines.events.on_gui_checked_state_changed,
  defines.events.on_gui_elem_changed
}, function(event)
  bore.on_gui_changed(event)
  shaft.on_gui_changed(event)
  hole_drill.on_gui_changed(event)
  if event.name == defines.events.on_gui_elem_changed then
    pollution.on_gui_elem_changed(event)
  end
end)
script.on_event(defines.events.on_entity_settings_pasted, function(event)
  entity_settings.on_settings_pasted(event)
  pollution.on_settings_pasted(event)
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
end)
script.on_nth_tick(10, function()
  bore.tick()
  unloader.tick()
  hole_drill.tick()
  transfer.tick()
  winnower.tick()
  shaft.feed_back()
end)
script.on_nth_tick(119, silo.tick)
script.on_nth_tick(37, silo.refresh_windows)
script.on_event(defines.events.on_rocket_launched, silo.on_rocket_launched)
script.on_nth_tick(30, function()
  shaft.tick()
  holes.check_others()
  stranded.tick(30)
end)
script.on_event(defines.events.on_character_corpse_expired, stranded.on_corpse_expired)
script.on_event(defines.events.on_player_respawned, stranded.on_player_respawned)
script.on_nth_tick(6, function()
  shaft.check_travel()
  holes.check_players()
  low_pipe.flush()
end)
script.on_event(defines.events.on_pre_ghost_deconstructed, function(event)
  if event.ghost and event.ghost.valid then
    low_pipe.later(event.ghost)
  end
end)
