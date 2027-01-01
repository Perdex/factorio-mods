-- Engine test for To the Core, run by tests/run.sh. Logs "TTC ..." lines;
-- checks print PASS/FAIL. Rules over all prototypes and the shared config are
-- in prototype_rules.lua; single prototype numbers (an ingredient, a stack
-- size, a trigger's count) are not checked here but recorded in
-- tests/prototypes.txt (tests/static.sh). A check here should test a rule
-- across everything it covers, or something only a running game shows.
local tunnel = require("__to-the-core__/runtime/tunnel")
local layer_configs = require("__to-the-core__/shared/layers")
local hole_drill_config = require("__to-the-core__/shared/hole_drill")
local wall_config = require("__to-the-core__/shared/tunnel")
local prototype_rules = require("prototype_rules")

local function L(...)
  local n = select("#", ...)
  local t = {...}
  for i = 1, n do
    local v = t[i]
    t[i] = type(v) == "table" and serpent.line(v) or tostring(v)
  end
  log("TTC " .. table.concat(t, " "))
end

-- A burner pusher with fuel at a position, facing east unless told otherwise.
local function pusher_at(surface, position, direction)
  local placed = surface.create_entity({name = "ttc-burner-pusher", position = position,
    direction = direction or defines.direction.east, force = "player", raise_built = true})
  placed.insert({name = "coal", count = 10})
  return placed
end

-- Each result also goes to script-output for tests/run.sh to sum up
-- (mobile-platforms/tests/checks.py); "DONE" once the last tick has run.
local results_file = "ttc-checks.txt"
local last_tick = 21905

local function check(name, ok, detail)
  L(ok and "PASS" or "FAIL", name, detail or "")
  helpers.write_file(results_file, (ok and "PASS\t" or "FAIL\t") .. name .. "\n", true)
end

-- A technology's unlock, as the research trigger it would be: milestone
-- technologies (prototypes/milestones.lua) keep theirs as a goal instead.
local function research_trigger(name)
  local goal = prototypes.mod_data["ttc-milestones"].data.goals[name]
  if not goal then
    return prototypes.technology[name].research_trigger
  end
  if goal.kind == "craft" then
    return {type = "craft-item", item = {name = goal.name}, count = goal.count}
  elseif goal.kind == "fluid" then
    return {type = "craft-fluid", fluid = {name = goal.name}, amount = goal.count}
  elseif goal.kind == "build" then
    return {type = "build-entity", entity = {name = goal.name}}
  elseif goal.kind == "floor" then
    return {type = "scripted", trigger_description = {"ttc-trigger.reach-floor", tostring(goal.floor)}}
  elseif goal.kind == "kill" then
    return {type = "scripted", kill = goal.count}
  elseif goal.kind == "craft-all" then
    return {type = "scripted", parts = goal.parts}
  end
  return {type = "scripted", trigger_description = {"ttc-trigger.discover", "[item=" .. goal.name .. "]"}}
end

local endless_test
local S, B, D, M, W, C, chute, pipe, stray, combinator, reinforced, obstacle, pit_neighbour, V, vein_tile
local crusher, crush_tile
-- A vein bore on a force with mining productivity, and what it brought up.
local rich, rich_tile
local rich_drops = {}
-- Electric bores on soft rock, one with a head faster than two tiles a
-- second allows: {entity, head, rested}.
local capped_bores = {}
local mud_mk3
-- On floor 5: a burner bore, and an electric one cooled, with the coolant it
-- used and over how many ticks.
local hot_mk1, cooled_mk2, cooled_mk2_used
-- A large bore on floor 5 with no coolant.
local dry_mk3
local hole_test
local pit_test
local tile_test
local strand_test
local fed_loader, fed_plates, fluid_drill, vent, vent_spot, air_exchanger, air_discharge, air_pump, drill_reader,
  pocket_egg_spot, chest_egg_spot
local vein_drops = {}
local stocker_wear, stocker, stocker_x, platform_pusher, platform_chest, platform_belt, platform_inserter
local shy_x = 211
local picky_tile, picky, wall_shy, arrival_spare, lone_pusher
-- The surface core drill's head wear just before it broke through, when it
-- arrived below, and the arrived drill's wear on its first update there.
local departing_wear, arrival_tick, arrival_wear
-- A bore with its output full, one with an unloader built turned to load, an
-- unloader against a chest, and a bore of another force.
local blocked_bore, blocked_wear, fed_bore, fed_unloader, chest_unloader, rival_bore, crumbly_bore, from_below_pipe, memory_test
-- Two winnowers handing dust on, and a chest beside them.
local pass_source, pass_target, pass_chest, pass_inserter
local refused_chest, wire_pole, travelling_pole, belt_wire_source, built_pole_source
local stuck_pusher, paired_pusher, paired_digging, paired_idle
local deep_test
-- A character on the surface in power armor MK2 with an active radiation
-- shield and a charged battery, and the shield's energy when put in.
local shield_test
local pulse_turner, pulse_marker, pulser, crowded_turner, crowded_marker, bystander, turner, stuck_turner, stuck_chest, lost_turner, signal_turner, signal_turns, turned_builder_inserter, dropped_plan_spot, landing_pusher, chest_pusher, headless_bore, soft_bore, wide_label, regrown_bore, regrown_label, regrown_x, flip_bore, uranium_bore, wide_bore, half_bore, rock_grinder, hole, stray_hole, lift, lift_pump, hot_mk2, hot_mk3, egg_chest, beside, grinder, winnower, T, pulses
local drill_position = {x = 100.5, y = 100.5}
local east = defines.direction.east
local west = defines.direction.west

local function snap(tag)
  L(tag, "tick", game.tick, "pos", B.position, "status", B.status,
    "custom", B.custom_status and B.custom_status.label,
    "heads", B.get_inventory(defines.inventory.crafter_input).get_item_count("ttc-clay-drill-head"),
    "progress", B.crafting_progress,
    "belts laid", #S.find_entities_filtered({name = "transport-belt", area = {{20, -3}, {40, 3}}}))
end

local function count_tiles(left_top, right_bottom, name)
  local count = 0
  for x = left_top.x, right_bottom.x do
    for y = left_top.y, right_bottom.y do
      if S.get_tile(x + 0.5, y + 0.5).name == name then
        count = count + 1
      end
    end
  end
  return count
end

-- Distinct tiles holding a rock wall.
local function wall_tiles(area)
  local seen, tiles = {}, {}
  for _, wall in pairs(S.find_entities_filtered({name = tunnel.wall_names, area = area})) do
    local key = wall.position.x .. "," .. wall.position.y
    if not seen[key] then
      seen[key] = true
      tiles[#tiles + 1] = key
    end
  end
  table.sort(tiles)
  return tiles
end

-- 0 for the surface, n for floor n.
local function floor_of(surface)
  return surface.name == "nauvis" and 0 or tonumber(surface.name:match("^ttc%-floor%-(%d+)$"))
end

-- Every flight of stairs within `radius` of `around`: from its middle,
-- walking downhill (three of the eight ways: straight and either diagonal)
-- takes a player to its partner on the next floor down, or for stairs up the
-- next floor up, and walking back from there returns them to where they
-- were; a tile towards its other end, no way leads anywhere. Returns the
-- number of flights and what went wrong.
local function stairs_problems(surface, around, radius)
  local function travel(on, position, direction)
    return remote.call("to-the-core", "travel_target", on.index, position, direction)
  end
  local problems, flights = {}, 0
  for _, flight in pairs(surface.find_entities_filtered({name = {"ttc-stairs", "ttc-stairs-up"}, position = around,
    radius = radius})) do
    flights = flights + 1
    local where = flight.name .. " at " .. flight.position.x .. "," .. flight.position.y
    local next_floor = floor_of(surface) + (flight.name == "ttc-stairs" and 1 or -1)
    local ways, heading = 0, {x = 0, y = 0}
    for direction = 0, 14, 2 do
      local to = travel(surface, flight.position, direction)
      if to then
        ways = ways + 1
        local angle = direction / 16 * 2 * math.pi
        heading.x, heading.y = heading.x + math.sin(angle), heading.y - math.cos(angle)
        local landing = game.surfaces[to.surface_index]
        local back = travel(landing, to.position, (direction + 8) % 16)
        if floor_of(landing) ~= next_floor then
          problems[#problems + 1] = where .. ": leads to " .. landing.name
        elseif not (back and back.surface_index == surface.index and math.abs(back.position.x - flight.position.x) < 1e-6
          and math.abs(back.position.y - flight.position.y) < 1e-6) then
          problems[#problems + 1] = where .. ": no way back from walking " .. direction
        end
      end
    end
    if ways ~= 3 then
      problems[#problems + 1] = where .. ": " .. ways .. " ways lead on, not 3"
    else
      local length = math.sqrt(heading.x ^ 2 + heading.y ^ 2)
      local high = {x = flight.position.x - heading.x / length, y = flight.position.y - heading.y / length}
      for direction = 0, 14, 2 do
        if travel(surface, high, direction) then
          problems[#problems + 1] = where .. ": leads on from its other half, walking " .. direction
        end
      end
    end
  end
  return flights, problems
end

-- Whether a building's settings, as its mod reports them (`interface`'s
-- get_settings), come through a blueprint onto its ghost, and through
-- copy-paste onto a ghost of its own. The ghosts go at `spot`, on open
-- ground, and are removed. Returns what went wrong.
local function settings_problems(interface, entity, spot)
  local surface, problems = entity.surface, {}
  local wanted = remote.call(interface, "get_settings", entity)
  if not wanted then
    return {entity.name .. " has no settings"}
  end
  wanted = serpent.line(wanted)
  local inventory = game.create_inventory(1)
  inventory.insert({name = "blueprint"})
  local print = inventory[1]
  local mapping = print.create_blueprint({surface = surface, force = entity.force, area = entity.bounding_box})
  remote.call("to-the-core", "tag_blueprint", print, mapping)
  remote.call("mobile-platforms", "tag_blueprint", print, mapping)
  local copied = false
  for _, ghost in pairs(print.build_blueprint({surface = surface, force = entity.force, position = spot,
    build_mode = defines.build_mode.forced})) do
    if ghost.ghost_name == entity.name then
      copied = true
      local got = serpent.line(remote.call(interface, "get_settings", ghost))
      if got ~= wanted then
        problems[#problems + 1] = entity.name .. " through a blueprint: " .. got .. ", not " .. wanted
      end
    end
    ghost.destroy()
  end
  inventory.destroy()
  if not copied then
    problems[#problems + 1] = entity.name .. ": no ghost from its blueprint"
  end
  local pasted = surface.create_entity({name = "entity-ghost", inner_name = entity.name, position = spot,
    direction = entity.direction, force = entity.force})
  if pasted then
    remote.call(interface, "paste_settings", entity, pasted)
    local got = serpent.line(remote.call(interface, "get_settings", pasted))
    if got ~= wanted then
      problems[#problems + 1] = entity.name .. " pasted: " .. got .. ", not " .. wanted
    end
    pasted.destroy()
  else
    problems[#problems + 1] = entity.name .. ": no ghost to paste onto"
  end
  return problems
end
-- What settings_problems found so far, and the buildings it checked.
local settings_found, settings_checked = {}, {}
local function check_settings(interface, entity, spot)
  settings_checked[#settings_checked + 1] = entity.name
  for _, problem in ipairs(settings_problems(interface, entity, spot)) do
    settings_found[#settings_found + 1] = problem
  end
end

-- Underground floors get power in a grid (data.lua), for the electric
-- bores: poles 128 tiles apart, each supplying 64 tiles around it.
script.on_event(defines.events.on_surface_created, function(event)
  local surface = game.surfaces[event.surface_index]
  if not surface.name:find("^ttc%-floor%-") then
    return
  end
  for x = -192, 320, 128 do
    for y = -64, 64, 128 do
      local chunk = {x = math.floor(x / 32), y = math.floor(y / 32)}
      if not surface.is_chunk_generated(chunk) then
        surface.set_chunk_generated_status(chunk, defines.chunk_generated_status.entities)
      end
      surface.create_entity({name = "ttc-test-generator", position = {x + 0.5, y + 0.5}, force = "player"})
      surface.create_entity({name = "ttc-test-pole", position = {x + 0.5, y + 0.5}, force = "player"})
    end
  end
end)

-- Upgrades: buildings built over by their better tier. The floor belt down
-- (chute) by script, as other mods would; then by robots, which mine the old
-- end first, as players do; then its bottom end from below. A pusher and a
-- grinder by robots too.
local upgrade = {}
local function bottom_end_of(top)
  local found = top.valid and top.linked_belt_neighbour
  return found and found.valid and found or nil
end
local function outlet_items(outlet)
  return outlet and {outlet.get_transport_line(1).get_item_count("wood"),
    outlet.get_transport_line(2).get_item_count("stone")}
end

script.on_event(defines.events.on_robot_mined_entity, function(event)
  if upgrade.robots then
    upgrade.mined = (upgrade.mined or 0) + 1
  end
end)

local function upgrade_tests(tick)
  if tick == 9905 then
    local nauvis = game.surfaces.nauvis
    upgrade.direction = chute.direction
    upgrade.items = outlet_items(bottom_end_of(chute))
    chute = nauvis.create_entity({name = "ttc-fast-underground-belt-down", position = chute.position,
      direction = chute.direction, force = "player", fast_replace = true, raise_built = true})
    local outlet = bottom_end_of(chute)
    check("a faster floor belt built over a slower one upgrades its other end, keeping the items",
      outlet and outlet.name == "ttc-fast-underground-belt-down-outlet" and chute.linked_belt_type == "input"
      and outlet.direction == upgrade.direction and chute.direction == upgrade.direction
      and serpent.line(outlet_items(outlet)) == serpent.line(upgrade.items),
      {outlet and outlet.name, chute.direction, upgrade.direction, outlet_items(outlet), upgrade.items})

    -- Robots: a roboport, its robots and the better tiers in store.
    local power = {104.5, 90.5}
    nauvis.create_entity({name = "ttc-test-generator", position = power, force = "player"})
    nauvis.create_entity({name = "ttc-test-pole", position = {104.5, 91.5}, force = "player"})
    local roboport = nauvis.create_entity({name = "roboport", position = {107, 92}, force = "player"})
    roboport.insert({name = "construction-robot", count = 10})
    local store = nauvis.create_entity({name = "storage-chest", position = {104.5, 93.5}, force = "player"})
    store.insert({name = "ttc-express-underground-belt-down", count = 1})
    store.insert({name = "ttc-electric-pusher", count = 1})
    store.insert({name = "ttc-electric-grinder", count = 1})
    upgrade.roboport, upgrade.store = roboport, store
    upgrade.pusher = nauvis.create_entity({name = "ttc-burner-pusher", position = {108.5, 96.5},
      direction = defines.direction.south, force = "player", raise_built = true})
    remote.call("mobile-platforms", "set_pusher_options", upgrade.pusher.unit_number, {read_moved = true})
    upgrade.grinder = nauvis.create_entity({name = "ttc-grinder", force = "player", raise_built = true,
      position = nauvis.find_non_colliding_position("ttc-grinder", {111, 96}, 10, 1)})
    -- Short of a grind (3), so it stays once powered.
    upgrade.grinder.get_inventory(defines.inventory.crafter_input).insert({name = "ttc-sand", count = 2})
    upgrade.grinder_position = upgrade.grinder.position
    upgrade.robots = true
    for _, entity in ipairs({chute, upgrade.pusher, upgrade.grinder}) do
      entity.order_upgrade({target = prototypes.entity[entity.name].next_upgrade, force = "player"})
    end
  elseif tick == 10300 then
    local nauvis = game.surfaces.nauvis
    upgrade.robots = false
    chute = nauvis.find_entity("ttc-express-underground-belt-down", {100.5, 96.5}) or chute
    local outlet = bottom_end_of(chute)
    check("robots upgrading a floor belt mine its end, and the link follows, keeping the items",
      (upgrade.mined or 0) >= 1 and chute.name == "ttc-express-underground-belt-down"
      and outlet and outlet.name == "ttc-express-underground-belt-down-outlet"
      and chute.direction == upgrade.direction and serpent.line(outlet_items(outlet)) == serpent.line(upgrade.items),
      {upgrade.mined, chute.name, outlet and outlet.name, chute.direction, outlet_items(outlet)})
    -- Powered, it has pushed itself on south.
    local pusher = nauvis.find_entities_filtered({name = "ttc-electric-pusher", area = {{108, 96}, {109, 140}}})[1]
    local settings = pusher and remote.call("mobile-platforms", "get_settings", pusher)
    check("robots upgrade a pusher, its settings and direction kept", settings and settings.read_moved == true
      and pusher.direction == defines.direction.south, {pusher and pusher.direction, settings})
    local grinder = nauvis.find_entity("ttc-electric-grinder", upgrade.grinder_position)
    check("robots upgrade a grinder, its contents kept", grinder
      and grinder.get_inventory(defines.inventory.crafter_input).get_item_count("ttc-sand") == 2,
      grinder and grinder.get_inventory(defines.inventory.crafter_input).get_contents())

    -- From below: the bottom end built over turns the top end back too.
    local slow = outlet and S.create_entity({name = "ttc-underground-belt-down-outlet", position = outlet.position,
      direction = outlet.direction, force = "player", fast_replace = true, raise_built = true})
    local top = nauvis.find_entity("ttc-underground-belt-down", {100.5, 96.5})
    check("a floor belt's bottom end built over changes its top end to match", slow and top
      and bottom_end_of(top) == slow and slow.linked_belt_type == "output" and top.direction == upgrade.direction
      and serpent.line(outlet_items(slow)) == serpent.line(upgrade.items),
      {slow and slow.name, top and top.name, outlet_items(slow)})
    chute = top or chute
    for _, entity in pairs(nauvis.find_entities_filtered({name = {"construction-robot", "roboport", "storage-chest",
      "ttc-test-generator", "ttc-test-pole", "ttc-electric-pusher", "ttc-electric-grinder"},
      area = {{98, 86}, {116, 140}}})) do
      entity.destroy()
    end
  end
end

script.on_event(defines.events.on_tick, function(event)
  local tick = event.tick
  if tick == last_tick then
    helpers.write_file(results_file, "DONE\n", true)
  end
  upgrade_tests(tick)
  -- Keep the first Mk3 cooled while it digs; from tick 439 on its use is
  -- measured.
  if C and C.valid and tick > 300 and tick < 440 then
    C.set_fluid(1, {name = "ttc-coolant", amount = 200})
  end
  -- Measured before it digs out its face (30 hits, 9 of them dug dry).
  if C and C.valid and tick == 450 then
    -- One or two bore updates (every 10 ticks) since the last top-up, at
    -- 100 a second: 16.7 each.
    local coolant = C.get_fluid(1)
    check("Mk3 digs using 100 coolant a second", C.custom_status and C.custom_status.label[1]:find("ttc-status.digging", 1, true)
      and coolant and coolant.amount > 200 - 33.4 and coolant.amount < 200 - 16.6,
      {coolant and coolant.amount, C.custom_status and C.custom_status.label})
  end
  -- Its stone only stacks to 20: keep the output clear while it's measured.
  if C and C.valid and tick < 600 then
    C.get_output_inventory().clear()
  end
  for _, cooled in ipairs({wide_bore, uranium_bore}) do
    if cooled and cooled.valid then
      cooled.set_fluid(1, {name = "ttc-coolant", amount = 200})
    end
  end
  -- Whether each soft-rock bore ever rests for the hit cap.
  for _, capped in ipairs(capped_bores) do
    local label = capped.entity.valid and capped.entity.custom_status and capped.entity.custom_status.label
    if label and label[1] == "ttc-status.soft-rock" then
      capped.rested = true
    end
  end
  -- The heads the core drill has as it arrives on floor 1.
  -- The crushing bore's vein stone, cleared as it comes.
  if crusher and crusher.valid and tick % 10 == 0 then
    crusher.get_output_inventory().clear()
  end
  if D and D.valid then
    departing_wear = D.crafting_progress
  end
  if S and not arrival_spare and tick % 10 == 0 then
    local arrived = S.find_entity("ttc-core-drill", drill_position)
    if arrived then
      arrival_spare = arrived.get_inventory(defines.inventory.crafter_input).get_item_count("ttc-wooden-drill-head")
        + (arrived.is_crafting() and 1 or 0)
      arrival_tick = tick
      -- Held still for a while: a head started afresh would show little
      -- wear by its first update, one that kept its wear would not.
      arrived.disabled_by_script = true
    end
  end
  if arrival_tick and tick == arrival_tick + 20 then
    S.find_entity("ttc-core-drill", drill_position).disabled_by_script = false
  end
  -- Shafts update every 30 ticks, after on_tick: look the tick after.
  if arrival_tick and not arrival_wear and tick > arrival_tick and tick % 30 == 1 then
    arrival_wear = S.find_entity("ttc-core-drill", drill_position).crafting_progress
  end
  -- The power connector at 98.5, 96.5: its top pole on the surface, its
  -- bottom one on floor 1, in the test grid there.
  if tick == 9800 then
    local top = game.surfaces.nauvis.find_entity("ttc-power-connector", {98.5, 96.5})
    local bottom = S.find_entity("ttc-power-connector-outlet", {98.5, 96.5})
    check("a power connector makes both floors one power network", top and bottom
      and top.electric_network_id ~= nil and top.electric_network_id == bottom.electric_network_id,
      {top and top.electric_network_id, bottom and bottom.electric_network_id})
    -- It hangs from the ceiling: another connector's top pole, or a
    -- building, fits under it; solid rock doesn't take one.
    local under = {}
    for _, name in ipairs({"ttc-power-connector", "iron-chest"}) do
      under[name] = S.can_place_entity({name = name, position = {98.5, 96.5}, force = "player"})
    end
    local in_rock = S.can_place_entity({name = "ttc-power-connector-outlet", position = {150.5, 150.5}, force = "player"})
    check("a power connector's bottom pole leaves its tile free, but stays out of rock",
      under["ttc-power-connector"] and under["iron-chest"] and not in_rock, {under, in_rock})
  end
  if tick == 12500 then
    -- A spot facing plain wall east, in a row of its own: the bore's middle.
    local function spot(y)
      S.request_to_generate_chunks({60, y}, 2)
      S.force_generate_chunk_requests()
      local x = 60
      while remote.call("to-the-core", "vein_at", S.index, {x = x + 2.5, y = y - 0.5})
        or remote.call("to-the-core", "vein_at", S.index, {x = x + 2.5, y = y + 0.5}) do
        x = x + 3
      end
      tunnel.open_area(S, {x = x - 2, y = y - 1}, {x = x + 1, y = y}, "stone-path")
      return {x + 1, y}
    end
    -- Its output already full of stone: whatever it digs up has to wait.
    blocked_bore = S.create_entity({name = "ttc-mk1-bore", position = spot(-30), direction = east, force = "player",
      raise_built = true})
    blocked_bore.insert({name = "ttc-clay-drill-head", count = 2})
    blocked_bore.insert({name = "wood", count = 20})
    blocked_bore.get_output_inventory().insert({name = "stone", count = 100000})
    -- A burner bore with an unloader at its rear, built turned to load: it
    -- unloads all the same.
    fed_bore = S.create_entity({name = "ttc-mk1-bore", position = spot(-36), direction = east, force = "player",
      raise_built = true})
    fed_bore.insert({name = "ttc-clay-drill-head", count = 2})
    fed_bore.insert({name = "wood", count = 20})
    fed_unloader = S.create_entity({name = "ttc-bore-unloader", position = {fed_bore.position.x - 1.5,
      fed_bore.position.y - 0.5}, direction = east, type = "input", force = "player", raise_built = true})
    -- One against a chest of stone instead: it stays put.
    local chest_spot = spot(-54)
    local stone_chest = S.create_entity({name = "wooden-chest", position = {chest_spot[1] - 0.5, chest_spot[2] - 0.5},
      force = "player"})
    stone_chest.insert({name = "stone", count = 10})
    chest_unloader = S.create_entity({name = "ttc-bore-unloader", position = {chest_spot[1] - 1.5, chest_spot[2] - 0.5},
      direction = west, type = "output", force = "player", raise_built = true})
    -- Another force, digging on the same floor.
    local rival = game.forces["ttc-rival"] or game.create_force("ttc-rival")
    rival_bore = S.create_entity({name = "ttc-mk1-bore", position = spot(-42), direction = east, force = rival,
      raise_built = true})
    rival_bore.insert({name = "ttc-clay-drill-head", count = 2})
    rival_bore.insert({name = "wood", count = 20})
    -- Through-floor pieces built from below: placed on floor 1, their top end
    -- goes up to the surface. Clear ground on both, a chest above the last.
    local nauvis = game.surfaces.nauvis
    nauvis.request_to_generate_chunks({62, -60}, 1)
    nauvis.force_generate_chunk_requests()
    tunnel.open_area(S, {x = 60, y = -61}, {x = 64, y = -60}, "stone-path")
    for x = 60, 64 do
      for y = -61, -60 do
        nauvis.set_tiles({{name = "grass-1", position = {x, y}}})
        for _, found in pairs(nauvis.find_entities_filtered({area = {{x, y}, {x + 1, y + 1}}})) do
          if found.type ~= "character" then
            found.destroy()
          end
        end
      end
    end
    nauvis.create_entity({name = "wooden-chest", position = {64.5, -60.5}, force = "player"})
    local placed_pipe = S.create_entity({name = "ttc-pipe-down", position = {60.5, -60.5}, force = "player"})
    local raised_pipe = remote.call("to-the-core", "build_up", placed_pipe)
    local lower_pipe = S.find_entity("ttc-pipe-down-outlet", {60.5, -60.5})
    check("a floor pipe built from below has its top end above", raised_pipe and raised_pipe.valid
      and raised_pipe.surface == nauvis and lower_pipe ~= nil and not placed_pipe.valid)
    -- The top end is a pipe-to-ground: one side connects, no underground
    -- link of its own (only the linked one to its bottom end), and it turns.
    local top_connections = raised_pipe.get_fluid_box_pipe_connections(1)
    local facing = raised_pipe.direction
    local turned = raised_pipe.rotate()
    check("a floor pipe's top end is a pipe-to-ground: one side, no underground link, and it turns",
      raised_pipe.type == "pipe-to-ground" and #top_connections == 2
        and top_connections[1].connection_type == "normal" and top_connections[2].connection_type == "linked"
        and top_connections[2].target == lower_pipe and turned and raised_pipe.direction ~= facing,
      {raised_pipe.type, top_connections, facing, raised_pipe.direction})
    raised_pipe.set_fluid(1, {name = "water", amount = 200})
    from_below_pipe = lower_pipe
    local placed_ghost = S.create_entity({name = "entity-ghost", inner_name = "ttc-underground-belt-down",
      position = {62.5, -60.5}, direction = east, force = "player"})
    local raised_ghost = remote.call("to-the-core", "build_up", placed_ghost)
    -- The planned bottom end looks as placed: an input facing east looks
    -- like an output facing west, so the top end above goes in turned round.
    local plan_seen = S.find_entities_filtered({ghost_name = "ttc-underground-belt-down-outlet-plan",
      position = {62.5, -60.5}})[1]
    check("a belt end's ghost built from below goes above, its other end planned where it was placed",
      raised_ghost and raised_ghost.valid and raised_ghost.surface == nauvis and raised_ghost.direction == west
      and plan_seen ~= nil and plan_seen.direction == east, {raised_ghost and raised_ghost.direction,
        plan_seen and plan_seen.direction})
    -- Real belt ends from below keep the look they were placed with: an
    -- input facing east, so a down end's outlet (an output) faces west and an
    -- up end's inlet (an input) east.
    local placed_down = S.create_entity({name = "ttc-underground-belt-down", position = {61.5, -59.5},
      direction = east, force = "player"})
    local placed_up = S.create_entity({name = "ttc-underground-belt-up", position = {63.5, -59.5},
      direction = east, force = "player"})
    local down_top = remote.call("to-the-core", "build_up", placed_down)
    local up_top = remote.call("to-the-core", "build_up", placed_up)
    local outlet = S.find_entity("ttc-underground-belt-down-outlet", {61.5, -59.5})
    local inlet = S.find_entity("ttc-underground-belt-up-inlet", {63.5, -59.5})
    check("belt ends built from below don't turn round", down_top and up_top and outlet and inlet
      and outlet.linked_belt_type == "output" and outlet.direction == west
      and inlet.linked_belt_type == "input" and inlet.direction == east
      and outlet.linked_belt_neighbour == down_top and inlet.linked_belt_neighbour == up_top,
      {outlet and outlet.direction, inlet and inlet.direction})
    -- R on either end turns the link the other way, each end keeping its
    -- look: the down end's top (an input facing west) becomes an up end's
    -- (an output facing east), its outlet the up end's inlet (an input
    -- facing east). Its items come off. R again turns it back.
    if outlet then
      outlet.get_transport_line(1).insert_at_back({name = "wood", count = 1})
    end
    local turned_top = outlet and remote.call("to-the-core", "turn_belt_round", outlet)
    local turned_inlet = S.find_entity("ttc-underground-belt-up-inlet", {61.5, -59.5})
    local wood_off = S.count_entities_filtered({type = "item-entity", position = {61.5, -59.5}, radius = 1})
    check("R on a belt end turns its link the other way, each end keeping its look",
      turned_top and turned_top.name == "ttc-underground-belt-up" and turned_top.surface == nauvis
      and turned_top.linked_belt_type == "output" and turned_top.direction == east
      and turned_inlet and turned_inlet.linked_belt_type == "input" and turned_inlet.direction == east
      and turned_inlet.linked_belt_neighbour == turned_top and not down_top.valid
      and not S.find_entity("ttc-underground-belt-down-outlet", {61.5, -59.5}) and wood_off == 1,
      {turned_top and turned_top.name, turned_top and turned_top.direction, turned_inlet and turned_inlet.direction,
        wood_off})
    local back_top = turned_top and remote.call("to-the-core", "turn_belt_round", turned_top)
    local back_outlet = S.find_entity("ttc-underground-belt-down-outlet", {61.5, -59.5})
    check("R again turns a belt end back down",
      back_top and back_top.name == "ttc-underground-belt-down" and back_top.linked_belt_type == "input"
      and back_top.direction == west and back_outlet and back_outlet.linked_belt_type == "output"
      and back_outlet.direction == west and back_outlet.linked_belt_neighbour == back_top
      and not S.find_entity("ttc-underground-belt-up-inlet", {61.5, -59.5}),
      {back_top and back_top.name, back_top and back_top.direction})
    -- Building from below, the hand holds each piece's twin, which places a
    -- copy of its bottom end (a down belt's showing as the output it will
    -- be): placed facing east, the outlet is an output facing west, as above.
    local twin_down = S.create_entity({name = "ttc-underground-belt-down-from-below", position = {60.5, -59.5},
      direction = east, force = "player"})
    local twin_down_top = remote.call("to-the-core", "build_up", twin_down)
    local twin_outlet = S.find_entity("ttc-underground-belt-down-outlet", {60.5, -59.5})
    local twin_power = S.create_entity({name = "ttc-power-connector-from-below", position = {62.5, -59.5},
      force = "player"})
    local twin_power_top = remote.call("to-the-core", "build_up", twin_power)
    local twin_ghost = S.create_entity({name = "entity-ghost", inner_name = "ttc-pipe-down-from-below",
      position = {64.5, -59.5}, force = "player"})
    local twin_ghost_top = remote.call("to-the-core", "build_up", twin_ghost)
    local twin_plan = S.find_entities_filtered({ghost_name = "ttc-pipe-down-outlet-plan", position = {64.5, -59.5}})[1]
    check("a piece's twin, built from below, puts its top end above and its bottom end where it was placed",
      prototypes.item["ttc-power-connector-from-below"].hidden
      and prototypes.item["ttc-power-connector-from-below"].place_result.name == "ttc-power-connector-from-below"
      and twin_down_top and twin_down_top.surface == nauvis and twin_outlet and twin_outlet.linked_belt_type == "output"
      and twin_outlet.direction == west and twin_outlet.linked_belt_neighbour == twin_down_top and not twin_down.valid
      and twin_power_top and twin_power_top.name == "ttc-power-connector" and twin_power_top.surface == nauvis
      and S.find_entity("ttc-power-connector-outlet", {62.5, -59.5}) ~= nil
      and twin_ghost_top and twin_ghost_top.ghost_name == "ttc-pipe-down" and twin_plan ~= nil,
      {twin_outlet and twin_outlet.direction, twin_power_top and twin_power_top.name, twin_ghost_top ~= nil,
        twin_plan ~= nil})
    local blocked = S.create_entity({name = "ttc-power-connector", position = {64.5, -60.5}, force = "player"})
    local refused = remote.call("to-the-core", "build_up", blocked)
    check("a piece built from below where the spot above is taken is refused", refused == nil and not blocked.valid
      and S.count_entities_filtered({type = "item-entity", position = {64.5, -60.5}, radius = 1}) == 1)
    -- Two winnowers in a row with a burner inserter between, as with labs, and
    -- a chest the first one's dust must not go to.
    for x = 37, 49 do
      for y = -83, -79 do
        nauvis.set_tiles({{name = "grass-1", position = {x, y}}})
        for _, found in pairs(nauvis.find_entities_filtered({area = {{x, y}, {x + 1, y + 1}}})) do
          if found.type ~= "character" then
            found.destroy()
          end
        end
      end
    end
    pass_source = nauvis.create_entity({name = "ttc-winnower", position = {40.5, -80.5}, force = "player",
      raise_built = true})
    pass_target = nauvis.create_entity({name = "ttc-winnower", position = {44.5, -80.5}, force = "player",
      raise_built = true})
    pass_chest = nauvis.create_entity({name = "wooden-chest", position = {37.5, -80.5}, force = "player"})
    local function inserter_between(position, from, direction, flipped)
      local inserter = nauvis.create_entity({name = "burner-inserter", position = position, direction = direction,
        force = "player", raise_built = true})
      if inserter.pickup_target ~= from then
        inserter.direction = flipped
      end
      inserter.insert({name = "coal", count = 5})
      return inserter
    end
    pass_inserter = inserter_between({42.5, -80.5}, pass_source, east, defines.direction.west)
    inserter_between({38.5, -80.5}, pass_source, defines.direction.west, east)
    pass_source.insert({name = "ttc-dust", count = 30})
    -- Unfired clay heads, too soft for any rock.
    crumbly_bore = S.create_entity({name = "ttc-mk1-bore", position = spot(-48), direction = east, force = "player",
      raise_built = true})
    crumbly_bore.insert({name = "ttc-unfired-clay-drill-head", count = 20})
    crumbly_bore.insert({name = "wood", count = 20})
  elseif tick == 13100 then
    local label = blocked_bore.custom_status and blocked_bore.custom_status.label
    check("a bore with its output full stops", label and label[1] == "ttc-status.output-full", label)
    blocked_wear = blocked_bore.crafting_progress
    local function carried(loader)
      return loader.get_transport_line(1).get_item_count() + loader.get_transport_line(2).get_item_count()
    end
    check("a bore unloader built to load turns to unload, and takes a burner bore's rock out",
      fed_unloader.valid and fed_unloader.loader_type == "output" and fed_unloader.loader_container == fed_bore
      and not fed_unloader.disabled_by_script and carried(fed_unloader) > 0,
      {fed_unloader.loader_type, fed_unloader.disabled_by_script, carried(fed_unloader)})
    -- Turned by script, without the event a player's turn raises: put back
    -- within 10 ticks all the same (checked at 13220).
    fed_unloader.rotate()
    local chest_label = chest_unloader.custom_status and chest_unloader.custom_status.label
    check("a bore unloader against a chest stays put, and says so", chest_unloader.disabled_by_script
      and chest_label and chest_label[1] == "ttc-status.unloader-needs-bore" and carried(chest_unloader) == 0,
      {chest_label, carried(chest_unloader)})
    local rival = game.forces["ttc-rival"]
    local statistics = rival.get_item_production_statistics(S)
    local made = 0
    for _, drop in ipairs(layer_configs[1].drops) do
      made = made + statistics.get_input_count(drop.name)
    end
    check("another force's bore digs for that force", made > 0 and rival_bore.get_output_inventory().get_item_count() > 0,
      made)
    check("another force doesn't share the player's floors", game.forces.player.technologies["ttc-reach-floor-1"].researched
      and not rival.technologies["ttc-reach-floor-1"].researched)
    local target_dust = pass_target.get_inventory(defines.inventory.crafter_input).get_item_count("ttc-dust")
    check("an inserter hands dust on from one winnower to the next, like labs",
      target_dust > 0 or pass_target.is_crafting(), {target_dust, pass_target.is_crafting(),
        pass_source.get_inventory(defines.inventory.crafter_input).get_item_count("ttc-dust"), pass_source.is_crafting(),
        pass_inserter.pickup_target and pass_inserter.pickup_target.name, pass_inserter.drop_target and pass_inserter.drop_target.name,
        pass_inserter.held_stack.valid_for_read and pass_inserter.held_stack.count, pass_inserter.status, pass_source.status})
    check("but takes none out of a winnower for anything else", pass_chest.get_item_count() == 0,
      pass_chest.get_item_count())
    local below_water = from_below_pipe.valid and from_below_pipe.get_fluid(1)
    check("a floor pipe built from below carries fluid", below_water and below_water.amount > 50, below_water)
    local crumbly = crumbly_bore.custom_status
    check("a bore warns that unfired clay is too soft even on floor 1", crumbly
      and crumbly.label[1] == "ttc-status.head-too-soft" and crumbly.diode == defines.entity_status_diode.yellow, crumbly)
  elseif tick == 13160 then
    check("a bore with its output full wears no head", blocked_bore.crafting_progress == blocked_wear,
      {blocked_wear, blocked_bore.crafting_progress})
    blocked_bore.get_output_inventory().clear()
  elseif tick == 13220 then
    local label = blocked_bore.custom_status and blocked_bore.custom_status.label
    check("an emptied bore digs again and hands over what it held back", not (label and label[1] == "ttc-status.output-full")
      and blocked_bore.get_output_inventory().get_item_count() > 0, {label, blocked_bore.get_output_inventory().get_contents()})
    check("a bore unloader turned stays an unloader", fed_unloader.loader_type == "output"
      and fed_unloader.loader_container == fed_bore and not fed_unloader.disabled_by_script,
      {fed_unloader.loader_type, fed_unloader.direction, fed_unloader.disabled_by_script})
  end
  if T and T.valid and T.get_signal({type = "virtual", name = "signal-check"},
    defines.wire_connector_id.circuit_red) > 0 then
    pulses = pulses + 1
  end
  if tick == 1 then
    prototype_rules(check, research_trigger)
    -- Veins are tested on their own; the rest of the test digs plain rock.
    remote.call("to-the-core", "set_veins", false)
    S = game.create_surface("ttc-floor-1", {width = 1, height = 1})

    -- Item 0: a platform at the origin must survive later chunk generation.
    tunnel.open_area(S, {x = -6, y = -5}, {x = 6, y = 5}, "stone-path")
    S.request_to_generate_chunks({0, 0}, 3)
    S.force_generate_chunk_requests()
    check("origin platform survives generation",
      count_tiles({x = -6, y = -5}, {x = 6, y = 5}, "stone-path") == 143)
    -- 13x11 platform: cliffs on the 2*13 + 2*11 rock tiles along its sides.
    -- 48 along the sides and 4 touching the corners.
    check("origin platform walled", #wall_tiles({{-8, -7}, {8, 7}}) == 52, #wall_tiles({{-8, -7}, {8, 7}}))

    -- Bore platform near a chunk border, digging east into ungenerated chunks.
    tunnel.open_area(S, {x = 18, y = -5}, {x = 29, y = 5}, "stone-path")
    local function can(position, direction)
      return S.can_place_entity({name = "ttc-mk1-bore", position = position, direction = direction, force = "player"})
    end
    check("bore placeable at edge facing rock", can({29, 0}, east))
    check("bore placeable mid-platform", can({24, 0}, east))
    check("bore placeable facing open ground", can({19, 0}, east))
    check("bore not placeable over void", not can({31, 0}, east))

    -- Core drill on the starting surface: the 100-hit shaft takes 10 wooden
    -- heads (15 s at 3 s per hit and crafting speed 20); the spare ones go
    -- down with it.
    D = game.surfaces.nauvis.create_entity({name = "ttc-core-drill", position = drill_position, force = "player", raise_built = true})
    D.insert({name = "ttc-wooden-drill-head", count = 23})
    -- Output slots: 16 for hardened stone (no stacking), 4 for stone (20 a
    -- stack), one each for sand, clay and iron-rich rock.
    check("the core drill's output has 16 slots for hardened stone, 4 for stone, 1 for each other drop",
      #D.get_output_inventory() == 16 + 4 + 3, #D.get_output_inventory())
    D.insert({name = "coal", count = 20})
    -- Whatever is built where the pit and its stairs open up is dropped on
    -- the ground; what stands just outside them stays.
    obstacle = game.surfaces.nauvis.create_entity({name = "wooden-chest", position = {drill_position.x - 2, drill_position.y}, force = "player"})
    pit_neighbour = game.surfaces.nauvis.create_entity({name = "wooden-chest", position = {drill_position.x - 3, drill_position.y}, force = "player"})

    -- A second bore on the origin platform, never given belts: wooden heads
    -- last 10 hits, so a 20-hit clay face (two tiles) takes two of them.
    W = S.create_entity({name = "ttc-mk1-bore", position = {6, 0}, direction = east, force = "player", raise_built = true})
    W.insert({name = "wood", count = 20})
    W.insert({name = "ttc-wooden-drill-head", count = 2})
    pusher_at(S, {4.5, 0.5})

    -- A Mk3 on the origin platform's west edge, with heads and fuel but no
    -- coolant yet: it digs dry, slower.
    -- 3 wide: centred on a tile across its digging direction.
    C = S.create_entity({name = "ttc-mk3-bore", position = {-4.5, 0.5}, direction = defines.direction.west, force = "player", raise_built = true})
    -- Clay heads: 5 hits a second, so it's still digging when measured.
    C.insert({name = "ttc-clay-drill-head", count = 3})
    C.insert({name = "coal", count = 10})

    -- The main bore: two clay heads (25 hits each), two 20-hit faces and
    -- 10 hits into the next.
    -- Getting rid of rock: a grinder on stone, a winnower on dust, and a
    -- winnower wrongly built underground.
    local nauvis = game.surfaces.nauvis
    for _, entity in pairs(nauvis.find_entities_filtered({area = {{-90, -70}, {-70, -50}}})) do
      if entity.type ~= "character" then
        entity.destroy()
      end
    end
    grinder = nauvis.create_entity({name = "ttc-grinder", position = {-80, -60}, force = "player", raise_built = true})
    grinder.insert({name = "stone", count = 20})
    grinder.insert({name = "coal", count = 5})
    -- And one on floor 2's iron-rich rock.
    rock_grinder = nauvis.create_entity({name = "ttc-grinder", position = {-80, -55}, force = "player", raise_built = true})
    rock_grinder.insert({name = "ttc-iron-rich-rock", count = 50})
    rock_grinder.insert({name = "coal", count = 10})
    winnower = nauvis.create_entity({name = "ttc-winnower", position = {-75.5, -60.5}, force = "player", raise_built = true})
    winnower.insert({name = "ttc-dust", count = 10})

    -- Ten furnaces smelting 10 iron ore each: 100 plates, before floor 2,
    -- unlock belts and arms once it's reached (crafts count from the start,
    -- not from when a technology's prerequisites are done).
    for i = 1, 10 do
      local furnace = game.surfaces.nauvis.create_entity({name = "stone-furnace", position = {-40 + i * 3, -40}, force = "player"})
      furnace.insert({name = "iron-ore", count = 10})
      furnace.insert({name = "coal", count = 5})
    end

    B = S.create_entity({name = "ttc-mk2-bore", position = {29, 0}, direction = east, force = "player", raise_built = true})
    -- Two output slots for stone (20 a stack), one for each other drop.
    local drop_kinds, kinds = {}, 0
    for _, floor_config in ipairs(layer_configs) do
      for _, list in ipairs({floor_config.drops or {}}) do
        for _, drop in ipairs(list) do
          drop_kinds[drop.name] = true
        end
      end
      for _, vein in ipairs(floor_config.veins or {}) do
        for _, drop in ipairs(vein.drops) do
          drop_kinds[drop.name] = true
        end
      end
    end
    for _ in pairs(drop_kinds) do
      kinds = kinds + 1
    end
    check("a bore's output has two slots for stone, one for each other drop",
      #B.get_output_inventory() == kinds + 1, {#B.get_output_inventory(), kinds})
    B.insert({name = "wood", count = 30})
    B.insert({name = "ttc-clay-drill-head", count = 2})
    -- A pusher behind it, and a wire that should stay on.
    pusher_at(S, {27.5, 0.5})
    combinator = S.create_entity({name = "constant-combinator", position = {26.5, -2.5}, force = "player"})
    combinator.get_wire_connector(defines.wire_connector_id.circuit_green, true)
      .connect_to(B.get_wire_connector(defines.wire_connector_id.circuit_green, true))
    snap("start")
  elseif tick == 7 then
    -- Electric bores turned east, ringed with pipes: they take fluid in on
    -- three sides, the electric one through each side's left-hand slot (seen
    -- from outside), the large one through the middle of each.
    local nauvis = game.surfaces.nauvis
    nauvis.request_to_generate_chunks({-300, -300}, 1)
    nauvis.force_generate_chunk_requests()
    local ground = {}
    for x = -310, -290 do
      for y = -310, -290 do
        ground[#ground + 1] = {name = "grass-1", position = {x, y}}
      end
    end
    nauvis.set_tiles(ground)
    for _, found in pairs(nauvis.find_entities_filtered({area = {{-310, -310}, {-290, -290}}})) do
      if found.type ~= "character" then
        found.destroy()
      end
    end
    -- Turned east: the back is west, the left side north, the right south.
    for name, case in pairs({
      ["ttc-mk2-bore"] = {centre = {-305, -305}, half = 1, inlets = {"-306.5,-305.5", "-304.5,-306.5", "-305.5,-303.5"}},
      ["ttc-mk3-bore"] = {centre = {-296.5, -296.5}, half = 1.5, inlets = {"-298.5,-296.5", "-296.5,-298.5", "-296.5,-294.5"}}
    }) do
      local placed = nauvis.create_entity({name = name, position = case.centre, direction = defines.direction.east,
        force = "player"})
      local x0, y0 = case.centre[1] - case.half, case.centre[2] - case.half
      local size = case.half * 2
      for i = 0, size - 1 do
        for _, spot in ipairs({{x0 - 0.5, y0 + i + 0.5}, {x0 + size + 0.5, y0 + i + 0.5},
          {x0 + i + 0.5, y0 - 0.5}, {x0 + i + 0.5, y0 + size + 0.5}}) do
          nauvis.create_entity({name = "pipe", position = spot, force = "player"})
        end
      end
      local connected = {}
      for _, neighbour in ipairs(placed.get_fluid_box_neighbours(1)) do
        connected[#connected + 1] = neighbour.entity.position.x .. "," .. neighbour.entity.position.y
      end
      table.sort(connected)
      local expected = case.inlets
      table.sort(expected)
      check(name .. " takes fluid from its back and both sides",
        table.concat(connected, " ") == table.concat(expected, " "), connected)
    end
  elseif tick > 1 and tick % 300 == 0 and tick <= 9900 then
    -- Keep the core drill's sand and clay from filling its output, leaving
    -- some clay for the checks once it moves down.
    if D.valid then
      local output = D.get_output_inventory()
      if output.get_item_count("ttc-sand") >= 40 then
        output.remove({name = "ttc-sand", count = 40})
      end
      if output.get_item_count("ttc-clay") >= 60 then
        output.remove({name = "ttc-clay", count = 50})
      end
    end
    if tick == 300 then
      -- Clay heads: 5 hits a second at speed 5, 2 dry; ~10 hits in 5 s.
      local label = C.custom_status and C.custom_status.label
      check("Mk3 without coolant digs at 40% speed", label and label[1]:find("ttc-status.digging", 1, true)
        and tonumber(label[2]) >= 8 and tonumber(label[2]) <= 11
        and C.custom_status.diode == defines.entity_status_diode.yellow,
        C.custom_status and serpent.line(C.custom_status))
      C.set_fluid(1, {name = "ttc-coolant", amount = 200})
    end
    if tick == 300 then
      check("inserting a drill head picks the bore's dig recipe", B.get_recipe() and B.get_recipe().name == "ttc-dig-clay",
        B.get_recipe() and B.get_recipe().name)
    end
    if tick == 300 then
      -- Clay heads hit once a second and the Mk2 runs at speed 2: 5 s in,
      -- about 10 hits, as the first head wears out.
      local label = B.custom_status and B.custom_status.label
      check("hits accrue while the head wears", label and tonumber(label[2]) >= 8 and tonumber(label[2]) <= 11 and label[3] == "20",
        serpent.line(label))
      -- Its tooltip: floor 1's wall drops at 120 hits a minute.
      local shown, title = {}, false
      for _, field in ipairs(B.get_tooltip_fields()) do
        if field.name[1] == "ttc.bore-rate-name" then
          shown[field.name[2]] = tonumber(field.value[2])
        elseif field.name[1] == "ttc.bore-rates-title" then
          title = true
        end
      end
      local rates_right = title
      for _, drop in ipairs(layer_configs[1].drops) do
        local expected = 120 * drop.chance * (drop.minimum + drop.maximum) / 2
        rates_right = rates_right and shown[drop.name] ~= nil and math.abs(shown[drop.name] - expected) <= expected * 0.06
      end
      check("a bore's tooltip shows its drops a minute", rates_right and table_size(shown) == #layer_configs[1].drops,
        serpent.line(shown))
    end
    if tick == 9300 then
      -- The shaft has broken through: a belt and water down to floor 1.
      local nauvis = game.surfaces.nauvis
      chute = nauvis.create_entity({name = "ttc-underground-belt-down", position = {100.5, 96.5},
        direction = defines.direction.east, force = "player", raise_built = true})
      chute.get_transport_line(1).insert_at_back({name = "wood", count = 1})
      chute.get_transport_line(2).insert_at_back({name = "stone", count = 1})
      pipe = nauvis.create_entity({name = "ttc-pipe-down", position = {102.5, 96.5}, force = "player", raise_built = true})
      pipe.set_fluid(1, {name = "water", amount = 300})
      stray = nauvis.create_entity({name = "ttc-underground-belt-down", position = {150.5, 150.5}, force = "player",
        raise_built = true})
      nauvis.create_entity({name = "ttc-power-connector", position = {98.5, 96.5}, force = "player", raise_built = true})
    elseif tick == 9900 then
      local outlet = S.find_entity("ttc-underground-belt-down-outlet", {100.5, 96.5})
      check("turning one belt end turns both", outlet and outlet.direction == chute.direction
        and chute.linked_belt_neighbour == outlet and chute.linked_belt_type == "input",
        outlet and {chute.direction, outlet.direction, chute.linked_belt_type})
    elseif tick == 9600 then
      local outlet = S.find_entity("ttc-underground-belt-down-outlet", {100.5, 96.5})
      check("a belt going down gets its outlet on the floor below", outlet ~= nil
        and outlet.direction == defines.direction.east and outlet.linked_belt_type == "output")
      local lines = outlet and {outlet.get_transport_line(1), outlet.get_transport_line(2)}
      check("items go down on their own lane", lines and lines[1].get_item_count("wood") == 1
        and lines[1].get_item_count("stone") == 0 and lines[2].get_item_count("stone") == 1,
        lines and {lines[1].get_contents(), lines[2].get_contents()})
      chute.rotate()
      local pipe_outlet = S.find_entity("ttc-pipe-down-outlet", {102.5, 96.5})
      local fluid = pipe_outlet and pipe_outlet.get_fluid(1)
      local above = pipe.get_fluid(1)
      check("a floor pipe evens water out down to the floor below", fluid and fluid.name == "water"
        and math.abs(fluid.amount - 150) < 1 and above and math.abs(above.amount - 150) < 1,
        serpent.line({fluid, above}))
      local linked = pipe.get_fluid_box_linked_connection(1)
      check("a floor pipe's two ends are one fluid network", pipe_outlet ~= nil and linked == pipe_outlet
        and pipe.get_fluid_segment_id(1) == pipe_outlet.get_fluid_segment_id(1),
        pipe_outlet and serpent.line({linked and linked.name, pipe.get_fluid_segment_id(1),
          pipe_outlet.get_fluid_segment_id(1)}))
      check("a belt end over solid rock is refunded", not (stray and stray.valid)
        and game.surfaces.nauvis.count_entities_filtered({type = "item-entity", position = {150.5, 150.5}, radius = 2}) == 1)
      game.surfaces.nauvis.find_entities_filtered({type = "item-entity", position = {150.5, 150.5}, radius = 2})[1].destroy()
      pipe.destroy({raise_destroy = true})
      check("removing an inlet removes its outlet", not (pipe_outlet and pipe_outlet.valid))
      check("a power connector's bottom pole appears below",
        S.find_entity("ttc-power-connector-outlet", {98.5, 96.5}) ~= nil)
    end
    if tick % 900 == 0 then
      snap("run")
    end
  elseif tick == 9901 then
    snap("end")
    check("bore dug 2 tiles with 2 clay heads", B.position.x == 31, B.position.x)
    check("a bore lays nothing behind it", #S.find_entities_filtered({name = "transport-belt", area = {{20, -3}, {40, 3}}}) == 0)
    W.rotate()
    check("a placed Mk1 can be turned", W.direction == defines.direction.south, W.direction)
    W.rotate({reverse = true})
    check("2 wooden heads dig one tile", W.position.x == 7, W.position.x)
    local green = defines.wire_connector_id.circuit_green
    local bore_wire = B.get_wire_connector(green, false)
    local combinator_wire = combinator.get_wire_connector(green, false)
    check("a pushed bore keeps its wire", bore_wire and bore_wire.is_connected_to(combinator_wire),
      bore_wire and bore_wire.connection_count)
    check("dug chunks marked generated", S.is_chunk_generated({1, 0}) and S.is_chunk_generated({1, -1}))
    S.request_to_generate_chunks({48, 16}, 1)
    S.force_generate_chunk_requests()
    check("tunnel survives generation", count_tiles({x = 30, y = -1}, {x = 31, y = 0}, "ttc-floor-1-ground") == 4)
    local walls = wall_tiles({{29, -3}, {37, 3}})
    L("tunnel walls", table.concat(walls, " "))
    -- Each wall shows the shape of its open neighbours, in one of its variants.
    local shaped, count = true, 0
    for _, wall in pairs(S.find_entities_filtered({name = tunnel.wall_names, area = {{29, -3}, {37, 3}}})) do
      local mask = 0
      for bit, offset in ipairs(wall_config.neighbours) do
        if not tunnel.is_void(S, {x = wall.position.x + offset.x, y = wall.position.y + offset.y}) then
          mask = mask + 2 ^ (bit - 1)
        end
      end
      local shape = wall_config.shape_index[wall_config.normalise(mask)]
      local variants = wall_config.rock_wall.variants
      shaped = shaped and shape ~= nil and math.ceil(wall.graphics_variation / variants) == shape
      count = count + 1
    end
    check("each rock wall shows the shape of its open neighbours", shaped and count > 0, count)
    -- Saves from before the rock walls get theirs rebuilt from the tiles.
    for _, wall in pairs(S.find_entities_filtered({name = tunnel.wall_names, area = {{29, -3}, {37, 3}}})) do
      wall.destroy()
    end
    tunnel.rebuild_all(S)
    check("rock walls can be rebuilt from the tiles alone", #wall_tiles({{29, -3}, {37, 3}}) == count,
      #wall_tiles({{29, -3}, {37, 3}}))
    -- 2 per dug column, 2 ahead and 2 at its corners, plus 2 of the
    -- platform's own side walls.
    check("tunnel walled on both sides and ahead", #walls == 10, #walls)
    check("no spilled items", #S.find_entities_filtered({type = "item-entity", area = {{-10, -10}, {40, 10}}}) == 0)

    local nauvis = game.surfaces.nauvis
    check("core drill left the starting surface", not D.valid)
    check("shaft top left on starting surface", nauvis.find_entity("ttc-shaft-top-ns", drill_position) ~= nil)
    local pit_holes = 0
    for dx = -2, 2 do
      for dy = -2, 2 do
        if nauvis.get_tile(drill_position.x + dx, drill_position.y + dy).name == "ttc-hole" then
          pit_holes = pit_holes + 1
        end
      end
    end
    local rails = nauvis.count_entities_filtered({name = {"ttc-stairs-rail-h", "ttc-stairs-rail-v"}, position = drill_position, radius = 3})
    -- Walking off the stairs into the pit: the rail between is in the way.
    local off_stairs = nauvis.can_place_entity({name = "character",
      position = {drill_position.x, drill_position.y - 1.5}})
    local corner = nauvis.get_tile(drill_position.x + 2, drill_position.y + 2).name
    local under_stairs = nauvis.get_tile(drill_position.x - 1, drill_position.y - 2).name
    local under_up = game.surfaces["ttc-floor-1"].get_tile(drill_position.x - 1, drill_position.y - 2).name
    check("the stairs up beside the core drill below stand on stairwell", under_up == "ttc-stairwell", under_up)
    check("the pit is a plus, its stairs over stairwell at two ends, railed where they border the hole",
      pit_holes == 15 and under_stairs == "ttc-stairwell" and corner ~= "ttc-hole" and corner ~= "ttc-stairwell"
      and rails == 6 and not off_stairs, {pit_holes, under_stairs, corner, rails, off_stairs})
    local spilled = 0
    for _, item in pairs(nauvis.find_entities_filtered({type = "item-entity", position = drill_position, radius = 8})) do
      if item.stack.name ~= "wooden-chest" then
        spilled = spilled + 1
      end
    end
    check("no shaft output spilled beside the pit", spilled == 0, spilled)
    M = S.find_entity("ttc-core-drill", drill_position)
    check("core drill moved down to layer 1", M ~= nil)
    check("shaft bottom on layer 1", S.find_entity("ttc-shaft-bottom-ns", drill_position) ~= nil)
    check("nothing spilled on the landing", #S.find_entities_filtered({type = "item-entity", position = drill_position, radius = 8}) == 0)
    check("clay heads pay out their life's drops",
      game.forces.player.get_item_production_statistics(S).get_input_count("ttc-clay") >= 20)
    check("no iron on floor 1", game.forces.player.get_item_production_statistics(S).get_input_count("iron-ore") == 0)
    local recipes = game.forces.player.recipes
    -- Iron is discovered with the first iron-rich rock dug up: the test's
    -- own bores have dug some by now.
    local iron_found = game.forces.player.technologies["ttc-iron-discovery"].researched
    check("belts, inserters and arms wait for iron; the burner mining drill never comes",
      (iron_found or not (recipes["transport-belt"].enabled or recipes["burner-inserter"].enabled
        or recipes["firearm-magazine"].enabled or recipes["light-armor"].enabled or recipes["stone-wall"].enabled))
      and prototypes.technology["ttc-first-iron"].prerequisites["ttc-iron-discovery"] ~= nil
      and prototypes.technology["ttc-firearms"].prerequisites["ttc-first-iron"] ~= nil
      and not recipes["burner-mining-drill"].enabled,
      {iron_found = iron_found, belt = recipes["transport-belt"].enabled,
        magazine = recipes["firearm-magazine"].enabled, drill = recipes["burner-mining-drill"].enabled})
    if remote.interfaces["freeplay"] then
      local ship = remote.call("freeplay", "get_ship_items")
      check("core drill waits in the crashed ship", ship["ttc-core-drill"] == 1, serpent.line(ship))
      check("wooden drill heads wait in the crashed ship", ship["ttc-wooden-drill-head"] == 5)
      check("radars for floors 1 and 2 wait in the crashed ship", ship["ttc-resource-radar"] == 1
        and ship["ttc-resource-radar-2"] == 1, ship)
      local carried = remote.call("freeplay", "get_created_items")
      check("the player starts with a pistol and 10 rounds", carried.pistol == 1
        and carried["firearm-magazine"] == 10, carried)
      local debris = remote.call("freeplay", "get_debris_items")
      check("2 coal, 15 iron plates and a floor 3 radar in the wreckage", debris.coal == 2
        and debris["iron-plate"] == 15 and debris["ttc-resource-radar-3"] == 1 and table_size(debris) == 3,
        serpent.line(debris))
      local intro = remote.call("freeplay", "get_custom_intro_message")
      check("freeplay's intro is the mod's own story, as in the chat", intro
        and intro[1] == "ttc.starter-instructions", intro)
    else
      L("no freeplay interface in the test map")
    end
    -- The first shaft's drops come small and often: ~90 sand and ~240 clay
    -- (glass and bricks for two bores), not left to luck.
    local surface_made = game.forces.player.get_item_production_statistics("nauvis")
    local first_sand, first_clay = surface_made.get_input_count("ttc-sand"), surface_made.get_input_count("ttc-clay")
    check("the first shaft brings up ~90 sand and ~240 clay", first_sand >= 75 and first_sand <= 105
      and first_clay >= 200 and first_clay <= 280, {first_sand, first_clay})
    if M then
      -- Floor 1's stairs run north and south: the loaders go east and west,
      -- once their spots are dug out (the east one is, at tick 9930).
      check("the core drill's loaders wait for their spots to be dug",
        S.count_entities_filtered({name = "ttc-fast-loader", position = M.position, radius = 4}) == 0)
      local output = M.get_output_inventory()
      -- Sand only comes on 3 hits in 4, and the test clears the output now
      -- and then: clay is the sure sign.
      check("moved drill keeps the shaft's clay and digs on",
        output.get_item_count("ttc-clay") > 0
          and (M.is_crafting() or output.get_item_count("stone") + output.get_item_count("ttc-iron-rich-rock") > 0),
          serpent.line(output.get_contents()))
      -- Of 23: the shaft took 10, or a little into the 11th when it broke through.
      check("the first shaft takes 10 wooden heads, the spare ones come down", arrival_spare == 12 or arrival_spare == 13,
        arrival_spare)
      -- One tick of a wooden head at the drill's speed is 1/90 of its life.
      check("the head being worn keeps its wear on the floor below", departing_wear and arrival_wear
        and math.abs(arrival_wear - departing_wear) < 0.03, {departing_wear, arrival_wear})
      check("fuel moved with the drill", M.get_fuel_inventory().get_item_count("wood") > 0 or M.burner.currently_burning ~= nil)
      M.get_output_inventory().clear()
    end
    check("reaching floor 1 unlocks the bore", game.forces.player.technologies["ttc-reach-floor-1"].researched
      and game.forces.player.recipes["ttc-mk1-bore"].enabled)
    -- Landing: the shaft's 5x5 (the drill and the stairs up) plus, on the
    -- stair sides only, two rows beyond, as wide.
    local reach = 5.5
    local left_top = {x = drill_position.x - reach, y = drill_position.y - reach}
    local right_bottom = {x = drill_position.x + reach - 1, y = drill_position.y + reach - 1}
    local open = count_tiles(left_top, right_bottom, "ttc-floor-1-ground")
    local paved = count_tiles(left_top, right_bottom, "ttc-stairwell")
    -- The drill already digging on: the shaft's tiles it's through are holes.
    local holed = count_tiles(left_top, right_bottom, "ttc-hole")
    check("landing is the shaft's 5x5 and two rows beyond each stairs, stairwell under the stairs up",
      open + paved + holed == 25 + 2 * 2 * 5 and paved == 6, {open, paved, holed})
    local function rock(dx, dy)
      return S.get_tile(drill_position.x + dx, drill_position.y + dy).name == "out-of-map"
    end
    check("the sides without stairs stay rock", rock(3, 0) and rock(-3, 0))
    check("nothing open beyond the landing", rock(0, 5) and rock(0, -5) and rock(3, 4))
    -- The stairs down stand on the ends of the pit's plus; their partners up
    -- at the same spot below, beside the drill, which lies across them.
    local stair_top = {x = drill_position.x, y = drill_position.y - 2}
    local stair = stair_top
    check("the drill lies along the shaft it digs, beside the stairs up", M and M.direction == defines.direction.east,
      M and M.direction)
    local down_stairs = game.surfaces.nauvis.find_entity("ttc-stairs", stair_top)
    local up_stairs = S.find_entity("ttc-stairs-up", stair)
    check("the shaft's stairs show among buildings from their top edge",
      game.surfaces.nauvis.count_entities_filtered({name = "ttc-stairs-art", position = {stair_top.x, stair_top.y - 0.5},
        radius = 0.1}) == 1 and S.count_entities_filtered({name = "ttc-stairs-up-art", position = {stair.x, stair.y - 0.5},
        radius = 0.1}) == 1)
    check("the shaft's stairs are a pair of stairs, 3 long, picked up from either end", down_stairs and up_stairs
      and down_stairs.minable_flag and up_stairs.minable_flag and up_stairs.prototype.mineable_properties.minable
      and down_stairs.direction == defines.direction.east
      and up_stairs.direction == defines.direction.east
      and down_stairs.bounding_box.right_bottom.x - down_stairs.bounding_box.left_top.x > 2.8,
      down_stairs and {down_stairs.minable_flag, down_stairs.direction, down_stairs.bounding_box})
    check("nothing can be built on the stairs", not S.can_place_entity({name = "wooden-chest", position = stair, force = "player"})
      and not game.surfaces.nauvis.can_place_entity({name = "wooden-chest", position = stair_top, force = "player"}))
    check("players can still walk the stairs", S.can_place_entity({name = "character", position = stair}))

    nauvis.request_to_generate_chunks({0, 0}, 4)
    nauvis.force_generate_chunk_requests()
    check("no ore on the starting surface", nauvis.count_entities_filtered({type = "resource"}) == 0,
      nauvis.count_entities_filtered({type = "resource"}))

    -- Shaft 1's stairs: down along the north and south rims, up below.
    local flights_down, down_problems = stairs_problems(nauvis, drill_position, 4)
    local flights_up, up_problems = stairs_problems(S, drill_position, 4)
    for _, problem in ipairs(up_problems) do
      down_problems[#down_problems + 1] = problem
    end
    check("every flight of stairs leads on three ways from its low half, none from its high half, and back",
      flights_down == 2 and flights_up == 2 and #down_problems == 0, {flights_down, flights_up, down_problems})
  elseif tick == 9930 then
    -- Dig out the core drill's east loader spot (checked at 10001); the
    -- loaders are off until ticked.
    tunnel.open(S, {{x = M.position.x + 3, y = M.position.y}}, "dirt-7")
    check("a core drill uses no loaders until told to",
      S.count_entities_filtered({name = "ttc-fast-loader", position = M.position, radius = 4}) == 0)
    remote.call("to-the-core", "set_core_drill_options", M.unit_number, {use_loaders = true})
    local ground = rock_grinder.get_output_inventory()
    check("ground iron-rich rock gives gravel and iron granules, no copper", ground.get_item_count("ttc-gravel") >= 30
      and ground.get_item_count("ttc-iron-granules") > 0 and ground.get_item_count("ttc-copper-granules") == 0,
      serpent.line(ground.get_contents()))
    check("a grinder grinds stone to gravel", grinder.get_output_inventory().get_item_count("ttc-gravel") > 0,
      serpent.line(grinder.get_output_inventory().get_contents()))
    check("a winnower lets dust blow away on the surface",
      winnower.get_inventory(defines.inventory.crafter_input).get_item_count("ttc-dust") + (winnower.is_crafting() and 3 or 0) < 10)
    local underground = S.create_entity({name = "ttc-winnower", position = {0, 0}, force = "player", raise_built = true})
    check("a winnower underground is taken back", not (underground and underground.valid))
    local duster = S.create_entity({name = "ttc-electric-duster", position = {0, 0}, force = "player",
      raise_built = true})
    check("an electric duster underground is taken back too", not (duster and duster.valid))
    check("buildings in the pit's way are dropped on the ground", not obstacle.valid
      and #game.surfaces.nauvis.find_entities_filtered({type = "item-entity", position = drill_position, radius = 8}) > 0)
    check("buildings just outside the pit stay when the drill goes down", pit_neighbour.valid)
  elseif tick == 9940 then
    M.insert({name = "coal", count = 50})
  elseif tick == 10050 then
    -- Resource radar: nothing above ground; underground the nearest vein not
    -- yet found, other than stone, with its ore shown on its nearest tile.
    local why = remote.call("to-the-core", "locate_vein", game.surfaces.nauvis.index, {x = 0, y = 0}).reason
    check("the resource radar does nothing above ground", why == "radar-above-ground", why)
    local wrong = remote.call("to-the-core", "locate_vein", S.index, {x = 3000.5, y = -3000.5}, 2).reason
    check("a radar works only on its own floor", wrong == "radar-wrong-floor", wrong)
    local function key_at(position)
      return remote.call("to-the-core", "vein_key_at", S.index, position)
    end
    -- Far from the tunnels: open up the nearest clay vein's nearest tile, so
    -- the radar has to look past it.
    local origin = {x = 3000.5, y = -3000.5}
    local opened
    for r = 0, 80 do
      for dx = -r, r do
        for _, dy in ipairs({-r, r}) do
          for _, offset in ipairs({{dx, dy}, {dy, dx}}) do
            local position = {x = origin.x + offset[1], y = origin.y + offset[2]}
            if not opened and remote.call("to-the-core", "vein_at", S.index, position) == "ttc-clay" then
              opened = position
            end
          end
        end
      end
      if opened then
        break
      end
    end
    tunnel.open(S, {opened}, "dirt-7")
    local function locate()
      local found = remote.call("to-the-core", "locate_vein", S.index, origin, 1)
      return not found.reason and found or nil, found.reason
    end
    local first, why_not = locate()
    local second = first and locate()
    local function shows_ore(found)
      return S.count_entities_filtered({name = "ttc-vein-" .. found.vein, position = found.position}) == 1
        and tunnel.is_void(S, found.position)
    end
    check("the radar finds a vein through the rock", first and first.vein ~= "stone"
      and remote.call("to-the-core", "vein_at", S.index, first.position) == first.vein and shows_ore(first),
      serpent.line({first, why_not}))
    check("the radar looks past a vein a tunnel has reached", first and key_at(first.position) ~= key_at(opened),
      serpent.line({first, opened}))
    check("each use finds a different vein", second and second.vein ~= "stone" and shows_ore(second)
      and key_at(second.position) ~= key_at(first.position) and key_at(second.position) ~= key_at(opened),
      serpent.line(second))
    local function expected(found)
      local angle = math.deg(math.atan2(found.position.x - origin.x, origin.y - found.position.y)) % 360
      local names = {"north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"}
      return names[math.floor((angle + 22.5) / 45) % 8 + 1]
    end
    check("the radar says which way the vein is", first and first.direction == expected(first)
      and second.direction == expected(second), serpent.line({first and first.direction, second and second.direction}))
    -- The revealed tile keeps its ore when the rock next to it is dug.
    if first then
      tunnel.open(S, {{x = first.position.x + 1, y = first.position.y}}, "dirt-7")
      check("a revealed tile's ore stays when the rock around it changes", shows_ore(first))
    end
  elseif tick == 10001 then
    local loaders = S.find_entities_filtered({name = "ttc-fast-loader", position = M.position, radius = 4})
    check("a core drill loader appears once its spot is dug, an input facing the drill", #loaders == 1
      and loaders[1].loader_type == "input" and loaders[1].direction == defines.direction.west
      and loaders[1].position.x == M.position.x + 3 and loaders[1].position.y == M.position.y,
      loaders[1] and {loaders[1].position, loaders[1].loader_type, loaders[1].direction})
    remote.call("to-the-core", "set_core_drill_options", M.unit_number, {use_loaders = false})
    check("unticked, the core drill's loaders go",
      S.count_entities_filtered({name = "ttc-fast-loader", position = M.position, radius = 4}) == 0)
    remote.call("to-the-core", "set_core_drill_options", M.unit_number, {use_loaders = true})
    -- Veins from here on: everything set up below sees them.
    remote.call("to-the-core", "set_veins", true)
    -- A Mk3 (3 wide) on floor 1: each tile still takes 10 hits.
    tunnel.open_area(S, {x = 119, y = 44}, {x = 121, y = 46}, "stone-path")
    wide_bore = S.create_entity({name = "ttc-mk3-bore", position = {120.5, 45.5}, direction = east, force = "player",
      raise_built = true})
    wide_bore.insert({name = "ttc-clay-drill-head", count = 3})
    wide_bore.insert({name = "coal", count = 10})
    -- A bore set not to mine walls, somewhere its way is plain rock.
    local function plain(x, top)
      for dx = 1, 2 do
        for y = top, top + 1 do
          if remote.call("to-the-core", "vein_at", S.index, {x = x + dx + 0.5, y = y + 0.5}) then
            return false
          end
        end
      end
      return true
    end
    while not plain(shy_x, 88) do
      shy_x = shy_x + 3
    end
    tunnel.open_area(S, {x = shy_x - 1, y = 88}, {x = shy_x, y = 89}, "stone-path")
    wall_shy = S.create_entity({name = "ttc-mk1-bore", position = {shy_x, 89}, direction = east, force = "player",
      raise_built = true})
    wall_shy.insert({name = "ttc-iron-drill-head", count = 2})
    wall_shy.insert({name = "coal", count = 5})
    remote.call("to-the-core", "set_bore_options", wall_shy.unit_number, {mine_walls = false})
    -- A Mk2 with no pusher: it digs its face out and waits.
    -- Somewhere its face is plain rock, so the face is gone in time.
    stocker_x = 130
    while remote.call("to-the-core", "vein_at", S.index, {x = stocker_x + 2.5, y = 44.5})
      or remote.call("to-the-core", "vein_at", S.index, {x = stocker_x + 2.5, y = 45.5}) do
      stocker_x = stocker_x + 3
    end
    tunnel.open_area(S, {x = stocker_x - 2, y = 44}, {x = stocker_x + 1, y = 45}, "stone-path")
    stocker = S.create_entity({name = "ttc-mk2-bore", position = {stocker_x + 1, 45}, direction = east, force = "player",
      raise_built = true})
    local stocker_hub = S.create_entity({name = "constant-combinator", position = {stocker_x - 1.5, 44.5}, force = "player"})
    stocker_hub.get_wire_connector(defines.wire_connector_id.circuit_red, true)
      .connect_to(stocker.get_wire_connector(defines.wire_connector_id.circuit_red, true), false)
    remote.call("to-the-core", "set_bore_options", stocker.unit_number, {read_hits = true})
    stocker.insert({name = "ttc-iron-drill-head", count = 2})
    stocker.insert({name = "coal", count = 5})
    -- A bore facing a wall that is half open already: half the hits.
    tunnel.open_area(S, {x = 88, y = 44}, {x = 89, y = 45}, "stone-path")
    tunnel.open(S, {{x = 90.5, y = 44.5}}, "stone-path")
    half_bore = S.create_entity({name = "ttc-mk1-bore", position = {89, 45}, direction = east, force = "player",
      raise_built = true})
    half_bore.insert({name = "ttc-clay-drill-head", count = 2})
    half_bore.insert({name = "coal", count = 5})
    -- Manholes from an older save: one over dug-out ground on floor 1, one
    -- over rock; loading turns them into holes.
    tunnel.open_area(S, {x = 70, y = 44}, {x = 71, y = 45}, "stone-path")
    game.surfaces.nauvis.create_entity({name = "ttc-manhole", position = {71, 45}, force = "player"})
    game.surfaces.nauvis.create_entity({name = "ttc-manhole", position = {81, 45}, force = "player"})
    remote.call("to-the-core", "migrate_manholes")
    -- A bore in a short corridor with a pusher, all on one wire: it takes two
    -- pushes to reach the rock, then the pusher is blocked and sends no pulse.
    tunnel.open_area(S, {x = 58, y = 44}, {x = 63, y = 45}, "stone-path")
    T = S.create_entity({name = "ttc-mk1-bore", position = {61, 45}, direction = east,
      force = "player", raise_built = true})
    T.insert({name = "ttc-clay-drill-head", count = 5})
    T.insert({name = "coal", count = 10})
    local red = defines.wire_connector_id.circuit_red
    local T_pusher = pusher_at(S, {59.5, 44.5})
    local hub = S.create_entity({name = "constant-combinator", position = {58.5, 44.5}, force = "player"})
    hub.get_wire_connector(red, true).connect_to(T.get_wire_connector(red, true), false)
    hub.get_wire_connector(red, true).connect_to(T_pusher.get_wire_connector(red, true), false)
    remote.call("to-the-core", "set_bore_options", T.unit_number, {read_hits = true})
    remote.call("mobile-platforms", "set_pusher_options", T_pusher.unit_number, {read_moved = true})
    pulses = 0
    -- A pusher in a short corridor, with nothing to push.
    tunnel.open_area(S, {x = 58, y = 48}, {x = 60, y = 48}, "stone-path")
    lone_pusher = pusher_at(S, {58.5, 48.5})
    -- Builder inserters, picking from a chest to the west (an inserter picks
    -- up on the side it faces) and building to the east.
    tunnel.open_area(S, {x = 170, y = 44}, {x = 176, y = 49}, "stone-path")
    local function builder_at(y, x, item, rotation, side)
      local source = S.create_entity({name = "iron-chest", position = {x - 1, y}, force = "player"})
      source.insert({name = item, count = 1})
      local placed = S.create_entity({name = "ttc-builder-inserter", position = {x, y}, direction = defines.direction.west,
        force = "player", raise_built = true})
      remote.call("mobile-platforms", "set_builder_options", placed.unit_number, {rotation = rotation, side = side})
      return source
    end
    builder_at(44.5, 171.5, "transport-belt", 2, "left")
    builder_at(47.5, 171.5, "stone-furnace", 1, "right")
    refused_chest = builder_at(45.5, 175.5, "stone-furnace", 1, "left")
    S.create_entity({name = "iron-chest", position = {176.5, 45.5}, force = "player"})
    -- A pole built near one with a red wire but no green.
    tunnel.open_area(S, {x = 170, y = 51}, {x = 176, y = 52}, "stone-path")
    builder_at(51.5, 171.5, "small-electric-pole", 1, "left")
    -- Settings through blueprints and copy-paste: a builder's (checked with
    -- the core drill's, at 10343), and its blueprint built turned.
    local copied = S.create_entity({name = "ttc-builder-inserter", position = {171.5, 49.5},
      direction = defines.direction.west, force = "player", raise_built = true})
    remote.call("mobile-platforms", "set_builder_options", copied.unit_number, {rotation = 3, side = "right"})
    check_settings("mobile-platforms", copied, {174.5, 49.5})
    local print_inventory = game.create_inventory(1)
    print_inventory.insert({name = "blueprint"})
    local print_stack = print_inventory[1]
    local mapping = print_stack.create_blueprint({surface = S, force = "player", area = {{171, 49}, {172, 50}}})
    remote.call("mobile-platforms", "tag_blueprint", print_stack, mapping)
    -- Placed turned a quarter clockwise: facing north, it builds facing west.
    tunnel.open_area(S, {x = 206, y = 56}, {x = 208, y = 57}, "stone-path")
    local turned_ghost = print_stack.build_blueprint({surface = S, force = "player", position = {207.5, 56.5},
      direction = defines.direction.east, build_mode = defines.build_mode.forced})[1]
    local _, turned_builder = turned_ghost.revive({raise_revive = true})
    local turned_options = turned_builder and remote.call("mobile-platforms", "get_settings", turned_builder)
    check("a builder's settings turn with a turned blueprint", turned_builder
      and turned_builder.direction == defines.direction.north and turned_options and turned_options.rotation == 4
      and turned_options.side == "right", {turned_builder and turned_builder.direction, turned_options})
    turned_builder.destroy({raise_destroy = true})
    copied.destroy({raise_destroy = true})
    print_inventory.destroy()
    -- And a pusher's and a bore's.
    tunnel.open_area(S, {x = 200, y = 44}, {x = 222, y = 49}, "stone-path")
    local source_pusher = pusher_at(S, {201.5, 44.5})
    remote.call("mobile-platforms", "set_pusher_options", source_pusher.unit_number, {read_moved = true})
    local source_bore = S.create_entity({name = "ttc-mk2-bore", position = {205, 47}, direction = east,
      force = "player", raise_built = true})
    remote.call("to-the-core", "set_bore_options", source_bore.unit_number,
      {mine_veins = false, read_hits = true})
    check_settings("mobile-platforms", source_pusher, {220.5, 44.5})
    check_settings("to-the-core", source_bore, {218, 47})
    for _, placed in pairs({source_pusher, source_bore}) do
      if placed and placed.valid then
        placed.destroy({raise_destroy = true})
      end
    end
    -- A Mk2 on a platform with an unloader at its rear: pushed, the unloader
    -- comes along and keeps unloading.
    tunnel.open_area(S, {x = 147, y = 78}, {x = 166, y = 79}, "dirt-7")
    local flip_tiles = {}
    for x = 150, 154 do
      for y = 78, 79 do
        flip_tiles[#flip_tiles + 1] = {name = "ttc-mobile-floor", position = {x, y}}
      end
    end
    S.set_tiles(flip_tiles)
    pusher_at(S, {150.5, 78.5})
    flip_bore = S.create_entity({name = "ttc-mk2-bore", position = {153, 79}, direction = east, force = "player",
      raise_built = true})
    S.create_entity({name = "ttc-bore-unloader", position = {151.5, 79.5}, direction = west, type = "output",
      force = "player", raise_built = true})
    -- A bore taken away mid-face and put back (checked at 10351 and 10391).
    -- Vein rock ahead would take far longer: plain rock, wherever that is.
    regrown_x = 200
    while remote.call("to-the-core", "vein_at", S.index, {x = regrown_x + 3.5, y = 52.5})
      or remote.call("to-the-core", "vein_at", S.index, {x = regrown_x + 3.5, y = 53.5}) do
      regrown_x = regrown_x + 3
    end
    tunnel.open_area(S, {x = regrown_x, y = 52}, {x = regrown_x + 2, y = 53}, "stone-path")
    regrown_bore = S.create_entity({name = "ttc-mk1-bore", position = {regrown_x + 2, 53}, direction = east,
      force = "player", raise_built = true})
    regrown_bore.insert({name = "ttc-iron-drill-head", count = 1})
    regrown_bore.insert({name = "coal", count = 5})
    built_pole_source = S.create_entity({name = "small-electric-pole", position = {175.5, 51.5}, force = "player"})
    S.create_entity({name = "constant-combinator", position = {175.5, 52.5}, force = "player"})
      .get_wire_connector(defines.wire_connector_id.circuit_red, true)
      .connect_to(built_pole_source.get_wire_connector(defines.wire_connector_id.circuit_red, true), false)
    -- A pole on a travelling platform, wired to one left behind.
    tunnel.open_area(S, {x = 147, y = 74}, {x = 166, y = 76}, "dirt-7")
    local long_tiles = {}
    for x = 150, 151 do
      for y = 74, 75 do
        long_tiles[#long_tiles + 1] = {name = "ttc-mobile-floor", position = {x, y}}
      end
    end
    S.set_tiles(long_tiles)
    pusher_at(S, {150.5, 74.5})
    wire_pole = S.create_entity({name = "small-electric-pole", position = {148.5, 74.5}, force = "player"})
    travelling_pole = S.create_entity({name = "small-electric-pole", position = {151.5, 74.5}, force = "player"})
    wire_pole.get_wire_connector(defines.wire_connector_id.circuit_red, true)
      .connect_to(travelling_pole.get_wire_connector(defines.wire_connector_id.circuit_red, true), false)
    -- A platform with things on it: room for two pushes, then rock.
    tunnel.open_area(S, {x = 149, y = 60}, {x = 155, y = 61}, "dirt-7")
    local tiles = {}
    for x = 150, 153 do
      for y = 60, 61 do
        tiles[#tiles + 1] = {name = "ttc-mobile-floor", position = {x, y}}
      end
    end
    -- A second platform whose furnace sticks out past the tiles.
    tunnel.open_area(S, {x = 150, y = 64}, {x = 155, y = 65}, "dirt-7")
    for x = 150, 151 do
      for y = 64, 65 do
        tiles[#tiles + 1] = {name = "ttc-mobile-floor", position = {x, y}}
      end
    end
    -- A third with two bores side by side, only one of them digging.
    tunnel.open_area(S, {x = 149, y = 68}, {x = 151, y = 71}, "dirt-7")
    for x = 149, 151 do
      for y = 68, 71 do
        tiles[#tiles + 1] = {name = "ttc-mobile-floor", position = {x, y}}
      end
    end
    S.set_tiles(tiles)
    platform_pusher = pusher_at(S, {150.5, 60.5})
    platform_chest = S.create_entity({name = "iron-chest", position = {152.5, 60.5}, force = "player"})
    platform_chest.insert({name = "wood", count = 10})
    platform_belt = S.create_entity({name = "transport-belt", position = {151.5, 61.5}, direction = east, force = "player"})
    platform_belt.get_transport_line(1).insert_at_back({name = "stone", count = 1})
    -- Planned buildings, one of them a belt, which can't teleport as a building.
    S.create_entity({name = "entity-ghost", inner_name = "iron-chest", position = {153.5, 60.5}, force = "player"})
    S.create_entity({name = "entity-ghost", inner_name = "transport-belt", position = {153.5, 61.5}, direction = east,
      force = "player"})
    -- Wired to something that stays behind.
    belt_wire_source = S.create_entity({name = "constant-combinator", position = {149.5, 61.5}, force = "player"})
    belt_wire_source.get_wire_connector(defines.wire_connector_id.circuit_red, true)
      .connect_to(platform_belt.get_wire_connector(defines.wire_connector_id.circuit_red, true), false)
    platform_inserter = S.create_entity({name = "burner-inserter", position = {152.5, 61.5}, direction = east,
      force = "player"})
    stuck_pusher = pusher_at(S, {150.5, 64.5})
    S.create_entity({name = "stone-furnace", position = {152, 65}, force = "player"})
    paired_pusher = pusher_at(S, {149.5, 68.5})
    paired_digging = S.create_entity({name = "ttc-mk1-bore", position = {151, 69}, direction = east, force = "player",
      raise_built = true})
    paired_digging.insert({name = "ttc-iron-drill-head", count = 3})
    paired_digging.insert({name = "coal", count = 5})
    paired_idle = S.create_entity({name = "ttc-mk1-bore", position = {151, 71}, direction = east, force = "player",
      raise_built = true})
    -- Two electric bores facing plain floor 1 rock (10 hits a tile): one on
    -- depleted uranium heads (24 hits a second, over the 20 of two tiles a
    -- second), one on clay heads (2).
    local soft_y = 100
    local function plain(y)
      for dy = 0, 1 do
        if remote.call("to-the-core", "vein_at", S.index, {x = 302.5, y = y + dy + 0.5}) then
          return false
        end
      end
      return true
    end
    for _, head in ipairs({"ttc-depleted-uranium-drill-head", "ttc-clay-drill-head"}) do
      while not plain(soft_y) do
        soft_y = soft_y + 2
      end
      tunnel.open_area(S, {x = 300, y = soft_y}, {x = 301, y = soft_y + 1}, "dirt-7")
      local bore = S.create_entity({name = "ttc-mk2-bore", position = {301, soft_y + 1}, direction = east,
        force = "player", raise_built = true})
      bore.insert({name = head, count = 1})
      capped_bores[#capped_bores + 1] = {entity = bore, head = head}
      soft_y = soft_y + 4
    end
    -- Find a stone vein out east and set a bore up facing it, with plain
    -- rock beside the vein on the other half of the face.
    -- Four such spots, each well clear of the one before: the vein bore's,
    -- the picky one's, the crusher's and the rich one's.
    local last
    for x = 200, 400 do
      for y = -40, 40 do
        if not rich_tile and (not last or math.abs(x - last.x) > 6)
          and remote.call("to-the-core", "vein_at", S.index, {x = x, y = y}) == "stone"
          and not remote.call("to-the-core", "vein_at", S.index, {x = x - 2, y = y})
          and not remote.call("to-the-core", "vein_at", S.index, {x = x - 1, y = y})
          and not remote.call("to-the-core", "vein_at", S.index, {x = x, y = y + 1}) then
          last = {x = x, y = y}
          if not vein_tile then
            vein_tile = last
          elseif not picky_tile then
            picky_tile = last
          elseif not crush_tile then
            crush_tile = last
          else
            rich_tile = last
          end
        end
      end
    end
    check("floor 1 has stone veins", vein_tile ~= nil and picky_tile ~= nil)
    if picky_tile then
      -- A bore facing the same mix of vein and plain rock, set not to mine veins.
      local room = {}
      for dx = -2, -1 do
        for dy = 0, 1 do
          room[#room + 1] = {x = picky_tile.x + dx, y = picky_tile.y + dy}
        end
      end
      tunnel.open(S, room, "dirt-7")
      picky = S.create_entity({name = "ttc-mk1-bore", position = {picky_tile.x - 1, picky_tile.y + 1}, direction = east,
        force = "player", raise_built = true})
      picky.insert({name = "ttc-iron-drill-head", count = 5})
      picky.insert({name = "coal", count = 10})
      remote.call("to-the-core", "set_bore_options", picky.unit_number, {mine_veins = false, read_hits = true})
      -- Wired to a combinator behind it, to read its hits remaining.
      tunnel.open(S, {{x = picky_tile.x - 3, y = picky_tile.y}}, "dirt-7")
      local reader = S.create_entity({name = "constant-combinator", position = {picky_tile.x - 2.5, picky_tile.y + 0.5},
        force = "player"})
      reader.get_wire_connector(defines.wire_connector_id.circuit_red, true).connect_to(
        picky.get_wire_connector(defines.wire_connector_id.circuit_red, true))
    end
    if crush_tile then
      -- And one crushing through its vein: 10 hits' worth a hit, so the
      -- vein's 400 go in 40.
      local room = {}
      for dx = -2, -1 do
        for dy = 0, 1 do
          room[#room + 1] = {x = crush_tile.x + dx, y = crush_tile.y + dy}
        end
      end
      tunnel.open(S, room, "dirt-7")
      crusher = S.create_entity({name = "ttc-mk1-bore", position = {crush_tile.x - 1, crush_tile.y + 1},
        direction = east, force = "player", raise_built = true})
      crusher.insert({name = "ttc-iron-drill-head", count = 5})
      crusher.insert({name = "coal", count = 10})
      remote.call("to-the-core", "set_bore_options", crusher.unit_number, {crush_veins = true})
      local crushing = game.forces.player.technologies["ttc-vein-crushing"]
      crushing.researched = true
    end
    if rich_tile then
      -- The vein bore's twin on its own force, with +900% mining
      -- productivity: its vein hits bring up ten times the stone.
      local force = game.forces["ttc-test-rich"] or game.create_force("ttc-test-rich")
      force.mining_drill_productivity_bonus = 9
      local room = {}
      for dx = -2, -1 do
        for dy = 0, 1 do
          room[#room + 1] = {x = rich_tile.x + dx, y = rich_tile.y + dy}
        end
      end
      tunnel.open(S, room, "dirt-7")
      rich = S.create_entity({name = "ttc-mk1-bore", position = {rich_tile.x - 1, rich_tile.y + 1},
        direction = east, force = force, raise_built = true})
      rich.insert({name = "ttc-iron-drill-head", count = 5})
      rich.insert({name = "coal", count = 10})
    end
    local clay = nil
    for x = 200, 400, 2 do
      for y = -40, 40, 2 do
        clay = clay or remote.call("to-the-core", "vein_at", S.index, {x = x, y = y}) == "ttc-clay" and {x, y} or nil
      end
    end
    check("floor 1 has clay veins", clay ~= nil and prototypes.entity["ttc-vein-ttc-clay"] ~= nil)
    if vein_tile then
      local body = {}
      for dx = -2, -1 do
        for dy = 0, 1 do
          body[#body + 1] = {x = vein_tile.x + dx, y = vein_tile.y + dy}
        end
      end
      tunnel.open(S, body, "dirt-7")
      V = S.create_entity({name = "ttc-mk1-bore", position = {vein_tile.x - 1, vein_tile.y + 1}, direction = east,
        force = "player", raise_built = true})
      -- Iron heads: 3 hits a second, so the plain rock (10 hits) breaks
      -- within a few seconds while the vein (400) holds.
      V.insert({name = "ttc-iron-drill-head", count = 5})
      V.insert({name = "coal", count = 10})
      check("exposed vein rock shows its ore", S.find_entity("ttc-vein-stone", {vein_tile.x + 0.5, vein_tile.y + 0.5}) ~= nil)
    end
  elseif tick == 10021 then
    -- Turned to take items in, a loader feeds the drill: what isn't a drill
    -- head goes into its output, and so out of the other side.
    local loader = S.find_entities_filtered({name = "ttc-fast-loader", position = M.position, radius = 4})[1]
    fed_loader = loader
    if loader then
      loader.loader_type = "input"
      -- What it held as an output loader is cleared first, to make room.
      -- (The test empties the drill's output every 60 ticks: checked before
      -- the next.)
      for line = 1, 2 do
        loader.get_transport_line(line).clear()
      end
      fed_plates = loader.get_transport_line(1).insert_at_back({name = "ttc-hardened-stone", count = 1}) and 1 or 0
    end
  elseif tick == 10039 then
    local on_belt = fed_loader and fed_loader.valid and (fed_loader.get_transport_line(1).get_item_count("ttc-hardened-stone")
      + fed_loader.get_transport_line(2).get_item_count("ttc-hardened-stone"))
    -- Something the drill digs (on deeper shafts), so its output takes it.
    check("a core drill loader turned to input feeds the drill's output", fed_plates == 1 and on_belt == 0
      and M.get_output_inventory().get_item_count("ttc-hardened-stone") == 1,
      {fed_plates, on_belt, M.get_output_inventory().get_item_count("ttc-hardened-stone")})
    if fed_loader and fed_loader.valid then
      fed_loader.loader_type = "output"
    end
    M.get_output_inventory().remove({name = "ttc-hardened-stone", count = 1})
    -- A deep shaft brings up 15 hardened stone a second, which doesn't
    -- stack: the output has room for a second's worth.
    local held = M.get_output_inventory().insert({name = "ttc-hardened-stone", count = 15})
    M.get_output_inventory().remove({name = "ttc-hardened-stone", count = held})
    check("the core drill's output holds a second of the deepest shaft's hardened stone", held == 15, held)
    check("the core drill's loaders and bore unloaders are red: a fast belt's speed",
      prototypes.entity["ttc-fast-loader"].belt_speed == prototypes.entity["fast-transport-belt"].belt_speed
      and prototypes.entity["ttc-bore-unloader"].belt_speed == prototypes.entity["fast-transport-belt"].belt_speed
      and fed_loader and fed_loader.valid and fed_loader.name == "ttc-fast-loader")
  elseif tick == 9701 then
    -- A bore on the landing past the stairs, facing the short wall: the rock
    -- ahead is still under the landing's 7x7 art, which mustn't block.
    beside = S.create_entity({name = "ttc-mk1-bore", position = {drill_position.x + 1.5, drill_position.y + 3.5},
      direction = east, force = "player", raise_built = true})
    check("bore fits on the landing beside the drill", beside ~= nil)
    if beside then
      beside.insert({name = "ttc-clay-drill-head", count = 2})
      beside.insert({name = "coal", count = 5})
    end
  elseif tick == 10101 then
    local rested = {}
    for _, capped in ipairs(capped_bores) do
      rested[capped.head] = capped.rested or false
    end
    check("a head faster than two tiles a second of soft rock rests; a slow one doesn't",
      rested["ttc-depleted-uranium-drill-head"] == true and rested["ttc-clay-drill-head"] == false, rested)
    check("bore facing the landing's short wall digs", beside and beside.custom_status
      and beside.custom_status.label[1] ~= "ttc-status.front-blocked", beside and beside.custom_status and serpent.line(beside.custom_status.label))
    -- A belt and a pipe coming up from floor 1 to the surface.
    local nauvis = game.surfaces.nauvis
    for _, entity in pairs(nauvis.find_entities_filtered({position = {99.5, 104.5}, radius = 1.5})) do
      if entity.type ~= "character" then
        entity.destroy()
      end
    end
    lift = nauvis.create_entity({name = "ttc-underground-belt-up", position = {99.5, 104.5},
      direction = defines.direction.east, force = "player", raise_built = true})
    local inlet = S.find_entity("ttc-underground-belt-up-inlet", {99.5, 104.5})
    if inlet then
      inlet.get_transport_line(2).insert_at_back({name = "stone", count = 1})
    end
    lift_pump = nauvis.create_entity({name = "ttc-pipe-down", position = {100.5, 104.5}, force = "player", raise_built = true})
    local pump_inlet = S.find_entity("ttc-pipe-down-outlet", {100.5, 104.5})
    if pump_inlet then
      pump_inlet.set_fluid(1, {name = "water", amount = 100})
    end
    -- Floor 5 is too hot for the burner bore; the electric one waits for
    -- coolant.
    local hot = game.create_surface("ttc-floor-5", {width = 1, height = 1})
    tunnel.open_area(hot, {x = -6, y = -3}, {x = 6, y = 3}, "red-desert-0")
    hot_mk2 = hot.create_entity({name = "ttc-mk2-bore", position = {6, -1}, direction = east, force = "player", raise_built = true})
    hot_mk2.insert({name = "ttc-depleted-uranium-drill-head", count = 1})
    hot_mk1 = hot.create_entity({name = "ttc-mk1-bore", position = {6, 2}, direction = east, force = "player", raise_built = true})
    hot_mk1.insert({name = "ttc-depleted-uranium-drill-head", count = 1})
    hot_mk1.insert({name = "coal", count = 10})
    -- An electric bore with coolant digs here.
    tunnel.open_area(hot, {x = 3, y = 5}, {x = 6, y = 8}, "red-desert-0")
    cooled_mk2 = hot.create_entity({name = "ttc-mk2-bore", position = {6, 7}, direction = east, force = "player",
      raise_built = true})
    cooled_mk2.insert({name = "ttc-depleted-uranium-drill-head", count = 1})
    cooled_mk2.set_fluid(1, {name = "ttc-coolant", amount = 200})
    hot_mk3 = hot.create_entity({name = "ttc-mk3-bore", position = {-4.5, -0.5}, direction = defines.direction.west, force = "player", raise_built = true})
    hot_mk3.insert({name = "ttc-depleted-uranium-drill-head", count = 1})
    hot_mk3.insert({name = "coal", count = 10})
    hot_mk3.set_fluid(1, {name = "ttc-coolant", amount = 200})
    -- One with no coolant: on a hot floor it can't dig dry.
    tunnel.open_area(hot, {x = -6, y = -9}, {x = -3, y = -6}, "red-desert-0")
    dry_mk3 = hot.create_entity({name = "ttc-mk3-bore", position = {-4.5, -7.5}, direction = defines.direction.west,
      force = "player", raise_built = true})
    dry_mk3.insert({name = "ttc-depleted-uranium-drill-head", count = 1})
    -- One beside it on drilling mud: on a hot floor, 25% speed.
    tunnel.open_area(hot, {x = -6, y = 5}, {x = -3, y = 8}, "red-desert-0")
    mud_mk3 = hot.create_entity({name = "ttc-mk3-bore", position = {-4.5, 6.5}, direction = defines.direction.west,
      force = "player", raise_built = true})
    mud_mk3.insert({name = "ttc-depleted-uranium-drill-head", count = 1})
    mud_mk3.insert({name = "coal", count = 10})
    mud_mk3.set_fluid(1, {name = "ttc-drilling-mud", amount = 200})
    -- Uranium is only in its veins: a Mk3 facing one.
    local uranium_tile
    for x = -200, 200, 2 do
      for y = -60, 60, 2 do
        if not uranium_tile and remote.call("to-the-core", "vein_at", hot.index, {x = x, y = y}) == "uranium-ore" then
          uranium_tile = {x = x, y = y}
        end
      end
    end
    if uranium_tile then
      tunnel.open_area(hot, {x = uranium_tile.x - 3, y = uranium_tile.y - 1}, {x = uranium_tile.x - 1, y = uranium_tile.y + 1},
        "red-desert-0")
      uranium_bore = hot.create_entity({name = "ttc-mk3-bore", position = {uranium_tile.x - 1.5, uranium_tile.y + 0.5},
        direction = east, force = "player", raise_built = true})
      uranium_bore.insert({name = "ttc-depleted-uranium-drill-head", count = 1})
      uranium_bore.insert({name = "coal", count = 10})
    end
    -- Floor 4: all in the walls, no veins.
    local deep = game.create_surface("ttc-floor-4", {width = 1, height = 1})
    local deep_veins = 0
    for x = -200, 200, 2 do
      for y = -60, 60, 2 do
        if remote.call("to-the-core", "vein_at", deep.index, {x = x, y = y}) then
          deep_veins = deep_veins + 1
        end
      end
    end
    check("floor 4 has no veins", deep_veins == 0, deep_veins)
    -- An egg about to hatch in a chest, out in a room on floor 4.
    tunnel.open_area(deep, {x = 0, y = -50}, {x = 8, y = -42}, "dry-dirt")
    egg_chest = deep.create_entity({name = "wooden-chest", position = {4.5, -45.5}, force = "player"})
    egg_chest.insert({name = "ttc-biter-egg", count = 1})
    egg_chest.get_inventory(defines.inventory.chest)[1].spoil_percent = 0.99
    -- A core drill on floor 4, digging towards hot floor 5: it needs bore
    -- coolant piped in.
    tunnel.open_area(deep, {x = 20, y = -50}, {x = 28, y = -42}, "dry-dirt")
    fluid_drill = deep.create_entity({name = "ttc-core-drill", position = {24.5, -45.5}, force = "player",
      raise_built = true})
    fluid_drill.insert({name = "ttc-reinforced-drill-head", count = 3})
    fluid_drill.insert({name = "coal", count = 50})
    -- A clay head on floor 4: too soft, a quarter of the hits.
    local soft_x = 0
    while remote.call("to-the-core", "vein_at", deep.index, {x = soft_x + 3.5, y = 80.5})
      or remote.call("to-the-core", "vein_at", deep.index, {x = soft_x + 3.5, y = 81.5}) do
      soft_x = soft_x + 3
    end
    tunnel.open_area(deep, {x = soft_x, y = 80}, {x = soft_x + 2, y = 81}, "dry-dirt")
    soft_bore = deep.create_entity({name = "ttc-mk2-bore", position = {soft_x + 2, 81}, direction = east,
      force = "player", raise_built = true})
    soft_bore.insert({name = "ttc-clay-drill-head", count = 2})
  elseif tick > 10101 and tick < 11000 and tick % 10 == 0 then
    -- Keep the Mk3 cooled: with depleted uranium heads it uses ~135 coolant a second.
    for _, cooled in ipairs({hot_mk3, mud_mk3}) do
      if cooled and cooled.valid then
        cooled.set_fluid(1, {name = cooled == mud_mk3 and "ttc-drilling-mud" or "ttc-coolant", amount = 200})
        cooled.get_output_inventory().clear()
      end
    end
    -- The electric bore's coolant, topped up, counting what it used.
    if cooled_mk2 and cooled_mk2.valid then
      local left = cooled_mk2.get_fluid(1)
      if cooled_mk2_used then
        cooled_mk2_used.amount = cooled_mk2_used.amount + 200 - (left and left.amount or 0)
        cooled_mk2_used.ticks = cooled_mk2_used.ticks + 10
      else
        cooled_mk2_used = {amount = 0, ticks = 0}
      end
      cooled_mk2.set_fluid(1, {name = "ttc-coolant", amount = 200})
      cooled_mk2.get_output_inventory().clear()
    end
    -- The vein bore's output, counted up before it's cleared.
    if V and V.valid then
      for _, item in pairs(V.get_output_inventory().get_contents()) do
        vein_drops[item.name] = (vein_drops[item.name] or 0) + item.count
      end
      V.get_output_inventory().clear()
    end
    if rich and rich.valid then
      for _, item in pairs(rich.get_output_inventory().get_contents()) do
        rich_drops[item.name] = (rich_drops[item.name] or 0) + item.count
      end
      rich.get_output_inventory().clear()
    end
  elseif tick == 12401 then
    for _, id in ipairs({defines.wire_connector_id.pole_copper, defines.wire_connector_id.circuit_red}) do
      check("a wire stretches however far a platform goes", travelling_pole.position.x > 158
        and travelling_pole.get_wire_connector(id, false).is_connected_to(wire_pole.get_wire_connector(id, false)),
        travelling_pole.position)
    end
  elseif tick == 10401 then
    -- Mobile floor in the row below a floor 2 core drill's spot, inside its
    -- 7x7 landing but off its stairs (on the left and right): it moves.
    tunnel.open_area(S, {x = 242, y = 61}, {x = 248, y = 72}, "dirt-7")
    S.create_entity({name = "ttc-shaft-bottom-we", position = {245.5, 64.5}, force = "player"})
    local landing_floor = {}
    for x = 244, 246 do
      for y = 67, 68 do
        landing_floor[#landing_floor + 1] = {name = "ttc-mobile-floor", position = {x, y}}
      end
    end
    -- And a one-tile platform with a chest in its way.
    tunnel.open_area(S, {x = 252, y = 61}, {x = 255, y = 61}, "dirt-7")
    landing_floor[#landing_floor + 1] = {name = "ttc-mobile-floor", position = {252, 61}}
    S.set_tiles(landing_floor)
    landing_pusher = pusher_at(S, {245.5, 67.5}, defines.direction.south)
    chest_pusher = pusher_at(S, {252.5, 61.5})
    S.create_entity({name = "iron-chest", position = {253.5, 61.5}, force = "player"})
    -- Ghosts of a top end: above open ground, their bottom end shows planned
    -- below; above rock they're refused; built, the plan makes way.
    local nauvis = game.surfaces.nauvis
    local function top_ghost(position)
      return nauvis.create_entity({name = "entity-ghost", inner_name = "ttc-pipe-down", position = position,
        force = "player", raise_built = true})
    end
    local function plans_at(position)
      return S.count_entities_filtered({ghost_name = "ttc-pipe-down-outlet-plan", position = position})
    end
    local open_spot, rock_spot, dropped_spot = {x = 243.5, y = 71.5}, {x = 243.5, y = 80.5}, {x = 247.5, y = 71.5}
    local planned = top_ghost(open_spot)
    local refused = top_ghost(rock_spot)
    check("an underground's ghost shows its other end planned below", planned.valid and plans_at(open_spot) == 1)
    check("an underground's ghost is refused where the floor below is blocked", not (refused and refused.valid)
      and plans_at(rock_spot) == 0)
    local _, built = planned.revive({raise_revive = true})
    check("built, its plan makes way for the real other end", built and built.valid and plans_at(open_spot) == 0
      and S.count_entities_filtered({name = "ttc-pipe-down-outlet", position = open_spot}) == 1)
    top_ghost(dropped_spot).destroy()
    local stray_plan = S.create_entity({name = "entity-ghost", inner_name = "ttc-pipe-down-outlet-plan",
      position = {245.5, 71.5}, force = "player", raise_built = true})
    check("a planned end can't be placed on its own", not (stray_plan and stray_plan.valid))
    dropped_plan_spot = dropped_spot
    -- Rotators. One on a 5x3 platform with a furnace, a belt carrying wood,
    -- an inserter and a builder, turned clockwise from its button.
    tunnel.open_area(S, {x = 264, y = 44}, {x = 276, y = 56}, "stone-path")
    local function floor_tiles(x0, y0, x1, y1)
      local tiles = {}
      for x = x0, x1 do
        for y = y0, y1 do
          tiles[#tiles + 1] = {name = "ttc-mobile-floor", position = {x, y}}
        end
      end
      S.set_tiles(tiles)
    end
    floor_tiles(268, 49, 272, 51)
    turner = S.create_entity({name = "ttc-rotator", position = {270.5, 50.5}, force = "player", raise_built = true})
    S.create_entity({name = "stone-furnace", position = {272, 50}, force = "player"})
    S.create_entity({name = "transport-belt", position = {268.5, 50.5}, direction = east, force = "player"})
      .get_transport_line(1).insert_at_back({name = "wood", count = 1})
    S.create_entity({name = "burner-inserter", position = {269.5, 49.5}, direction = defines.direction.north,
      force = "player"})
    turned_builder_inserter = S.create_entity({name = "ttc-builder-inserter", position = {271.5, 51.5},
      direction = defines.direction.west, force = "player", raise_built = true})
    remote.call("mobile-platforms", "set_builder_options", turned_builder_inserter.unit_number, {rotation = 1})
    remote.call("mobile-platforms", "rotate_platform", turner.unit_number, "clockwise")
    -- One whose turn would hit rock: a 3x1 platform in a corridor one tile tall.
    tunnel.open_area(S, {x = 288, y = 50}, {x = 292, y = 50}, "stone-path")
    floor_tiles(289, 50, 291, 50)
    stuck_turner = S.create_entity({name = "ttc-rotator", position = {290.5, 50.5}, force = "player",
      raise_built = true})
    stuck_chest = S.create_entity({name = "iron-chest", position = {291.5, 50.5}, force = "player"})
    remote.call("mobile-platforms", "rotate_platform", stuck_turner.unit_number, "clockwise")
    -- One off mobile floor.
    lost_turner = S.create_entity({name = "ttc-rotator", position = {266.5, 45.5}, force = "player",
      raise_built = true})
    remote.call("mobile-platforms", "rotate_platform", lost_turner.unit_number, "anticlockwise")
    -- One on a 3x3 platform, wired to a clockwise arrow signal.
    tunnel.open_area(S, {x = 298, y = 48}, {x = 304, y = 54}, "stone-path")
    floor_tiles(300, 50, 302, 52)
    signal_turner = S.create_entity({name = "ttc-rotator", position = {301.5, 51.5}, force = "player",
      raise_built = true})
    local arrows = S.create_entity({name = "constant-combinator", position = {298.5, 51.5}, force = "player"})
    arrows.get_control_behavior().get_section(1).set_slot(1, {value = {type = "virtual",
      name = "signal-clockwise-circle-arrow", quality = "normal"}, min = 1})
    arrows.get_wire_connector(defines.wire_connector_id.circuit_red, true)
      .connect_to(signal_turner.get_wire_connector(defines.wire_connector_id.circuit_red, true), false)
    signal_turns = remote.call("mobile-platforms", "rotator_turns", signal_turner.unit_number)
    -- One that gets a single tick's pulse (at 10501), once it's charged.
    tunnel.open_area(S, {x = 316, y = 48}, {x = 322, y = 54}, "stone-path")
    floor_tiles(318, 50, 320, 52)
    pulse_turner = S.create_entity({name = "ttc-rotator", position = {319.5, 51.5}, force = "player",
      raise_built = true})
    pulse_marker = S.create_entity({name = "iron-chest", position = {320.5, 51.5}, force = "player"})
    pulser = S.create_entity({name = "constant-combinator", position = {316.5, 51.5}, force = "player"})
    pulser.get_control_behavior().get_section(1).set_slot(1, {value = {type = "virtual",
      name = "signal-clockwise-circle-arrow", quality = "normal"}, min = 1})
    pulser.get_control_behavior().enabled = false
    pulser.get_wire_connector(defines.wire_connector_id.circuit_red, true)
      .connect_to(pulse_turner.get_wire_connector(defines.wire_connector_id.circuit_red, true), false)
    -- One with someone standing on its platform.
    tunnel.open_area(S, {x = 308, y = 48}, {x = 314, y = 54}, "stone-path")
    floor_tiles(310, 50, 312, 52)
    crowded_turner = S.create_entity({name = "ttc-rotator", position = {311.5, 51.5}, force = "player",
      raise_built = true})
    crowded_marker = S.create_entity({name = "iron-chest", position = {312.5, 51.5}, force = "player"})
    bystander = S.create_entity({name = "character", position = {310.5, 50.5}, force = "player"})
    remote.call("mobile-platforms", "rotate_platform", crowded_turner.unit_number, "clockwise")
    -- A bore left without drill heads.
    tunnel.open_area(S, {x = 200, y = 56}, {x = 202, y = 57}, "stone-path")
    headless_bore = S.create_entity({name = "ttc-mk1-bore", position = {202, 57}, direction = east, force = "player",
      raise_built = true})
    -- Started at 10101: an electric bore hits twice a second with clay heads,
    -- so ~10 hits in 5 s anywhere else; a quarter on floor 4, while the head
    -- wears at the usual pace (a head's life is 12.5 s).
    local status = soft_bore and soft_bore.valid and soft_bore.custom_status
    local warned = status and status.label[1] == "ttc-status.head-too-soft"
    local label = warned and status.label[2]
    local soft_hits = label and tonumber(label[2])
    check("a clay head on floor 4 hits a quarter as fast, wearing as fast", soft_hits and soft_hits >= 1
      and soft_hits <= 4 and soft_bore.crafting_progress > 0.25, {status, soft_bore and soft_bore.crafting_progress})
    check("a bore warns that clay is too soft for floor 4", warned
      and status.diode == defines.entity_status_diode.yellow, status)
  elseif tick == 10441 or tick == 10481 then
    local blinking
    for _, object in pairs(rendering.get_all_objects("to-the-core")) do
      if object.valid and object.type == "sprite" and object.sprite == "ttc-no-drill-head"
        and object.target and object.target.entity == headless_bore then
        blinking = object
      end
    end
    if tick == 10441 then
      check("a bore out of drill heads blinks a drill head, like the out-of-fuel icon",
        blinking and blinking.blink_interval > 0)
      check("a bore with no head shows no drop rates", #headless_bore.get_tooltip_fields() == 0,
        headless_bore.get_tooltip_fields())
      headless_bore.insert({name = "ttc-clay-drill-head", count = 1})
    else
      check("the blinking stops once it has a head", blinking == nil)
    end
  elseif tick == 10161 then
    local label = fluid_drill and fluid_drill.valid and fluid_drill.custom_status and fluid_drill.custom_status.label
    check("a core drill without its shaft's fluid stops and says what it needs", label
      and label[1] == "ttc-status.needs-fluid" and label[2] == "[fluid=ttc-coolant]", serpent.line(label))
    if fluid_drill and fluid_drill.valid then
      fluid_drill.set_fluid(1, {name = "ttc-coolant", amount = 1000})
    end
  elseif tick == 10251 then
    local label = fluid_drill and fluid_drill.valid and fluid_drill.custom_status and fluid_drill.custom_status.label
    local left = fluid_drill and fluid_drill.valid and fluid_drill.get_fluid(1)
    -- 0.2 a hit, 180 hits a second with reinforced heads: ~36 a second.
    -- (Nothing empties its output here, so it soon fills.)
    check("with coolant piped in, it digs and draws 0.2 a hit", label and label[1] ~= "ttc-status.needs-fluid"
      and left and left.amount <= 1000 - 0.2 * 100,
      {serpent.line(label), left and left.amount})
    -- Wired up, it reads its inputs, outputs and hits (runtime/shaft.lua).
    if fluid_drill and fluid_drill.valid then
      drill_reader = fluid_drill.surface.create_entity({name = "constant-combinator", position = {20.5, -49.5},
        force = "player"})
      drill_reader.get_wire_connector(defines.wire_connector_id.circuit_red, true).connect_to(
        fluid_drill.get_wire_connector(defines.wire_connector_id.circuit_red, true), false, defines.wire_origin.player)
      remote.call("to-the-core", "set_core_drill_options", fluid_drill.unit_number,
        {read_inputs = true, read_outputs = true, read_hits_done = true, read_hits_left = true})
    end
  elseif tick == 10341 or tick == 10343 then
    local function read(type, name)
      return fluid_drill and fluid_drill.valid
        and fluid_drill.get_signal({type = type, name = name}, defines.wire_connector_id.circuit_red) or 0
    end
    local seen = {heads = read("item", "ttc-reinforced-drill-head"), coal = read("item", "coal"),
      stone = read("item", "ttc-hardened-stone"), done = read("virtual", "signal-D"), left = read("virtual", "signal-H")}
    if tick == 10341 then
      check("a wired core drill reads its heads and fuel, its drops, hits dug and hits remaining", seen.heads > 0
        and seen.coal > 0 and seen.stone > 0 and seen.done > 0 and seen.done + seen.left == hole_drill_config.shaft_hits(layer_configs[5]), seen)
      remote.call("to-the-core", "set_core_drill_options", fluid_drill.unit_number, {read_outputs = false,
        read_hits_done = false})
    else
      check("turned off, a core drill's readings leave the wire", seen.stone == 0 and seen.done == 0
        and seen.heads > 0 and seen.left > 0, seen)
      -- With some readings on and some off: through blueprints and
      -- copy-paste like the others' (from 10001).
      tunnel.open_area(fluid_drill.surface, {x = 32, y = -50}, {x = 40, y = -42}, "dry-dirt")
      check_settings("to-the-core", fluid_drill, {36.5, -45.5})
      check("every building's settings go through blueprints and copy-paste onto ghosts", #settings_checked == 4
        and #settings_found == 0, {settings_checked, settings_found})
    end
    if tick == 10341 then
      -- The Mk3's face, while it's still digging (3 tiles at 5 hits a second).
      wide_label = wide_bore and wide_bore.valid and wide_bore.custom_status and wide_bore.custom_status.label
    end
  elseif tick == 10351 then
    regrown_label = regrown_bore.custom_status and regrown_bore.custom_status.label
    check("a bore digs past a tile of its face", regrown_label and regrown_label[1]:find("digging", 1, true)
      and (tonumber(regrown_label[2]) or 0) * 2 > (tonumber(regrown_label[3]) or 0) and (tonumber(regrown_label[2]) or 0) < (tonumber(regrown_label[3]) or 0), regrown_label)
    regrown_bore.destroy({raise_destroy = true})
    regrown_bore = S.create_entity({name = "ttc-mk1-bore", position = {regrown_x + 2, 53}, direction = east,
      force = "player", raise_built = true})
    regrown_bore.insert({name = "ttc-iron-drill-head", count = 1})
    regrown_bore.insert({name = "coal", count = 5})
  elseif tick == 10391 then
    local after = regrown_bore.valid and regrown_bore.custom_status and regrown_bore.custom_status.label
    check("a bore put back counts the face's whole wall", regrown_label and after and after[1] == regrown_label[1]
      and after[3] == regrown_label[3] and tonumber(after[2]) >= tonumber(regrown_label[2]),
      {regrown_label, after})
  elseif tick == 11102 then
    local belt = S.find_entity("transport-belt", {172.5, 44.5})
    check("a builder inserter builds at the set rotation", belt and belt.direction == east, belt and belt.direction)
    check("a builder reaches wide buildings to the set side", S.find_entity("stone-furnace", {173, 48}) ~= nil)
    local built_pole = S.find_entity("small-electric-pole", {172.5, 51.5})
    check("a built pole takes on its neighbour's wires, and only those", built_pole
      and built_pole.get_wire_connector(defines.wire_connector_id.circuit_red, true)
        .is_connected_to(built_pole_source.get_wire_connector(defines.wire_connector_id.circuit_red, true))
      and built_pole.get_wire_connector(defines.wire_connector_id.circuit_green, true).connection_count == 0)
    check("a builder leaves alone what doesn't fit",
      refused_chest.get_inventory(defines.inventory.chest).get_item_count("stone-furnace") == 1)
    local waiting = stocker and stocker.valid and stocker.custom_status and stocker.custom_status.label
    check("a bore digs its face out, then waits for a pusher", waiting
      and waiting[1] == "ttc-status.waiting-push" and stocker.position.x == stocker_x + 1
      and not tunnel.is_void(S, {x = stocker_x + 2.5, y = 44.5}) and not tunnel.is_void(S, {x = stocker_x + 2.5, y = 45.5}),
      waiting)
    stocker_wear = stocker.crafting_progress
    check("a bore that's done has no hits left", stocker.get_signal({type = "virtual", name = "signal-H"},
      defines.wire_connector_id.circuit_red) == 0)
    -- Platforms.
    check("a platform moves with everything on it", platform_pusher.position.x == 152.5 and platform_chest.position.x == 154.5
      and platform_inserter.position.x == 154.5 and platform_chest.get_inventory(defines.inventory.chest).get_item_count("wood") == 10,
      {platform_pusher.position, platform_chest.position})
    local moved_belts = S.find_entities_filtered({name = "transport-belt", area = {{150, 60}, {156, 62}}})
    check("belts on a platform keep their items, on their lane", #moved_belts == 1 and moved_belts[1].position.x == 153.5
      and moved_belts[1].get_transport_line(1).get_item_count("stone") == 1, #moved_belts)
    local ghost_names = {}
    for _, ghost in pairs(S.find_entities_filtered({name = "entity-ghost", area = {{149, 60}, {156, 62}}})) do
      ghost_names[#ghost_names + 1] = ghost.ghost_name .. " " .. ghost.position.x
    end
    table.sort(ghost_names)
    check("ghosts ride along on a platform", #ghost_names == 2 and ghost_names[1] == "iron-chest 155.5"
      and ghost_names[2] == "transport-belt 155.5", ghost_names)
    check("belts on a platform keep their wires", #moved_belts == 1
      and moved_belts[1].get_wire_connector(defines.wire_connector_id.circuit_red, true)
        .is_connected_to(belt_wire_source.get_wire_connector(defines.wire_connector_id.circuit_red, true)))
    check("a platform's tiles move, leaving what they covered",
      S.get_tile(155, 60).name == "ttc-mobile-floor" and S.get_tile(151, 60).name == "dirt-7", S.get_tile(151, 60).name)
    check("a platform stops at rock, all of it", platform_pusher.custom_status
      and platform_pusher.custom_status.label[1] == "mobile-platforms-status.push-floor-rock")
    local stuck_label = stuck_pusher.custom_status and stuck_pusher.custom_status.label
    check("a building sticking out past the tiles blocks the platform, and is named", stuck_pusher.position.x == 150.5
      and S.get_tile(150, 64).name == "ttc-mobile-floor" and stuck_label and stuck_label[1] == "mobile-platforms-status.push-partly-on"
      and stuck_label[2] and stuck_label[2][1] == "entity-name.stone-furnace", stuck_label)
    check("two bores on a platform wait for each other", paired_pusher.position.x == 149.5
      and paired_digging.position.x == 151 and paired_idle.position.x == 151, paired_pusher.position)
  elseif tick == 11402 then
    local rode = S.find_entities_filtered({name = "ttc-bore-unloader", position = flip_bore.position, radius = 2})
    check("a bore unloader on the bore's platform comes along, still unloading it", flip_bore.position.x > 153
      and #rode == 1 and rode[1].position.x == flip_bore.position.x - 1.5 and rode[1].loader_type == "output"
      and rode[1].loader_container == flip_bore and not rode[1].disabled_by_script,
      {flip_bore.position, #rode, rode[1] and rode[1].position, rode[1] and rode[1].disabled_by_script})
    check("a bore starts again once it may mine walls", wall_shy.custom_status
      and wall_shy.custom_status.label[1] ~= "ttc-status.wall-ahead", wall_shy.custom_status)
    check("a waiting bore burns no head", stocker.crafting_progress == stocker_wear, stocker.crafting_progress)
  elseif tick == 11101 then
    local stopped = V and V.valid and V.custom_status and V.custom_status.label
    check("a bore set not to mine veins stops at one", stopped and stopped[1] == "ttc-status.vein-ahead", stopped)
    local picky_status = picky and picky.custom_status and picky.custom_status.label
    local picky_hits = picky and picky.valid
      and picky.get_signal({type = "virtual", name = "signal-H"}, defines.wire_connector_id.circuit_red)
    check("a bore not mining veins counts no hits for the vein it won't dig", picky_hits == 0, picky_hits)
    check("a bore not mining veins digs the plain rock beside one, and stops", picky_status
      and picky_status[1] == "ttc-status.vein-ahead" and tunnel.is_void(S, picky_tile)
      and not tunnel.is_void(S, {x = picky_tile.x, y = picky_tile.y + 1}), picky_status)
    local shy_status = wall_shy.custom_status and wall_shy.custom_status.label
    check("a bore set not to mine walls leaves them alone", shy_status and shy_status[1] == "ttc-status.wall-ahead"
      and tunnel.is_void(S, {x = shy_x + 1.5, y = 88.5}) and tunnel.is_void(S, {x = shy_x + 1.5, y = 89.5}), shy_status)
    remote.call("to-the-core", "set_bore_options", wall_shy.unit_number, {mine_walls = true})
  elseif tick == 11001 then
    -- From here on the vein bore stops at the vein it's in.
    if V and V.valid then
      remote.call("to-the-core", "set_bore_options", V.unit_number, {mine_veins = false})
    end
    -- Hits alternate between the vein (stone) and the plain rock beside it
    -- (floor 1's wall drops: any of them, as each is a matter of chance), so
    -- the drops mix.
    local wall_drops = 0
    for _, drop in ipairs(layer_configs[1].drops) do
      wall_drops = wall_drops + (drop.name ~= "stone" and vein_drops[drop.name] or 0)
    end
    check("each tile yields its own drops", (vein_drops.stone or 0) > 0 and wall_drops > 0,
      vein_drops)
    -- Same face, same heads, same time: ten times the vein's stone, at the
    -- least five.
    check("mining productivity adds to a vein's drops", (vein_drops.stone or 0) > 0
      and (rich_drops.stone or 0) >= 5 * vein_drops.stone, {vein_drops.stone, rich_drops.stone})
    local manhole_holes, stray_holes = 0, 0
    for _, offset in ipairs({{-1, -1}, {0, -1}, {-1, 0}, {0, 0}}) do
      if game.surfaces.nauvis.get_tile(71 + offset[1], 45 + offset[2]).name == "ttc-hole" then
        manhole_holes = manhole_holes + 1
      end
      if game.surfaces.nauvis.get_tile(81 + offset[1], 45 + offset[2]).name == "ttc-hole" then
        stray_holes = stray_holes + 1
      end
    end
    local left = game.surfaces.nauvis.count_entities_filtered({name = "ttc-manhole"})
    check("an old save's manholes become 2x2 holes (none over rock)", manhole_holes == 4 and stray_holes == 0
      and left == 0, {manhole_holes, stray_holes, left})
    check("a pusher with nothing in front moves by itself, up to the rock", lone_pusher.position.x == 60.5
      and lone_pusher.custom_status and lone_pusher.custom_status.label[1] == "mobile-platforms-status.push-floor-rock", lone_pusher.position)
    check("a pusher pushes the bore until the rock", T and T.position.x == 63, T and T.position)
    local remaining = T and T.get_signal({type = "virtual", name = "signal-H"}, defines.wire_connector_id.circuit_red)
    -- 10 hits a tile on floor 1, 40 times that if the map put a vein there.
    check("the bore outputs the hits remaining", remaining and remaining > 0 and remaining <= 800, remaining)
    check("a pusher pulses for one tick per real push, none when blocked", pulses == 2, pulses)
    local plain = vein_tile and {x = vein_tile.x, y = vein_tile.y + 1}
    check("plain rock beside a vein breaks first", plain and not tunnel.is_void(S, plain)
      and tunnel.is_void(S, vein_tile), V and V.custom_status and V.custom_status.label)
    local label = V and V.custom_status and V.custom_status.label
    local crush_label = crusher and crusher.valid and crusher.custom_status and crusher.custom_status.label
    -- Both had the same time on a vein behind 10 hits of plain rock.
    local v_label = V and V.valid and V.custom_status and V.custom_status.label
    local crushed = crush_label and crush_label[1] == "ttc-status.digging-vein" and tonumber(crush_label[2])
    local plain_hit = v_label and v_label[1] == "ttc-status.digging-vein" and tonumber(v_label[2])
    check("a bore crushing veins gets through one ten times as fast", crush_tile and plain_hit
      and ((crushed and crushed - 10 >= 5 * (plain_hit - 10)) or not tunnel.is_void(S, crush_tile)),
      serpent.line({crush_label, v_label}))
    check("the bore keeps at the vein", V and V.position.x == vein_tile.x - 1
      and label and label[1] == "ttc-status.digging-vein" and tonumber(label[2]) > 10 and label[3] == "410",
      serpent.line(label))
    check("a belt from below brings items up on their lane", lift and lift.valid
      and lift.get_transport_line(2).get_item_count("stone") == 1 and lift.get_transport_line(1).get_item_count() == 0,
      lift and lift.valid and lift.get_transport_line(2).get_contents())
    local water = lift_pump and lift_pump.valid and lift_pump.get_fluid(1)
    check("a floor pipe brings fluid up from below too", water and water.name == "water"
      and math.abs(water.amount - 50) < 1, water)
    check("a burner bore is too hot on floor 5", hot_mk1.custom_status
      and hot_mk1.custom_status.label[1] == "ttc-status.too-hot", serpent.line(hot_mk1.custom_status))
    check("a large bore on floor 5 waits for coolant", dry_mk3.custom_status
      and dry_mk3.custom_status.label[1] == "ttc-status.needs-coolant", serpent.line(dry_mk3.custom_status))
    check("an electric bore on floor 5 waits for coolant", hot_mk2.custom_status
      and hot_mk2.custom_status.label[1] == "ttc-status.needs-coolant", serpent.line(hot_mk2.custom_status))
    local mk2_ratio = cooled_mk2.crafting_progress / hot_mk3.crafting_progress
    check("an electric bore with coolant digs on floor 5, at its speed", mk2_ratio > 0.35 and mk2_ratio < 0.45,
      {cooled_mk2.crafting_progress, hot_mk3.crafting_progress})
    local mk2_rate = cooled_mk2_used and cooled_mk2_used.ticks > 0 and cooled_mk2_used.amount / cooled_mk2_used.ticks * 60
    check("an electric bore on floor 5 uses 40 coolant a second", mk2_rate and mk2_rate > 36 and mk2_rate < 44,
      cooled_mk2_used)
    check("a Mk3 digs on floor 5", hot_mk3.crafting_progress > 0, hot_mk3.crafting_progress)
    local ratio = mud_mk3.crafting_progress / hot_mk3.crafting_progress
    check("a Mk3 on drilling mud digs at 25% speed on floor 5", ratio > 0.2 and ratio < 0.3,
      {mud_mk3.crafting_progress, hot_mk3.crafting_progress})
    local mud_label = mud_mk3.custom_status and mud_mk3.custom_status.label
    check("a Mk3 on drilling mud shows its wall progress, not a speed notice",
      mud_label and mud_label[1]:find("^ttc%-status%.digging") ~= nil, serpent.line(mud_label))
    local hatchlings = game.surfaces["ttc-floor-4"].find_entities_filtered({name = "small-biter", force = "enemy",
      position = {4.5, -45.5}, radius = 30})
    -- It goes for the chest it hatched in.
    check("a biter egg hatches into a hostile biter that goes on the attack", #hatchlings == 1
      and (not egg_chest.valid or (egg_chest.get_item_count("ttc-biter-egg") == 0
        and egg_chest.health < egg_chest.max_health)),
      {#hatchlings, egg_chest.valid and egg_chest.health})
  elseif tick == 10421 then
    check("a removed ghost's plan goes too",
      S.count_entities_filtered({ghost_name = "ttc-pipe-down-outlet-plan", position = dropped_plan_spot}) == 0)
  elseif tick == 10531 then
    -- Turned clockwise about (270.5, 50.5): (dx, dy) becomes (-dy, dx).
    local furnace = S.find_entity("stone-furnace", {271, 52})
    local belt = S.find_entity("transport-belt", {270.5, 48.5})
    local inserter = S.find_entity("burner-inserter", {271.5, 49.5})
    local builder_state = turned_builder_inserter.valid
      and remote.call("mobile-platforms", "get_settings", turned_builder_inserter)
    check("a rotator turns the platform and what's on it", furnace ~= nil and belt ~= nil and inserter ~= nil
      and S.get_tile(270, 48).name == "ttc-mobile-floor" and S.get_tile(268, 50).name ~= "ttc-mobile-floor",
      {furnace ~= nil, belt ~= nil, inserter ~= nil, turner.custom_status})
    check("turned things face the turned way, belts keep their items",
      belt and belt.direction == defines.direction.south and belt.get_transport_line(1).get_item_count("wood") == 1
      and inserter and inserter.direction == east
      and turned_builder_inserter.valid and turned_builder_inserter.position.x == 269.5
      and turned_builder_inserter.direction == defines.direction.north,
      {belt and belt.direction, inserter and inserter.direction, turned_builder_inserter.position})
    check("a turned builder builds turned the same way", builder_state and builder_state.rotation == 2, builder_state)
    local stuck_label = stuck_turner.custom_status and stuck_turner.custom_status.label
    check("a rotator won't turn onto rock, and says so", stuck_chest.valid and stuck_chest.position.x == 291.5
      and stuck_label and stuck_label[1] == "mobile-platforms-status.push-floor-rock", stuck_label)
    local crowded_label = crowded_turner.custom_status and crowded_turner.custom_status.label
    check("a rotator won't turn with someone on its platform, and says so", crowded_marker.position.x == 312.5
      and crowded_label and crowded_label[1] == "mobile-platforms-status.push-player-in-way", crowded_label)
    bystander.destroy()
    local lost_label = lost_turner.custom_status and lost_turner.custom_status.label
    check("a rotator off mobile floor does nothing, and says so",
      lost_label and lost_label[1] == "mobile-platforms-status.rotate-off-platform", lost_label)
  elseif tick == 10501 then
    check("a charged rotator waits with a full bar", pulse_turner.crafting_progress >= 0.99
      and pulse_turner.status ~= defines.entity_status.working, {pulse_turner.crafting_progress, pulse_turner.status})
    pulser.get_control_behavior().enabled = true
  elseif tick == 10502 then
    pulser.get_control_behavior().enabled = false
  elseif tick == 10541 then
    local pulse_label = pulse_turner.custom_status and pulse_turner.custom_status.label
    check("a single tick's signal turns a charged rotator, once", pulse_marker.valid
      and pulse_marker.position.x == 319.5 and pulse_marker.position.y == 52.5
      and remote.call("mobile-platforms", "rotator_turns", pulse_turner.unit_number) == 1,
      {pulse_marker.position, pulse_label})
  elseif tick == 10571 then
    -- 170 ticks since it was wired: two or three turns, never more than one
    -- a second.
    local turns = remote.call("mobile-platforms", "rotator_turns", signal_turner.unit_number) - signal_turns
    check("a rotator turns once a second while it gets an arrow signal", turns >= 2 and turns <= 3, turns)
    check("once they step off, it turns", crowded_marker.valid and crowded_marker.position.x == 311.5
      and crowded_marker.position.y == 52.5, crowded_marker.position)
  elseif tick == 10761 then
    check("mobile floor beside a core drill's landing moves", landing_pusher.position.y > 67.5,
      {landing_pusher.position, landing_pusher.custom_status})
    local chest_label = chest_pusher.custom_status and chest_pusher.custom_status.label
    check("a platform names what blocks its floor", chest_label and chest_label[1] == "mobile-platforms-status.push-floor-blocked"
      and chest_label[2] and chest_label[2][1] == "entity-name.iron-chest", chest_label)
  elseif tick == 10561 then
    local label = V and V.custom_status and V.custom_status.label
    local hardness = {}
    for _, vein in ipairs(layer_configs[1].veins) do
      hardness[vein.name] = vein.hardness
    end
    local face = 0
    for y = 44, 46 do
      local vein = remote.call("to-the-core", "vein_at", S.index, {x = 122.5, y = y + 0.5})
      face = face + layer_configs[1].hits_per_tile * (vein and hardness[vein] or 1)
    end
    local wide = wide_label
    check("a Mk3's tiles take as many hits as anyone's", wide and tonumber(wide[3]) == face, {wide, face})
    -- 3x3, so it turns in place.
    local turned = wide_bore and wide_bore.valid and wide_bore.rotate()
    check("a Mk3 can turn", turned and wide_bore.direction == defines.direction.south, wide_bore and wide_bore.direction)
    local half = half_bore and half_bore.valid and half_bore.custom_status and half_bore.custom_status.label
    -- The solid half may be vein rock, depending on the map.
    local half_vein = remote.call("to-the-core", "vein_at", S.index, {x = 90.5, y = 45.5})
    local expected = layer_configs[1].hits_per_tile * (half_vein and hardness[half_vein] or 1)
    check("a half-open face takes half the hits", half and tonumber(half[3]) == expected, {half, expected})
    -- Half the face is stone vein (40 times 10), half plain rock.
    check("a vein takes 40 times the hits", label and label[1] == "ttc-status.digging-vein" and label[3] == "410",
      serpent.line(label))

  elseif tick > 9940 and tick < 21000 and tick % 60 == 0 then
    -- Each hit brings up a stone or two: keep the output clear.
    -- Dig on to floor 2 (2 000 hits) with reinforced heads: 300 hits each
    -- at 180 hits a second, 11 s in all. The head slot takes another kind of
    -- head only once the current kind is used up.
    if M.valid and not reinforced and M.get_inventory(defines.inventory.crafter_input).is_empty()
      and not M.is_crafting() then
      reinforced = M.insert({name = "ttc-reinforced-drill-head", count = 11}) == 11
    end
    if M.valid then
      M.get_output_inventory().clear()
    end
  elseif tick == 21000 then
    local floor_2 = game.surfaces["ttc-floor-2"]
    check("core drill reaches floor 2", floor_2 ~= nil and floor_2.find_entity("ttc-core-drill", drill_position) ~= nil)
    -- The floors let biters be (and attack): eggs hatch there. An egg about
    -- to hatch in a chest and one in a pocket, on floor 2's landing.
    check("the floors allow enemies: no no-enemies mode, no peaceful mode", floor_2 ~= nil
      and not floor_2.no_enemies_mode and not floor_2.peaceful_mode,
      floor_2 and {floor_2.no_enemies_mode, floor_2.peaceful_mode})
    if floor_2 then
      local function about_to_hatch(inventory)
        for i = 1, #inventory do
          if inventory[i].valid_for_read and inventory[i].name == "ttc-biter-egg" then
            inventory[i].spoil_percent = 0.99
          end
        end
      end
      chest_egg_spot = floor_2.find_non_colliding_position("wooden-chest", {drill_position.x + 4, drill_position.y}, 6, 1)
      local hatchery = chest_egg_spot and floor_2.create_entity({name = "wooden-chest", position = chest_egg_spot,
        force = "player"})
      if hatchery then
        hatchery.insert({name = "ttc-biter-egg", count = 1})
        about_to_hatch(hatchery.get_inventory(defines.inventory.chest))
      end
      pocket_egg_spot = floor_2.find_non_colliding_position("character", {drill_position.x - 4, drill_position.y}, 6, 1)
      local carrier = pocket_egg_spot and floor_2.create_entity({name = "character", position = pocket_egg_spot,
        force = "player"})
      if carrier then
        carrier.insert({name = "ttc-biter-egg", count = 1})
        about_to_hatch(carrier.get_inventory(defines.inventory.character_main))
      end
    end
    -- The landing (5 across, up to 5 out along its stairs) opens with plain
    -- wall all round; veins may start a tile further out.
    local shown, ring_veins, beyond = 0, 0, 0
    for _, found in pairs(floor_2.find_entities_filtered({area = {{drill_position.x - 7, drill_position.y - 7},
      {drill_position.x + 7, drill_position.y + 7}}})) do
      if found.name:find("^ttc%-vein%-") then
        shown = shown + 1
      end
    end
    for dx = -7, 7 do
      for dy = -7, 7 do
        local position = {x = drill_position.x + dx, y = drill_position.y + dy}
        local far = math.max(math.abs(dx), math.abs(dy))
        local vein = remote.call("to-the-core", "vein_at", floor_2.index, position)
        if vein and far <= 6 and not tunnel.is_open(floor_2, position) then
          local touches = false
          for ox = -1, 1 do
            for oy = -1, 1 do
              touches = touches or tunnel.is_open(floor_2, {x = position.x + ox, y = position.y + oy})
            end
          end
          ring_veins = ring_veins + (touches and 1 or 0)
        elseif vein then
          beyond = beyond + 1
        end
      end
    end
    check("a new floor's landing opens with no vein showing", shown == 0 and ring_veins == 0,
      {shown = shown, ring_veins = ring_veins, veins_further_out = beyond})
    check("reaching floor 2 researches its technology",
      game.forces.player.technologies["ttc-reach-floor-2"].researched)
    local hot = game.surfaces["ttc-floor-5"]
    local uranium = hot and game.forces.player.get_item_production_statistics(hot).get_input_count("uranium-ore") or 0
    local player_force = game.forces.player
    check("counted goals wait to be chosen, whatever's been made", uranium > 0
      and not player_force.technologies["ttc-firearms"].researched
      and not player_force.technologies["ttc-water-pipes"].researched, uranium)
    check("one thing to happen stays a trigger technology; counts are milestones to choose",
      prototypes.technology["ttc-first-iron"].research_trigger ~= nil
      and prototypes.technology["ttc-iron-discovery"].research_trigger ~= nil
      and prototypes.technology["automation"].research_trigger ~= nil
      and prototypes.technology["ttc-firearms"].research_trigger == nil
      and prototypes.technology["ttc-firearms"].research_unit_ingredients[1].name == "ttc-milestone"
      and prototypes.technology["ttc-ore-grinding"].research_trigger == nil
      and prototypes.technology["physical-projectile-damage-1"].research_trigger == nil)
    -- First of a kind and discoveries, met: done without being chosen.
    check("first-of-a-kind goals and discoveries finish by themselves once met",
      player_force.technologies["ttc-first-iron"].researched
      and player_force.technologies["ttc-iron-discovery"].researched
      and player_force.recipes["transport-belt"].enabled and player_force.recipes["burner-inserter"].enabled
      and player_force.recipes["ttc-sort-iron-rich-rock"].enabled
      and not player_force.recipes["burner-mining-drill"].enabled)
    check("floor 3 technologies still wait", not game.forces.player.technologies["radar"].researched)

    -- Floor 1 now has shaft 1's landing (stairs north/south, up to the
    -- surface) and shaft 2's pit (stairs east/west, down to floor 2) on the
    -- same spot; both must keep working.
    local floor_1_flights, floor_1_problems = stairs_problems(S, drill_position, 4)
    check("floor 1's stairs up and its pit's stairs down both work", floor_1_flights == 4 and #floor_1_problems == 0,
      {floor_1_flights, floor_1_problems})
    local floor_rails = S.count_entities_filtered({name = {"ttc-stairs-rail-h", "ttc-stairs-rail-v"}, position = drill_position, radius = 3})
    check("a floor's pit is railed all round: no falling from the stairs up", floor_rails == 12, floor_rails)
    local floor_holes, floor_stairwell = 0, 0
    for dx = -2, 2 do
      for dy = -2, 2 do
        local name = S.get_tile(drill_position.x + dx, drill_position.y + dy).name
        floor_holes = floor_holes + (name == "ttc-hole" and 1 or 0)
        floor_stairwell = floor_stairwell + (name == "ttc-stairwell" and 1 or 0)
      end
    end
    check("a floor's pit is a 3x3 hole, stairs up and down over stairwell all round it", floor_holes == 9
      and floor_stairwell == 12, {floor_holes, floor_stairwell})
    -- Saves' shafts get their stairs on the pit's edge: run on shafts that
    -- have them already, nothing changes.
    remote.call("to-the-core", "rerun_inner_stairs")
    local again_flights, again_problems = stairs_problems(S, drill_position, 4)
    check("moving the shafts' stairs again leaves them as they were", again_flights == 4 and #again_problems == 0
      and S.count_entities_filtered({name = "ttc-stairs", position = drill_position, radius = 3}) == 2
      and S.count_entities_filtered({name = {"ttc-stairs-rail-h", "ttc-stairs-rail-v"}, position = drill_position, radius = 3}) == 12
      and S.count_entities_filtered({name = "ttc-stairs-art", position = drill_position, radius = 4}) == 2,
      again_problems)
  elseif tick == 21002 then
    -- Milestone research (runtime/progression.lua).
    local force = game.forces.player
    -- A counted goal (20 iron plates): what was made before doesn't count.
    force.research_queue = {"ttc-firearms"}
  elseif tick == 21004 then
    local force = game.forces.player
    check("a counted goal starts from nothing", not force.technologies["ttc-firearms"].researched
      and remote.call("to-the-core", "milestone_progress", force.index, "ttc-firearms") == 0,
      remote.call("to-the-core", "milestone_progress", force.index, "ttc-firearms"))
    force.get_item_production_statistics(game.surfaces.nauvis).on_flow("iron-plate", 10)
  elseif tick == 21070 then
    local force = game.forces.player
    check("it counts what's made while it's chosen, and its bar shows it",
      remote.call("to-the-core", "milestone_progress", force.index, "ttc-firearms") == 10
      and math.abs(force.research_progress - 0.5) < 0.01, {force.research_progress})
    -- Over to another counted goal (50 iron plates), while more iron is
    -- made.
    force.research_queue = {"ttc-water-pipes"}
    force.get_item_production_statistics(game.surfaces.nauvis).on_flow("iron-plate", 30)
  elseif tick == 21140 then
    local force = game.forces.player
    check("the other counted goal counts what's made while it's chosen",
      remote.call("to-the-core", "milestone_progress", force.index, "ttc-water-pipes") == 30
      and not force.technologies["ttc-water-pipes"].researched,
      remote.call("to-the-core", "milestone_progress", force.index, "ttc-water-pipes"))
    force.research_queue = {"ttc-firearms"}
  elseif tick == 21142 then
    local force = game.forces.player
    check("switching away keeps what a counted goal had, and what's made meanwhile doesn't count",
      remote.call("to-the-core", "milestone_progress", force.index, "ttc-firearms") == 10
      and not force.technologies["ttc-firearms"].researched,
      remote.call("to-the-core", "milestone_progress", force.index, "ttc-firearms"))
    force.get_item_production_statistics(game.surfaces.nauvis).on_flow("iron-plate", 10)
  elseif tick == 21020 then
    -- Holes (runtime/holes.lua): on the surface over floor 1, one on floor 1
    -- under it over floor 2, and one over rock (refused); scaffolding over
    -- one; a character, a medium biter and items on the ground on the bare
    -- ones; a platform pushed at a hole; a hole under mobile floor; and the
    -- floor's pollution going down through them.
    local nauvis, floor_1, floor_2 = game.surfaces.nauvis, game.surfaces["ttc-floor-1"], game.surfaces["ttc-floor-2"]
    local ground = {}
    for x = 596, 624 do
      for y = 596, 612 do
        ground[#ground + 1] = {name = "grass-1", position = {x, y}}
      end
    end
    nauvis.set_tiles(ground)
    for _, entity in pairs(nauvis.find_entities_filtered({area = {{596, 596}, {625, 613}},
      type = {"tree", "simple-entity", "cliff", "resource", "unit", "unit-spawner", "turret"}})) do
      entity.destroy()
    end
    tunnel.open_area(floor_1, {x = 598, y = 598}, {x = 612, y = 606}, "ttc-floor-1-ground")
    tunnel.open_area(floor_2, {x = 598, y = 598}, {x = 612, y = 606}, "ttc-floor-2-ground")
    hole_test = {}
    hole_test.surface_opened = remote.call("to-the-core", "open_holes", nauvis.index,
      {{600, 600}, {601, 600}, {602, 600}, {603, 600}, {620, 600}})
    floor_1.set_tiles({{name = "ttc-mobile-floor", position = {606, 602}}, {name = "ttc-mobile-floor", position = {607, 602}},
      {name = "ttc-mobile-floor", position = {610, 604}}})
    hole_test.floor_opened = remote.call("to-the-core", "open_holes", floor_1.index, {{600, 600}, {608, 602}, {610, 604}})
    nauvis.set_tiles({{name = "ttc-scaffolding", position = {602, 600}}})
    hole_test.faller = nauvis.create_entity({name = "character", position = {600.5, 600.5}, force = "player"})
    hole_test.stander = nauvis.create_entity({name = "character", position = {602.5, 600.5}, force = "player"})
    -- The biter in the middle of a patch of holes, so it can't wander off
    -- one before it falls.
    local patch = {}
    for x = 604, 608 do
      for y = 598, 600 do
        patch[#patch + 1] = {x, y}
      end
    end
    remote.call("to-the-core", "open_holes", nauvis.index, patch)
    nauvis.create_entity({name = "medium-biter", position = {606.5, 599.5}, force = "enemy"})
    -- (A small biter, dropped at once: it's quick to walk off a hole.)
    local small = nauvis.create_entity({name = "small-biter", position = {605.5, 598.5}, force = "enemy"})
    hole_test.small_landed = remote.call("to-the-core", "fall", small)
    nauvis.create_entity({name = "item-on-ground", position = {603.5, 600.5}, stack = {name = "iron-plate", count = 5}})
    hole_test.pusher = pusher_at(floor_1, {606.5, 602.5})
    -- Stairs (runtime/stairs.lua): over three holes in a row, with their
    -- partner up below; built off the holes, refused. Someone standing on
    -- them doesn't fall.
    tunnel.open_area(floor_1, {x = 613, y = 601}, {x = 618, y = 606}, "ttc-floor-1-ground")
    remote.call("to-the-core", "open_holes", nauvis.index, {{614, 603}, {615, 603}, {616, 603}})
    hole_test.ground_below_stairs = floor_1.get_tile(615, 603).name
    local built_stairs = nauvis.create_entity({name = "ttc-stairs", position = {615.5, 603.5},
      direction = defines.direction.east, force = "player", raise_built = true})
    local partner = floor_1.find_entity("ttc-stairs-up", {615.5, 603.5})
    hole_test.stairs = built_stairs
    hole_test.on_stairs = nauvis.create_entity({name = "character", position = {615.5, 603.5}, force = "player"})
    check("the holes under stairs turn stairwell", nauvis.get_tile(614, 603).name == "ttc-stairwell"
      and nauvis.get_tile(616, 603).name == "ttc-stairwell", nauvis.get_tile(615, 603).name)
    check("the ground under their partner up turns stairwell", floor_1.get_tile(614, 603).name == "ttc-stairwell"
      and floor_1.get_tile(616, 603).name == "ttc-stairwell", {hole_test.ground_below_stairs,
        floor_1.get_tile(615, 603).name})
    check("stairs over three holes lead down, their partner up below", built_stairs and built_stairs.valid
      and built_stairs.minable_flag and partner and partner.direction == defines.direction.east
      and partner.prototype.mineable_properties.minable, {built_stairs and built_stairs.valid, partner ~= nil})
    -- Their pictures among the buildings stand at their top edge, so a
    -- player on them is drawn in front.
    local art = nauvis.find_entities_filtered({name = "ttc-stairs-art", position = {615.5, 603}, radius = 0.1})[1]
    local partner_art = floor_1.find_entities_filtered({name = "ttc-stairs-up-art", position = {615.5, 603},
      radius = 0.1})[1]
    check("stairs and their partner show among buildings from their top edge", art and partner_art
      and art.direction == defines.direction.east, {art ~= nil, partner_art ~= nil})
    local down = remote.call("to-the-core", "travel_target", nauvis.index, {x = 616.5, y = 603.5}, defines.direction.east)
    local up = remote.call("to-the-core", "travel_target", floor_1.index, {x = 614.5, y = 603.5}, defines.direction.west)
    check("built stairs lead down and back up", down and down.surface_index == floor_1.index
      and down.position.x == 615.5 and down.position.y == 603.5 and up and up.surface_index == nauvis.index,
      {down, up})
    -- Falling onto stairs down goes on to the floor they lead to: from the
    -- surface through a hole onto floor 1's stairs, down to floor 2.
    tunnel.open_area(floor_2, {x = 613, y = 601}, {x = 618, y = 606}, "ttc-floor-2-ground")
    remote.call("to-the-core", "open_holes", floor_1.index, {{614, 605}, {615, 605}, {616, 605}})
    floor_1.create_entity({name = "ttc-stairs", position = {615.5, 605.5}, direction = defines.direction.east,
      force = "player", raise_built = true})
    remote.call("to-the-core", "open_holes", nauvis.index, {{615, 605}})
    local jumper = nauvis.create_entity({name = "character", position = {615.5, 605.5}, force = "player"})
    local jumped_to = remote.call("to-the-core", "fall", jumper)
    check("falling onto stairs goes on to the floor they lead to", jumped_to == "ttc-floor-2", jumped_to)
    local wrong = nauvis.create_entity({name = "ttc-stairs", position = {615.5, 601.5},
      direction = defines.direction.east, force = "player", raise_built = true})
    local given_back = 0
    for _, item in pairs(nauvis.find_entities_filtered({type = "item-entity", position = {615.5, 601.5}, radius = 8})) do
      if item.stack.name == "ttc-stairs" then
        given_back = given_back + item.stack.count
      end
    end
    local stray_stairs = {}
    for _, surface in pairs({nauvis, floor_1}) do
      for _, item in pairs(surface.find_entities_filtered({type = "item-entity", position = {615.5, 601.5}, radius = 8})) do
        stray_stairs[#stray_stairs + 1] = {surface.name, item.position, item.stack.name}
      end
    end
    check("stairs off holes are refused and given back", not (wrong and wrong.valid)
      and given_back == 1, {given_back, wrong ~= nil and wrong.valid, stray_stairs})
    hole_test.stairs_art = {art, partner_art}
    local stairs_recipe = prototypes.recipe["ttc-stairs"]
    local unlocked = false
    for _, effect in ipairs(prototypes.technology["ttc-manhole"].effects) do
      unlocked = unlocked or effect.recipe == "ttc-stairs"
    end
    check("stairs take 10 rock and 5 iron, with holes", stairs_recipe and unlocked
      and stairs_recipe.ingredients[1].name == "stone" and stairs_recipe.ingredients[1].amount == 10
      and stairs_recipe.ingredients[2].name == "iron-plate" and stairs_recipe.ingredients[2].amount == 5)
    floor_1.set_pollution({600, 600}, 10000)
    floor_2.set_pollution({600, 600}, 0)
    -- A silo survey: a stake on the surface (floor 1's 13x13 dug out, for the
    -- chests round it; the silo needs no digging out but floor 6's 9x9); a
    -- second stake refused; a chest in the reserved shaft (surface and floor
    -- 1) refused, one in the ring around it and a hole drill in it let be;
    -- a hole broken through locks it. Another force's stake, mined before
    -- that, calls its silo off.
    tunnel.open_area(floor_1, {x = 634, y = 594}, {x = 646, y = 606}, "ttc-floor-1-ground")
    -- (Magma follows the map seed: none anywhere while the main stake goes in.)
    remote.call("to-the-core", "set_veins", false)
    hole_test.stake = nauvis.create_entity({name = "ttc-silo-stake", position = {640.5, 600.5}, force = "player",
      raise_built = true})
    remote.call("to-the-core", "set_veins", true)
    -- A stake over floor 6's magma is refused, and shown red while held.
    local magma_spot
    for x = 0, 4000, 2 do
      if remote.call("to-the-core", "silo_magma_at", {x = x + 0.5, y = 800.5}) then
        magma_spot = {x = x + 0.5, y = 800.5}
        break
      end
    end
    if magma_spot then
      nauvis.set_tiles({{name = "grass-1", position = magma_spot}})
      for _, entity in pairs(nauvis.find_entities_filtered({position = magma_spot, radius = 2})) do
        if entity.type ~= "character" then
          entity.destroy()
        end
      end
      local magma_force = game.create_force("silo-magma-test")
      local over_magma = nauvis.create_entity({name = "ttc-silo-stake", position = magma_spot, force = magma_force,
        raise_built = true})
      hole_test.magma = {spot = magma_spot, placed = over_magma ~= nil and over_magma.valid,
        silo = remote.call("to-the-core", "silo", magma_force.index) ~= nil,
        shaded = remote.call("to-the-core", "build_preview_refused", "ttc-silo-stake", nauvis.index, magma_spot)}
    end
    hole_test.second_stake = nauvis.create_entity({name = "ttc-silo-stake", position = {660.5, 600.5}, force = "player",
      raise_built = true})
    local function as_player(surface, name, position)
      local built = surface.create_entity({name = name, position = position, force = "player"})
      return remote.call("to-the-core", "build_as_player", built) and built.valid
    end
    hole_test.reserved = {
      surface_chest = as_player(nauvis, "iron-chest", {641.5, 601.5}),
      floor_chest = as_player(floor_1, "iron-chest", {637.5, 597.5}),
      apron_chest = as_player(floor_1, "iron-chest", {645.5, 600.5}),
      drill = as_player(floor_1, "ttc-hole-drill", {639.5, 603})
    }
    -- What feeds the drills goes in too (taken up again at once).
    local function allowed_here(name, position, extra)
      local spec = {name = name, position = position, force = "player"}
      for key, value in pairs(extra or {}) do
        spec[key] = value
      end
      local built = floor_1.create_entity(spec)
      local ok = built and remote.call("to-the-core", "build_as_player", built) and built.valid
      if built and built.valid then
        built.destroy()
      end
      return ok == true
    end
    hole_test.feeders = {
      pole = allowed_here("small-electric-pole", {638.5, 599.5}),
      belt = allowed_here("transport-belt", {639.5, 599.5}),
      inserter = allowed_here("inserter", {641.5, 599.5}),
      pipe = allowed_here("pipe", {642.5, 600.5}),
      low_pipe = allowed_here("ttc-low-pipe", {642.5, 601.5}),
      unloader = allowed_here("ttc-bore-unloader", {638.5, 601.5}, {type = "output"}),
      ranger = allowed_here("ttc-laser-ranger", {640.5, 602.5})
    }
    hole_test.progress_before = remote.call("to-the-core", "silo", game.forces.player.index)
    remote.call("to-the-core", "open_holes", nauvis.index, {{638, 598}})
    -- Another force's stake, on a floor this time (any story will do): every
    -- story gets the shaft and the apron round it outlined along the tiles'
    -- edges.
    local rival = game.create_force("silo-rival")
    remote.call("to-the-core", "set_veins", false)
    local rival_stake = floor_1.create_entity({name = "ttc-silo-stake", position = {700.5, 600.5}, force = rival,
      raise_built = true})
    remote.call("to-the-core", "set_veins", true)
    local rival_silo = remote.call("to-the-core", "silo", rival.index)
    hole_test.rival_had = rival_silo ~= nil
    local function perimeter(radius)
      local inside, edges = {}, 0
      for dx = -7, 7 do
        for dy = -7, 7 do
          inside[dx .. "," .. dy] = dx * dx + dy * dy <= radius * radius
        end
      end
      for dx = -7, 7 do
        for dy = -7, 7 do
          if inside[dx .. "," .. dy] then
            for _, d in ipairs({{1, 0}, {-1, 0}, {0, 1}, {0, -1}}) do
              if not inside[(dx + d[1]) .. "," .. (dy + d[2])] then
                edges = edges + 1
              end
            end
          end
        end
      end
      return edges
    end
    local outline = {floor_1 = 0, nauvis = 0, on_grid = true}
    for _, object in pairs(rendering.get_all_objects("to-the-core")) do
      local mine = false
      for _, force in pairs(object.forces or {}) do
        mine = mine or force.name == "silo-rival"
      end
      if mine and object.type == "line" then
        local from, to = object.from.position, object.to.position
        local key = object.surface.name == "ttc-floor-1" and "floor_1"
          or object.surface.name == "nauvis" and "nauvis"
        if key then
          outline[key] = outline[key] + math.abs(to.x - from.x) + math.abs(to.y - from.y)
        end
        outline.on_grid = outline.on_grid and (from.x == to.x or from.y == to.y)
          and from.x % 1 == 0 and from.y % 1 == 0 and to.x % 1 == 0 and to.y % 1 == 0
      end
    end
    local expected = perimeter(4.5) + perimeter(6.5)
    check("a survey stake goes on any floor; every story outlines the shaft and apron along the tiles' edges",
      rival_silo and rival_silo.stake_story == 1 and rival_stake.valid and outline.on_grid
      and outline.floor_1 == expected and outline.nauvis == expected,
      {rival_silo and rival_silo.stake_story, outline, expected})
    rival_stake.destroy({raise_destroy = true})
    hole_test.rival_index = rival.index
    -- Hole drills, powered: one on floor 1 with reinforced heads (80 hits a
    -- tile into floor 2), one on the surface over rock on floor 1, which it
    -- digs out.
    for _, surface in ipairs({nauvis, floor_1}) do
      surface.create_entity({name = "ttc-test-generator", position = {614.5, 598.5}, force = "player"})
      surface.create_entity({name = "ttc-test-pole", position = {614.5, 598.5}, force = "player"})
    end
    hole_test.drill = floor_1.create_entity({name = "ttc-hole-drill", position = {604.5, 604}, direction = defines.direction.north,
      force = "player", raise_built = true})
    hole_test.drill.insert({name = "ttc-reinforced-drill-head", count = 1})
    hole_test.rock_drill = nauvis.create_entity({name = "ttc-hole-drill", position = {620.5, 604}, force = "player",
      raise_built = true})
    hole_test.rock_drill.insert({name = "ttc-reinforced-drill-head", count = 1})
  elseif tick == 21030 then
    -- A hole drill on floor 1, wired to a pole and reading the hits dealt to
    -- its tile, with a bore unloader at its side.
    local floor_1 = game.surfaces["ttc-floor-1"]
    local drill = floor_1.create_entity({name = "ttc-hole-drill", position = {600.5, 605},
      direction = defines.direction.north, force = "player", raise_built = true})
    drill.insert({name = "ttc-reinforced-drill-head", count = 1})
    local pole = floor_1.create_entity({name = "small-electric-pole", position = {599.5, 605.5}, force = "player"})
    drill.get_wire_connector(defines.wire_connector_id.circuit_red, true).connect_to(
      pole.get_wire_connector(defines.wire_connector_id.circuit_red, true), false, defines.wire_origin.player)
    remote.call("to-the-core", "hole_drill_options", drill.unit_number, {read_hits_done = true})
    memory_test = {drill = drill, unloader = floor_1.create_entity({name = "ttc-bore-unloader",
      position = {601.5, 605.5}, direction = defines.direction.east, type = "output", force = "player",
      raise_built = true})}
  elseif tick == 21075 then
    -- Taken up halfway through its tile: the tile keeps its hits, and a new
    -- drill there goes on from them.
    local floor_1 = game.surfaces["ttc-floor-1"]
    local drill = memory_test.drill
    memory_test.hits = remote.call("to-the-core", "hole_tile_hits", floor_1.index, {x = 600, y = 604})
    memory_test.signal = drill.get_signal({type = "virtual", name = "signal-D"}, defines.wire_connector_id.circuit_red)
    memory_test.unloading = memory_test.unloader.valid and not memory_test.unloader.disabled_by_script
      and memory_test.unloader.loader_container == drill
    drill.destroy({raise_destroy = true})
    memory_test.kept = remote.call("to-the-core", "hole_tile_hits", floor_1.index, {x = 600, y = 604})
    memory_test.drill = floor_1.create_entity({name = "ttc-hole-drill", position = {600.5, 605},
      direction = defines.direction.north, force = "player", raise_built = true})
    memory_test.drill.insert({name = "ttc-reinforced-drill-head", count = 1})
  elseif tick == 21090 then
    local label = memory_test.drill.custom_status and memory_test.drill.custom_status.label
    local hits = memory_test.hits
    check("a hole drill's tile keeps its hits when the drill is taken up; the next drill goes on from them",
      hits > 0 and hits < 80 and memory_test.kept == hits and label and label[1] == "ttc-status.hole-progress"
      and tonumber(label[2]) >= math.floor(hits), {hits, memory_test.kept, label})
    check("a wired hole drill reads the hits dealt to its tile", memory_test.signal > 0
      and math.abs(memory_test.signal - hits) <= 10, {memory_test.signal, hits})
    check("a bore unloader unloads a hole drill", memory_test.unloading == true, memory_test.unloading)
  elseif tick == 21065 then
    -- The silo's surface shaft broken through whole (the stake is locked by
    -- now): its section appears.
    local nauvis = game.surfaces.nauvis
    local shaft = {}
    for x = 636, 644 do
      for y = 596, 604 do
        if (x - 640) ^ 2 + (y - 600) ^ 2 <= 4.5 ^ 2 then
          shaft[#shaft + 1] = {x, y}
        end
      end
    end
    hole_test.stake_minable = hole_test.stake.valid and hole_test.stake.minable_flag
    hole_test.stake_harmed = hole_test.stake.valid and remote.call("to-the-core", "built_on_surface", hole_test.stake)
    remote.call("to-the-core", "open_holes", nauvis.index, shaft)
    -- (After: opening the holes generates the map there, trees and all.)
    for _, entity in pairs(nauvis.find_entities_filtered({area = {{630, 590}, {651, 611}}})) do
      if entity.name ~= "ttc-silo-stake" and entity.type ~= "character" then
        entity.destroy()
      end
    end
  elseif tick == 21105 then
    -- Broken through, but a chest stands in the surface's shaft and
    -- scaffolding lies over one of its holes: both get a warning and the
    -- section waits; cleared, the warnings go.
    local nauvis = game.surfaces.nauvis
    local force = game.forces.player
    -- (Lining kept back for the next step.)
    force.technologies["concrete"].researched = false
    force.technologies["ttc-silo-lining"].researched = false
    local chest = nauvis.create_entity({name = "wooden-chest", position = {639.5, 599.5}, force = "player"})
    nauvis.set_tiles({{name = "ttc-scaffolding", position = {642, 601}}})
    -- And a bare hole in the apron round the shaft: fine once scaffolding
    -- covers it.
    remote.call("to-the-core", "open_holes", nauvis.index, {{645, 600}})
    remote.call("to-the-core", "silo_tend", force.index)
    local function warnings()
      local count = 0
      for _, object in pairs(rendering.get_all_objects("to-the-core")) do
        if object.type == "sprite" and object.surface == nauvis and object.sprite == "utility/warning_icon" then
          count = count + 1
        end
      end
      return count
    end
    hole_test.in_the_way = {row = remote.call("to-the-core", "silo_rows", force.index)[1], warnings = warnings(),
      section = nauvis.find_entity("ttc-silo-walls-0", {640.5, 600.5}) ~= nil}
    chest.destroy()
    nauvis.set_tiles({{name = "ttc-hole", position = {642, 601}}, {name = "ttc-scaffolding", position = {645, 600}}})
    remote.call("to-the-core", "silo_tend", force.index)
    hole_test.in_the_way.after = warnings()
  elseif tick == 21120 then
    -- Broken through before lining's prerequisites are done: the story waits
    -- for it; once they are, its condition is met and the walls go in.
    local force = game.forces.player
    force.technologies["concrete"].researched = false
    force.technologies["ttc-silo-lining"].researched = false
    remote.call("to-the-core", "silo_tend", force.index)
    hole_test.lining_wait = {
      section = game.surfaces.nauvis.find_entity("ttc-silo-walls-0", {640.5, 600.5}) ~= nil,
      row = remote.call("to-the-core", "silo_rows", force.index)[1],
      lining = force.technologies["ttc-silo-lining"].researched
    }
    force.technologies["ttc-silo-survey"].researched = true
    force.technologies["concrete"].researched = true
    -- The surface's part waits too, further on.
    force.technologies["ttc-silo-launch"].researched = false
  elseif tick == 21190 then
    local section = game.surfaces.nauvis.find_entity("ttc-silo-walls-0", {640.5, 600.5})
    hole_test.walls = section ~= nil
    hole_test.lining = game.forces.player.technologies["ttc-silo-lining"].researched
    if section then
      section.insert({name = "concrete", count = 1000})
      section.insert({name = "steel-plate", count = 420})
    end
  elseif tick == 21200 then
    local section = game.surfaces.nauvis.find_entity("ttc-silo-walls-0", {640.5, 600.5})
    if section and section.is_crafting() then
      section.crafting_progress = 0.99
    end
  elseif tick == 21260 then
    -- Walls done, the surface's fit-out not yet unlocked: the walled section
    -- goes in at once, but with no recipe, taking nothing in, until it is.
    local force = game.forces.player
    remote.call("to-the-core", "silo_tend", force.index)
    local nauvis = game.surfaces.nauvis
    local fit_out = nauvis.find_entity("ttc-silo-fit-out-0", {640.5, 600.5})
    hole_test.part_wait = {
      walls = nauvis.find_entity("ttc-silo-walls-0", {640.5, 600.5}) ~= nil,
      fit_out = fit_out ~= nil,
      recipe = fit_out and fit_out.get_recipe() and fit_out.get_recipe().name,
      locked = fit_out and fit_out.recipe_locked,
      took = fit_out and fit_out.insert({name = "steel-plate", count = 10}),
      row = remote.call("to-the-core", "silo_rows", force.index)[1]
    }
    force.technologies["ttc-silo-launch"].researched = true
    remote.call("to-the-core", "silo_tend", force.index)
    hole_test.part_wait.recipe_after = fit_out and fit_out.valid and fit_out.get_recipe()
      and fit_out.get_recipe().name
  elseif tick == 21345 then
    -- The surface story done: the real rocket silo; floor 1's segment, once
    -- made, is carried up into it.
    local force = game.forces.player.index
    game.forces.player.technologies["rocket-silo"].researched = true
    local placed = remote.call("to-the-core", "silo_set_stage", force, 0, "segment")
      and remote.call("to-the-core", "silo_set_stage", force, 1, "segment")
    local maker = game.surfaces["ttc-floor-1"].find_entity("ttc-silo-segment-1", {640.5, 600.5})
    if maker then
      maker.get_inventory(defines.inventory.crafter_output).insert({name = "ttc-rocket-segment-1", count = 1})
    end
    remote.call("to-the-core", "silo_tend", force)
    local rocket_silo = game.surfaces.nauvis.find_entity("ttc-rocket-silo", {640.5, 600.5})
    local carried = rocket_silo and rocket_silo.get_inventory(defines.inventory.crafter_input).get_item_count("ttc-rocket-segment-1")
    local left = maker and maker.get_inventory(defines.inventory.crafter_output).get_item_count()
    local rows = remote.call("to-the-core", "silo_rows", force)
    -- A launch's exhaust goes to the bottom floor.
    local floor_6 = game.surfaces["ttc-floor-6"] or game.create_surface("ttc-floor-6")
    local exhaust
    if floor_6 and rocket_silo then
      floor_6.request_to_generate_chunks({640, 600}, 0)
      floor_6.force_generate_chunk_requests()
      local before_launch = floor_6.get_pollution({640, 600})
      remote.call("to-the-core", "silo_launched", rocket_silo)
      exhaust = floor_6.get_pollution({640, 600}) - before_launch
    end
    check("a launch dumps its exhaust on floor 6", exhaust and exhaust >= 19999, exhaust)
    check("the surface story ends in the rocket silo, and floors' segments go up into it", placed and rocket_silo
      and rocket_silo.type == "rocket-silo" and carried == 1 and left == 0 and rows[1][1] == "ttc.silo-row-rocket",
      {placed, rocket_silo ~= nil, carried, left, rows[1]})
    -- Rocket silo 4/4: researched by itself once every level is fitted out
    -- (or past it) and every level's fit-out technology is done; not while
    -- only two are.
    local technologies = game.forces.player.technologies
    technologies["rocket-silo"].researched = false
    for _, name in ipairs({"ttc-silo-launch", "ttc-silo-guidance", "ttc-silo-upper-stage", "ttc-silo-interstage",
      "ttc-silo-fuel-tank", "ttc-silo-oxidizer", "ttc-silo-engines"}) do
      technologies[name].researched = true
    end
    remote.call("to-the-core", "silo_tend", force)
    local with_two = technologies["rocket-silo"].researched
    -- Before 4/4 the surface's rocket silo holds a placeholder recipe too.
    remote.call("to-the-core", "silo_set_stage", force, 0, "segment")
    local waiting_silo = game.surfaces.nauvis.find_entity("ttc-rocket-silo", {640.5, 600.5})
    local waiting_recipe = waiting_silo and waiting_silo.get_recipe()
    check("before the rocket is researched, the rocket silo's recipe is a placeholder naming it",
      waiting_recipe and waiting_recipe.name == "ttc-silo-needs-rocket-silo" and waiting_silo.recipe_locked,
      waiting_recipe and waiting_recipe.name)
    for floor = 2, 6 do
      remote.call("to-the-core", "floor_surface", floor)
      remote.call("to-the-core", "silo_set_stage", force, floor, "segment")
    end
    remote.call("to-the-core", "silo_tend", force)
    check("rocket silo 4/4 comes once every level is fitted out, after all seven fit-out technologies",
      with_two == false and technologies["rocket-silo"].researched == true,
      {with_two, technologies["rocket-silo"].researched})
  elseif tick == 21062 then
    local on_stairs = hole_test.on_stairs
    check("someone on stairs over holes doesn't fall", on_stairs and on_stairs.valid
      and on_stairs.surface == game.surfaces.nauvis, on_stairs and on_stairs.valid and on_stairs.surface.name)
    if on_stairs and on_stairs.valid then
      on_stairs.destroy()
    end
    if hole_test.stairs and hole_test.stairs.valid then
      hole_test.stairs.destroy({raise_destroy = true})
    end
    local art, partner_art = hole_test.stairs_art[1], hole_test.stairs_art[2]
    check("stairs removed take their partner with them, and their pictures, and leave their holes",
      not game.surfaces["ttc-floor-1"].find_entity("ttc-stairs-up", {615.5, 603.5}) and not (art and art.valid)
      and not (partner_art and partner_art.valid) and game.surfaces.nauvis.get_tile(615, 603).name == "ttc-hole"
      and game.surfaces["ttc-floor-1"].get_tile(615, 603).name == hole_test.ground_below_stairs,
      game.surfaces["ttc-floor-1"].get_tile(615, 603).name)
    -- Right after the falls (the biter may wander into floor 1's own holes
    -- later, and floor 2's air turns foul).
    check("scaffolding holds", hole_test.stander.valid and hole_test.stander.surface == game.surfaces.nauvis,
      hole_test.stander.valid and hole_test.stander.surface.name)
    local floor_2 = game.surfaces["ttc-floor-2"]
    local faller = hole_test.faller
    check("a character on a hole falls through every hole below, 80 damage a floor", faller.valid
      and faller.surface == floor_2 and faller.health <= 90 and faller.health > 20,
      {faller.valid and faller.surface.name, faller.valid and faller.health})
    local biter = game.surfaces["ttc-floor-1"].find_entities_filtered({name = "medium-biter", position = {606.5, 599.5},
      radius = 6})[1]
    check("a biter falls too, and takes the damage (less its resistance)", biter ~= nil and biter.health < 50,
      biter and biter.health)
    local small = game.surfaces["ttc-floor-1"].find_entities_filtered({name = "small-biter", position = {605.5, 598.5},
      radius = 16})[1]
    check("a biter takes at most half its health falling: a small one survives", small ~= nil
      and hole_test.small_landed == "ttc-floor-1" and small.health > 7 and small.health < 8.5,
      {hole_test.small_landed, small and small.health})
    -- Done with: left alive, they wander onto the platform beside the holes
    -- (checked at 21340) and block it themselves.
    for _, fallen in pairs({biter, small}) do
      if fallen and fallen.valid then
        fallen.destroy()
      end
    end
  elseif tick == 21340 then
    local nauvis, floor_1, floor_2 = game.surfaces.nauvis, game.surfaces["ttc-floor-1"], game.surfaces["ttc-floor-2"]
    check("holes open over dug-out ground below, not over rock", hole_test.surface_opened == 4
      and hole_test.floor_opened == 3, {hole_test.surface_opened, hole_test.floor_opened})
    local items = 0
    for _, item in pairs(floor_1.find_entities_filtered({type = "item-entity", position = {603.5, 600.5}, radius = 3})) do
      items = items + item.stack.count
    end
    check("items on the ground fall", items == 5, items)
    local label = hole_test.pusher.custom_status and hole_test.pusher.custom_status.label
    check("a platform doesn't move onto a hole", hole_test.pusher.position.x == 606.5
      and label and label[1] == "mobile-platforms-status.push-floor-rock", {hole_test.pusher.position, label})
    local covered = floor_1.get_tile(610, 604)
    check("a hole under mobile floor waits as its hidden tile", covered.name == "ttc-mobile-floor"
      and covered.hidden_tile == "ttc-hole", {covered.name, covered.hidden_tile})
    local up, down = floor_1.get_pollution({600, 600}), floor_2.get_pollution({600, 600})
    check("holes let pollution through to the floor below", up < 10000 and down > 0, {up, down})
    local before = hole_test.progress_before
    local floor_1_story = before and before.stories[2]
    check("a silo stake surveys the silo: one at a time, each story's progress", before
      and before.position.x == 640.5 and not (hole_test.second_stake and hole_test.second_stake.valid) and #before.stories == 7
      and floor_1_story.dug == nil and floor_1_story.holes == 0 and before.stories[7].holes == nil
      and before.stories[7].dug == 0 and before.stories[7].dug_total == 69,
      {before and before.position, hole_test.second_stake ~= nil, floor_1_story})
    local reserved, all_in = hole_test.reserved, true
    for _, ok in pairs(hole_test.feeders) do
      all_in = all_in and ok
    end
    check("nothing is refused in the silo's shaft: chests, drills, poles, belts, inserters, pipes all go in",
      reserved.surface_chest == true and reserved.floor_chest == true and reserved.apron_chest == true
      and reserved.drill == true and all_in, {reserved, hole_test.feeders})
    local in_the_way = hole_test.in_the_way or {}
    check("a level dug out but not clear warns on each building and floor tile in its shaft and bare hole round it, and waits until they are cleared or covered",
      in_the_way.row and in_the_way.row[1] == "ttc.silo-row-in-the-way" and in_the_way.row[2] == "3"
      and in_the_way.warnings == 3 and in_the_way.section == false and in_the_way.after == 0, in_the_way)
    local after = remote.call("to-the-core", "silo", game.forces.player.index)
    check("a hole broken through locks the silo: its stake stays", after.locked and after.stories[1].holes >= 1
      and hole_test.stake_minable == false, {after.locked, after.stories[1].holes, hole_test.stake_minable})
    check("the survey stake stands the surface's radiation", hole_test.stake_harmed == false, hole_test.stake_harmed)
    local survey = prototypes.technology["ttc-silo-survey"]
    local survey_trigger = research_trigger("ttc-silo-survey")
    check("the silo survey comes partway through floor 4, before the silo", survey.prerequisites["ttc-reach-floor-4"] ~= nil
      and survey_trigger.type == "craft-item" and survey_trigger.item.name == "ttc-laser-ranger"
      and survey.effects[1].recipe == "ttc-silo-stake",
      survey_trigger)
    local nauvis_section = nauvis.find_entity("ttc-silo-fit-out-0", {640.5, 600.5})
    local rows = remote.call("to-the-core", "silo_rows", game.forces.player.index)
    check("a story's open shaft gets its section; walls done, it's fitted out next", hole_test.walls
      and nauvis_section ~= nil and not hole_test.stake.valid
      and rows[1][1] == "ttc.silo-row-stage" and rows[1][2][1] == "ttc-silo-stage.fit-out"
      and rows[2][1] == "ttc.silo-row-break" and rows[7][1] == "ttc.silo-row-not-reached",
      {hole_test.walls, nauvis_section ~= nil, rows[1], rows[2], rows[7]})
    local lining_wait = hole_test.lining_wait or {}
    check("a story broken through waits for silo shaft lining, researched once one is and its prerequisites are",
      lining_wait.section == false and lining_wait.lining == false and lining_wait.row
      and lining_wait.row[1] == "ttc.silo-row-needs" and lining_wait.row[2][1] == "technology-name.ttc-silo-lining"
      and hole_test.lining == true and hole_test.walls,
      {lining_wait, hole_test.lining, hole_test.walls})
    local part_wait = hole_test.part_wait or {}
    check("finished walls give way to the walled section at once, its recipe a placeholder until the story's part is researched",
      part_wait.walls == false and part_wait.fit_out == true and part_wait.recipe == "ttc-silo-needs-ttc-silo-launch"
      and part_wait.locked == true
      and part_wait.took == 0 and part_wait.recipe_after == "ttc-silo-fit-out-0" and part_wait.row
      and part_wait.row[1] == "ttc.silo-row-needs" and part_wait.row[2][1] == "technology-name.ttc-silo-launch"
      and nauvis_section ~= nil, {part_wait, nauvis_section ~= nil})
    -- The rocket silo in three stages: the survey, then the shaft and
    -- lining (every story's walls), then one technology per story after the
    -- lining, side by side: that story's fit-out and segment.
    local stories = {[0] = "ttc-silo-launch", "ttc-silo-guidance", "ttc-silo-upper-stage", "ttc-silo-interstage",
      "ttc-silo-fuel-tank", "ttc-silo-oxidizer", "ttc-silo-engines"}
    local unlocks = {}
    for _, name in pairs(stories) do
      for _, effect in ipairs(prototypes.technology[name].effects) do
        if effect.type == "unlock-recipe" then
          unlocks[effect.recipe] = name
        end
      end
    end
    for _, name in ipairs({"ttc-silo-lining", "rocket-silo"}) do
      for _, effect in ipairs(prototypes.technology[name].effects) do
        if effect.type == "unlock-recipe" then
          unlocks[effect.recipe] = name
        end
      end
    end
    local rocket = prototypes.technology["rocket-silo"]
    local staged = prototypes.technology["ttc-silo-lining"].prerequisites["ttc-silo-survey"] ~= nil
    for story = 0, 6 do
      local own = stories[story]
      staged = staged and prototypes.technology[own].prerequisites["ttc-silo-lining"] ~= nil
        and rocket.prerequisites[own] ~= nil
        and unlocks["ttc-silo-walls-" .. story] == "ttc-silo-lining"
        and unlocks["ttc-silo-fit-out-" .. story] == own
        and unlocks[story == 0 and "ttc-rocket" or "ttc-silo-segment-" .. story] == "rocket-silo"
    end
    check("the silo's technologies: survey, shaft and lining, a fit-out per level, then the rocket after all seven",
      staged and research_trigger("ttc-silo-lining").type == "scripted"
      and research_trigger("rocket-silo").type == "scripted", unlocks)
    local oxidizer = prototypes.recipe["ttc-silo-segment-5"]
    local coolant_in = false
    for _, ingredient in ipairs(oxidizer.ingredients) do
      coolant_in = coolant_in or (ingredient.type == "fluid" and ingredient.name == "ttc-coolant")
    end
    check("floor 5's oxidizer segment takes bore coolant, piped into its section",
      coolant_in and #prototypes.entity["ttc-silo-segment-5"].fluidbox_prototypes == 1)
    local plain_unlocked = false
    for _, technology in pairs(prototypes.technology) do
      for _, effect in ipairs(technology.effects) do
        plain_unlocked = plain_unlocked or (effect.type == "unlock-recipe" and effect.recipe == "rocket-silo")
      end
    end
    check("the base game's rocket silo can't be crafted: the way out is the silo through the floors",
      not plain_unlocked and prototypes.recipe["rocket-silo"].hidden)
    local magma = hole_test.magma
    check("a stake over floor 6's magma is refused, and shows red while held", magma and not magma.placed
      and not magma.silo and magma.shaded == true, magma)
    check("a stake mined before that calls its silo off", hole_test.rival_had
      and remote.call("to-the-core", "silo", hole_test.rival_index) == nil)
    local drill = hole_test.drill
    local drill_label = drill.custom_status and drill.custom_status.label
    local output = drill.get_output_inventory().get_contents()
    check("a hole drill breaks through the tile in front of it and waits", floor_1.get_tile(604, 603).name == "ttc-hole"
      and drill_label and drill_label[1] == "ttc-status.hole-through" and #output > 0, {drill_label, output})
    local rock_label = hole_test.rock_drill.custom_status and hole_test.rock_drill.custom_status.label
    check("a hole drill over rock digs the tile out below and breaks through", rock_label
      and rock_label[1] == "ttc-status.hole-through" and nauvis.get_tile(620, 603).name == "ttc-hole"
      and floor_1.get_tile(620, 603).name == "ttc-floor-1-ground", {rock_label, floor_1.get_tile(620, 603).name})
  elseif tick == 20001 then
    -- Stranded (runtime/stranded.lua): one character falls into a lone
    -- tile dug out on floor 1, with no way up; another lands in a room with
    -- stairs up.
    local nauvis, floor_1 = game.surfaces.nauvis, game.surfaces["ttc-floor-1"]
    tunnel.open_area(floor_1, {x = 700, y = 700}, {x = 700, y = 700}, "ttc-floor-1-ground")
    tunnel.open_area(floor_1, {x = 720, y = 700}, {x = 726, y = 702}, "ttc-floor-1-ground")
    remote.call("to-the-core", "open_holes", nauvis.index, {{700, 700}, {721, 701}, {722, 701}, {723, 701}, {725, 700}})
    nauvis.create_entity({name = "ttc-stairs", position = {722.5, 701.5}, direction = defines.direction.east,
      force = "player", raise_built = true})
    strand_test = {}
    strand_test.stuck = nauvis.create_entity({name = "character", position = {700.5, 700.5}, force = "player"})
    strand_test.stuck.insert({name = "iron-plate", count = 7})
    strand_test.free = nauvis.create_entity({name = "character", position = {725.5, 700.5}, force = "player"})
    strand_test.landed = {remote.call("to-the-core", "fall", strand_test.stuck),
      remote.call("to-the-core", "fall", strand_test.free)}
    strand_test.free_state = remote.call("to-the-core", "stranded", strand_test.free)
    -- A landing pad (prototypes/landing_pad.lua) under a hole: falling onto
    -- it does no harm.
    tunnel.open_area(floor_1, {x = 740, y = 700}, {x = 744, y = 704}, "ttc-floor-1-ground")
    remote.call("to-the-core", "open_holes", nauvis.index, {{742, 702}})
    local pad = floor_1.create_entity({name = "ttc-landing-pad", position = {742.5, 702.5}, force = "player",
      raise_built = true})
    local cushioned = nauvis.create_entity({name = "character", position = {742.5, 702.5}, force = "player"})
    local cushioned_to = remote.call("to-the-core", "fall", cushioned)
    check("a landing pad under a hole: falling onto it does no harm", pad and pad.valid
      and cushioned_to == "ttc-floor-1" and cushioned.valid and cushioned.health == cushioned.max_health,
      {pad ~= nil, cushioned_to, cushioned.valid and cushioned.health})
    cushioned.destroy()
    -- (Armour after the fall: it softens falls, not desperation.)
    strand_test.stuck.get_inventory(defines.inventory.character_armor).insert({name = "heavy-armor"})
  elseif tick == 20590 then
    -- 589 ticks in: still the grace.
    local stuck = strand_test.stuck
    strand_test.grace_health = stuck.valid and stuck.health
    check("a character fallen where no stairs up can be reached is stranded; one that can reach them isn't",
      strand_test.landed[1] == "ttc-floor-1" and strand_test.landed[2] == "ttc-floor-1"
      and remote.call("to-the-core", "stranded", stuck) ~= nil and strand_test.free_state == nil,
      {strand_test.landed, strand_test.free_state})
    check("for 10 s the stranded take no harm but the fall's", strand_test.grace_health == 170,
      strand_test.grace_health)
  elseif tick == 20800 then
    -- Hurting since tick 20610: 7 times 5.
    local stuck = strand_test.stuck
    local health = stuck.valid and stuck.health
    check("then they take 10 damage a second, whatever their armour", health and strand_test.grace_health - health >= 30
      and remote.call("to-the-core", "stranded", stuck).hurting, {strand_test.grace_health, health})
    strand_test.position = stuck.position
    stuck.die()
    strand_test.free.destroy()
  elseif tick == 21300 then
    local floor_1 = game.surfaces["ttc-floor-1"]
    local body = floor_1.find_entities_filtered({type = "character-corpse", position = strand_test.position, radius = 2})[1]
    local held = body and body.get_inventory(defines.inventory.character_corpse).get_item_count("iron-plate")
    check("a body below stays with its things", held == 7, held)
  elseif tick == 20500 then
    -- Pollution underground stays in the dug-out chunks (runtime/pollution.lua):
    -- in the tunnel the first bore dug, away from the shaft's stairs.
    game.surfaces["ttc-floor-1"].pollute({30.5, -0.5}, 100000)
  elseif tick == 21100 then
    -- An air vent on the surface over dug-out ground on floor 1, and one
    -- over rock, which is refused.
    local nauvis, floor_1 = game.surfaces.nauvis, game.surfaces["ttc-floor-1"]
    local spot = nauvis.find_non_colliding_position("ttc-air-vent", {60, -220}, 80, 1)
    tunnel.open_area(floor_1, {x = spot.x - 2, y = spot.y - 2}, {x = spot.x + 1, y = spot.y + 1}, "ttc-floor-1-ground")
    vent = nauvis.create_entity({name = "ttc-air-vent", position = spot, force = "player", raise_built = true})
    vent_spot = spot
    nauvis.set_pollution(spot, 0)
    floor_1.set_pollution(spot, 1000)
    local rock_spot = nauvis.find_non_colliding_position("ttc-air-vent", {spot.x + 20, spot.y}, 30, 1)
    nauvis.create_entity({name = "ttc-air-vent", position = rock_spot, force = "player", raise_built = true})
    -- On floor 1, an air exchanger with surface air in a polluted chunk,
    -- powered, and a discharge point full of polluted air.
    tunnel.open_area(floor_1, {x = 336, y = 296}, {x = 346, y = 306}, "ttc-floor-1-ground")
    air_exchanger = floor_1.create_entity({name = "ttc-air-exchanger", position = {340, 300}, force = "player",
      raise_built = true})
    -- Every machine of both mods that has a direction flips, like the base
    -- game's (data-final-fixes.lua): placed facing east one by one in a row up
    -- top, those that keep facing east (grinders, say, don't: like a stone
    -- furnace they have no direction).
    local unflippable, machines, placed = {}, 0, 0
    for name, prototype in pairs(prototypes.get_entity_filtered({{filter = "crafting-machine"}})) do
      if name:find("^ttc%-") and not prototype.hidden then
        placed = placed + 1
        local sample = game.surfaces.nauvis.create_entity({name = name, position = {200 + placed * 8, -400},
          direction = east, force = "player"})
        if not sample then
          unflippable[#unflippable + 1] = name .. " (not placed)"
        elseif sample.direction == east then
          machines = machines + 1
          sample.mirroring = true
          if not sample.mirroring then
            unflippable[#unflippable + 1] = name
          end
        end
        if sample then
          sample.destroy()
        end
      end
    end
    table.sort(unflippable)
    check("the mods' machines with a direction can all be flipped", machines >= 8 and #unflippable == 0,
      {machines = machines, unflippable = unflippable})
    -- Low pipes, on open ground up top: a normal pipe, two low pipes, a riser
    -- facing east (low side west) and a normal pipe after it.
    local top = game.surfaces.nauvis
    local row = -450.5
    -- Plain grass to work on, nothing in the way.
    local grass = {}
    for x = 296, 307 do
      for y = -453, -448 do
        grass[#grass + 1] = {name = "grass-1", position = {x, y}}
      end
    end
    top.set_tiles(grass)
    for _, thing in pairs(top.find_entities_filtered({area = {{296, -453}, {308, -447}}})) do
      if thing.type ~= "character" then
        thing.destroy()
      end
    end
    local function place(name, x, direction)
      return top.create_entity({name = name, position = {x, row}, direction = direction, force = "player",
        raise_built = true})
    end
    local plain_before = place("pipe", 299.5)
    local low_a, low_b = place("ttc-low-pipe", 300.5), place("ttc-low-pipe", 301.5)
    local riser = place("ttc-low-pipe-riser", 302.5, defines.direction.east)
    local plain_after = place("pipe", 303.5)
    local function joined(entity, other)
      for _, neighbour in pairs(entity and entity.get_fluid_box_neighbours(1) or {}) do
        if neighbour.entity == other then
          return true
        end
      end
      return false
    end
    check("low pipes join each other and a riser, not a normal pipe; the riser joins a normal pipe",
      joined(low_a, low_b) and not joined(low_a, plain_before) and joined(low_b, riser)
        and joined(riser, plain_after) and not joined(riser, plain_before),
      {joined(low_a, low_b), joined(low_a, plain_before), joined(low_b, riser), joined(riser, plain_after)})
    local function fits(name, x, direction)
      return top.can_place_entity({name = name, position = {x, row}, direction = direction, force = "player"})
    end
    local low_room = {
      walk = top.can_place_entity({name = "character", position = {300.5, row}}),
      belt = fits("transport-belt", 300.5),
      underground = fits("underground-belt", 300.5),
      splitter = fits("splitter", 301, defines.direction.north),
      inserter = fits("fast-inserter", 301.5),
      pipe = fits("pipe", 300.5),
      pump = fits("pump", 301, defines.direction.east),
      lamp = fits("small-lamp", 300.5),
      combinator = fits("constant-combinator", 301.5),
      decider = fits("decider-combinator", 301, defines.direction.east),
      chest = fits("wooden-chest", 301.5),
      pole = fits("small-electric-pole", 301.5),
      big_pole = fits("big-electric-pole", 301, defines.direction.north),
      riser = fits("ttc-low-pipe-riser", 300.5, defines.direction.east),
      double = fits("ttc-low-pipe", 300.5),
      rock = S.can_place_entity({name = "ttc-low-pipe", position = {900.5, 900.5}, force = "player"})
    }
    check("on a low pipe can be walked and built belts, splitters, inserters, pipes, pumps, poles, lamps and combinators; nothing else, no second low pipe, and it can't be laid on rock",
      low_room.walk and low_room.belt and low_room.underground and low_room.splitter and low_room.inserter
        and low_room.pipe and low_room.pump and low_room.lamp and low_room.combinator and low_room.decider
        and low_room.pole and low_room.big_pole and not low_room.chest and not low_room.riser
        and not low_room.double and not low_room.rock, low_room)
    -- Drawn on the floor, under what stands on them, in the shape of what
    -- they connect to: an end by the normal pipe, a straight run to the riser.
    local drawn_a = remote.call("to-the-core", "low_pipe_drawing", low_a)
    local drawn_b = remote.call("to-the-core", "low_pipe_drawing", low_b)
    check("low pipes are drawn on the floor, in the shape of what they connect to",
      drawn_a and drawn_a.render_layer == "floor" and drawn_a.sprite == "ttc-low-pipe-ending-right"
        and drawn_b and drawn_b.render_layer == "floor" and drawn_b.sprite:find("^ttc%-low%-pipe%-straight%-horizontal"),
      {drawn_a, drawn_b})
    for _, placed in pairs({plain_before, low_a, low_b, riser, plain_after}) do
      if placed and placed.valid then
        placed.destroy()
      end
    end
    local power = floor_1.create_entity({name = "electric-energy-interface", position = {343, 300}, force = "player"})
    power.electric_buffer_size = 1e9
    power.power_production = 1e7
    floor_1.create_entity({name = "medium-electric-pole", position = {341.5, 302.5}, force = "player"})
    -- Compressed air at 40 °C piped in, in a chunk at 400 pollution.
    air_exchanger.set_fluid(1, {name = "ttc-compressed-air", amount = 1000, temperature = 40})
    floor_1.set_pollution({340, 300}, 400)
    -- A discharge point in a chunk of its own: 1000 units at 300 °C are 30
    -- pollution.
    tunnel.open_area(floor_1, {x = 336, y = 276}, {x = 338, y = 278}, "ttc-floor-1-ground")
    air_discharge = floor_1.create_entity({name = "ttc-air-discharge", position = {337.5, 277.5}, force = "player",
      raise_built = true})
    air_discharge.set_fluid(1, {name = "ttc-compressed-air", amount = 1000, temperature = 300})
    local discharge_before = floor_1.get_pollution({337.5, 277.5})
    local released = remote.call("to-the-core", "run_air_machine", air_discharge)
    local discharge_after = floor_1.get_pollution({337.5, 277.5})
    check("an air discharge point lets out the pollution its air carries: 1000 at 300 °C is 30",
      math.abs(released - 30) < 1e-6 and math.abs(discharge_after - discharge_before - 30) < 1e-6
        and air_discharge.get_fluid(1) == nil, {released, discharge_after - discharge_before})
    -- An air pump on the surface, in a chunk at 60 pollution, powered.
    local nauvis_air = game.surfaces.nauvis
    air_pump = nauvis_air.create_entity({name = "ttc-air-pump", position = {121, -301}, force = "player",
      raise_built = true})
    local pump_power = nauvis_air.create_entity({name = "electric-energy-interface", position = {124, -301},
      force = "player"})
    pump_power.electric_buffer_size = 1e9
    pump_power.power_production = 1e7
    nauvis_air.create_entity({name = "medium-electric-pole", position = {122.5, -298.5}, force = "player"})
    nauvis_air.set_pollution({121, -301}, 60)
    -- Pipes on its outlet: the air it draws leaves it at once.
    for y = -302.5, -306.5, -1 do
      nauvis_air.create_entity({name = "pipe", position = {120.5, y}, force = "player"})
    end
    -- A pollution monitor in a chunk of its own, at 250.5 pollution.
    tunnel.open_area(floor_1, {x = 368, y = 296}, {x = 370, y = 298}, "ttc-floor-1-ground")
    local monitor = floor_1.create_entity({name = "ttc-pollution-monitor", position = {369.5, 297.5},
      force = "player", raise_built = true})
    floor_1.set_pollution({369.5, 297.5}, 250.5)
    local shown = monitor and remote.call("to-the-core", "read_pollution_monitor", monitor)
    local slot = monitor and monitor.get_control_behavior().get_section(1).get_slot(1)
    local label
    for _, object in pairs(rendering.get_all_objects("to-the-core")) do
      if object.valid and object.type == "text" and object.target and object.target.entity == monitor then
        label = object.text
      end
    end
    local unlocks_monitor = false
    for _, effect in ipairs(prototypes.technology["automation"].effects) do
      unlocks_monitor = unlocks_monitor or effect.recipe == "ttc-pollution-monitor"
    end
    check("a pollution monitor shows and outputs its chunk's pollution, from the first grinder", shown == 250
      and slot and slot.value and slot.value.name == "ttc-pollution" and slot.min == 250
      and label and label:find("250", 1, true) and unlocks_monitor
      and not prototypes.recipe["ttc-pollution-monitor"].ingredients[3].name:find("circuit"),
      {shown, slot and slot.min, label})
    -- Set like a combinator (another signal, another section, switched off):
    -- undone on its next reading.
    local monitor_behavior = monitor and monitor.get_control_behavior()
    if monitor_behavior then
      monitor_behavior.get_section(1).set_slot(2, {value = {type = "virtual", name = "signal-A", quality = "normal"}, min = 7})
      monitor_behavior.add_section().set_slot(1, {value = {type = "virtual", name = "signal-B", quality = "normal"}, min = 9})
      monitor_behavior.enabled = false
      remote.call("to-the-core", "read_pollution_monitor", monitor)
    end
    local only = monitor_behavior and monitor_behavior.sections_count == 1
      and #monitor_behavior.get_section(1).filters == 1
      and monitor_behavior.get_section(1).filters[1].value.name == "ttc-pollution" and monitor_behavior.enabled
    check("a pollution monitor outputs only its pollution: nothing set on it like a combinator stays", only,
      monitor_behavior and {monitor_behavior.sections_count, monitor_behavior.get_section(1).filters,
        monitor_behavior.enabled})
    -- Its window is the script's (the combinator's never opens); the signal
    -- set there is what it puts out, and goes on through copy-paste and
    -- blueprints (in its slot).
    local signal_c = {type = "virtual", name = "signal-C", quality = "normal"}
    remote.call("to-the-core", "set_pollution_monitor_signal", monitor, signal_c)
    local chosen = monitor.get_control_behavior().get_section(1).filters[1]
    local pasted_monitor = floor_1.create_entity({name = "ttc-pollution-monitor", position = {368.5, 297.5},
      force = "player", raise_built = true})
    remote.call("to-the-core", "paste_settings", monitor, pasted_monitor)
    local pasted_filter = pasted_monitor.get_control_behavior().get_section(1).filters[1]
    local printed = floor_1.create_entity({name = "ttc-pollution-monitor", position = {368.5, 296.5}, force = "player"})
    printed.get_control_behavior().get_section(1).set_slot(1, {value = signal_c, min = 1})
    script.raise_script_built({entity = printed})
    local printed_filter = printed.get_control_behavior().get_section(1).filters[1]
    check("a pollution monitor has its own window, and puts its value out on the signal set there",
      not monitor.operable and chosen and chosen.value.name == "signal-C" and chosen.min == 250
      and pasted_filter and pasted_filter.value.name == "signal-C"
      and printed_filter and printed_filter.value.name == "signal-C"
      and prototypes.custom_input["ttc-open-pollution-monitor"].linked_game_control == "open-gui",
      {monitor.operable, chosen, pasted_filter, printed_filter})
    remote.call("to-the-core", "set_pollution_monitor_signal", monitor, nil)
    pasted_monitor.destroy()
    printed.destroy()
    local up_top = game.surfaces.nauvis.create_entity({name = "ttc-pollution-monitor", position = {40.5, -260.5},
      force = "player"})
    check("a pollution monitor can stand on the surface",
      up_top and not remote.call("to-the-core", "built_on_surface", up_top))
    if up_top and up_top.valid then
      up_top.destroy()
    end
    -- The stairs of the shaft to floor 2 let air down.
    floor_1.set_pollution(drill_position, 1000)
    game.surfaces["ttc-floor-2"].set_pollution(drill_position, 0)
    check("an air vent over rock is refused", nauvis.count_entities_filtered({name = "ttc-air-vent",
      position = rock_spot, radius = 1}) == 0 and nauvis.count_entities_filtered({type = "item-entity",
      position = rock_spot, radius = 2}) == 1)
    -- Mobile Platforms' laser ranger in the little room dug under the vent:
    -- the rock walls are solid to it.
    local laser = floor_1.create_entity({name = "ttc-laser-ranger", position = {spot.x - 1.5, spot.y - 1.5},
      direction = defines.direction.east, force = "player", raise_built = true})
    local to_wall = laser and remote.call("mobile-platforms", "read_laser_ranger", laser)
    local ranger_unlock = false
    for _, effect in ipairs(prototypes.technology["circuit-network"].effects) do
      ranger_unlock = ranger_unlock or effect.recipe == "ttc-laser-ranger"
    end
    check("a laser ranger sees a floor's rock walls, and comes with the circuit network", to_wall
      and to_wall >= 1 and to_wall <= 5 and ranger_unlock, {to_wall, ranger_unlock})
    if laser and laser.valid then
      laser.destroy({raise_destroy = true})
    end
    -- The build preview shades red where the floor below would refuse it:
    -- over rock, not over dug-out ground; nothing for a one-floor building.
    local function refused(item, position)
      return remote.call("to-the-core", "build_preview_refused", item, nauvis.index, position)
    end
    local open_tile = {x = spot.x - 1.5, y = spot.y - 1.5}
    local rock_tile = {x = rock_spot.x + 0.5, y = rock_spot.y + 0.5}
    local shading = {
      vent_open = refused("ttc-air-vent", open_tile), vent_rock = refused("ttc-air-vent", rock_tile),
      pipe_open = refused("ttc-pipe-down", open_tile), pipe_rock = refused("ttc-pipe-down", rock_tile),
      chest = refused("wooden-chest", rock_tile)
    }
    check("the build preview shades red where the other floor refuses a building", shading.vent_open == false
      and shading.vent_rock == true and shading.pipe_open == false
      and shading.pipe_rock == true and shading.chest == nil, shading)
  elseif tick == 21230 then
    local floor_2 = game.surfaces["ttc-floor-2"]
    local function hatched(spot)
      return spot and floor_2 and floor_2.count_entities_filtered({name = "small-biter", force = "enemy",
        position = spot, radius = 10}) or 0
    end
    check("small biter eggs hatch on a floor, in a chest and in a pocket", hatched(chest_egg_spot) >= 1
      and hatched(pocket_egg_spot) >= 1, {hatched(chest_egg_spot), hatched(pocket_egg_spot)})
    check("small biter eggs don't burn", prototypes.item["ttc-biter-egg"].fuel_value == 0
      and prototypes.item["ttc-biter-egg"].localised_name[1] == "item-name.ttc-biter-egg")
    -- Two passes: floor 1 gave ~0.8% a second up, the surface (soaking
    -- some up) next to nothing back.
    local nauvis, floor_1 = game.surfaces.nauvis, game.surfaces["ttc-floor-1"]
    local up, down = nauvis.get_pollution(vent_spot), floor_1.get_pollution(vent_spot)
    check("an air vent lets the floor's pollution up through the ceiling", vent and vent.valid
      and up > 1 and down < 980 and down > 900, {up = up, down = down})
    local swapped = air_exchanger and air_exchanger.valid and air_exchanger.get_fluid(2)
    local piped_in = air_exchanger and air_exchanger.valid and air_exchanger.get_fluid(1)
    local left = floor_1.get_pollution({340, 300})
    check("an air exchanger swaps the air piped in for its chunk's: out comes air as hot as the chunk is polluted",
      swapped and swapped.name == "ttc-compressed-air" and swapped.amount >= 190
        and swapped.temperature > 300 and swapped.temperature <= 400.01
        and (not piped_in or math.abs(piped_in.temperature - 40) < 0.01) and left < 400,
      {swapped and swapped.amount, swapped and swapped.temperature, piped_in and piped_in.temperature, left})
    local outlet = game.surfaces.nauvis.find_entity("pipe", {120.5, -304.5})
    local drawn = outlet and outlet.get_fluid_segment_fluid(1)
    check("an air pump draws compressed air as hot as its surface chunk is polluted, out into its pipes",
      drawn and drawn.name == "ttc-compressed-air" and drawn.amount > 100
        and drawn.temperature >= 50 and drawn.temperature <= 60.01,
      {drawn and drawn.amount, drawn and drawn.temperature})
    local stairs_down = game.surfaces["ttc-floor-2"].get_pollution(drill_position)
    check("a shaft's pit, holes onto the landing, lets air through", stairs_down >= 36, stairs_down)
    -- Pollution's damage: none up to 200, 2 health a second at 300.
    local body = floor_1.create_entity({name = "character", position = {vent_spot.x - 1, vent_spot.y - 1},
      force = "player"})
    floor_1.set_pollution(body.position, 90)
    local clean = 0
    for _ = 1, 9 do
      clean = clean + remote.call("to-the-core", "breathe", body)
    end
    floor_1.set_pollution(body.position, 300)
    local hits = {}
    for i = 1, 9 do
      hits[i] = remote.call("to-the-core", "breathe", body)
    end
    local quiet = true
    for i = 1, 8 do
      quiet = quiet and hits[i] == 0
    end
    check("pollution hurts from 100 up, 2 health a second per 100: 4 at 300", clean == 0
      and math.abs(hits[9] - 9 * 4 * 61 / 60) < 1e-6, {clean, hits[9]})
    check("pollution's damage lands every 9 intervals, before health would regenerate",
      quiet and 9 * 61 < prototypes.entity["character"].ticks_to_stay_in_combat, hits)
    body.destroy()
    local function haze(level)
      local puffs = remote.call("to-the-core", "haze_puffs", level)
      return (puffs[1] or "none") .. " " .. puffs[2]
    end
    local hazes = {haze(75), haze(80), haze(99), haze(100), haze(101), haze(200), haze(325), haze(1000)}
    check("haze: faint from 75, thick from 100, thicker by 25s up to 12 puffs", table.concat(hazes, ",")
      == "none 0,ttc-pollution-haze-faint 1,ttc-pollution-haze-faint 2,ttc-pollution-haze-faint 2,"
      .. "ttc-pollution-haze 3,ttc-pollution-haze 7,ttc-pollution-haze 12,ttc-pollution-haze 12", hazes)
  elseif tick == 21240 then
    local floor_1 = game.surfaces["ttc-floor-1"]
    local in_rock, total = 0, floor_1.get_total_pollution()
    local cx, cy = math.floor(30.5 / 32), math.floor(-0.5 / 32)
    for dx = -8, 8 do
      for dy = -8, 8 do
        local chunk = {x = cx + dx, y = cy + dy}
        local area = {{chunk.x * 32, chunk.y * 32}, {chunk.x * 32 + 32, chunk.y * 32 + 32}}
        local dug = floor_1.is_chunk_generated(chunk)
          and floor_1.count_tiles_filtered({area = area, name = "out-of-map", invert = true, limit = 1}) > 0
        if not dug then
          in_rock = in_rock + floor_1.get_pollution({chunk.x * 32 + 16, chunk.y * 32 + 16})
        end
      end
    end
    local function absorbs(tile)
      return ((prototypes.tile[tile].absorptions_per_second or {}).pollution or 0) > 0
    end
    check("underground absorbs no pollution: not the rock, not the tunnels' ground",
      not absorbs("out-of-map") and not absorbs("ttc-floor-1-ground") and not absorbs("ttc-floor-5-ground")
      and absorbs("dirt-7"), serpent.line({prototypes.tile["out-of-map"].absorptions_per_second,
        prototypes.tile["ttc-floor-1-ground"].absorptions_per_second, prototypes.tile["dirt-7"].absorptions_per_second}))
    -- At most what spread since the last pull, a second ago.
    check("underground, pollution stays in the dug-out chunks", total > 90000 and in_rock < total * 0.02,
      {in_rock = in_rock, total = total})
  elseif tick == 21250 then
    -- The surface is radioactive (runtime/radiation.lua).
    local nauvis = game.surfaces.nauvis
    check("the surface is radioactive, the floors not", nauvis.get_property("ttc-radiation") == 1
      and game.surfaces["ttc-floor-1"].get_property("ttc-radiation") == 0)
    local spot = nauvis.find_non_colliding_position("character", {0, -150}, 50, 1)
    local body = nauvis.create_entity({name = "character", position = spot, force = "player"})
    local armor = body.get_inventory(defines.inventory.character_armor)
    local bare = remote.call("to-the-core", "expose_to_radiation", body)
    armor.insert({name = "ttc-radiation-shielding", count = 1})
    local shielded = remote.call("to-the-core", "expose_to_radiation", body)
    local worn = armor[1].valid_for_read and armor[1].health
    armor[1].health = 0.001
    remote.call("to-the-core", "expose_to_radiation", body)
    local gone = armor.is_empty()
    armor.insert({name = "light-armor", count = 1})
    local light = remote.call("to-the-core", "expose_to_radiation", body)
    -- Dealt every 2 s: 4 health.
    check("radiation: 2 health a second, 80% less in the shielding, 40% in light armor",
      math.abs(bare - 4) < 1e-6 and math.abs(shielded - 0.8) < 1e-6 and math.abs(light - 2.4) < 1e-6,
      {bare, shielded, light})
    check("shielding wears out in 360 s on the surface, then falls apart",
      worn and math.abs(worn - (1 - 2 / 360)) < 1e-4 and gone, {worn, gone})
    body.destroy()
    -- What a player builds there stays; what isn't made for the surface
    -- slowly breaks. Turrets, walls and gates are, to defend it.
    local furnace_spot = nauvis.find_non_colliding_position("stone-furnace", {10, -150}, 50, 1)
    local furnace = nauvis.create_entity({name = "stone-furnace", position = furnace_spot, force = "player"})
    local harmed = remote.call("to-the-core", "built_on_surface", furnace)
    local belt_spot = nauvis.find_non_colliding_position("transport-belt", {20, -150}, 50, 1)
    local belt = nauvis.create_entity({name = "transport-belt", position = belt_spot, force = "player"})
    local kept = not remote.call("to-the-core", "built_on_surface", belt) and belt.valid
    local defences = {}
    for i, name in ipairs({"gun-turret", "stone-wall", "gate", "radar"}) do
      local spot = nauvis.find_non_colliding_position(name, {30 + i * 5, -150}, 50, 1)
      local built = nauvis.create_entity({name = name, position = spot, force = "player"})
      defences[name] = built and not remote.call("to-the-core", "built_on_surface", built)
    end
    local belt_health = belt.health
    local furnace_health = furnace.health
    remote.call("to-the-core", "irradiate_buildings")
    -- Dealt every 2 s: 2 health.
    local furnace_lost = furnace_health - furnace.health
    tunnel.open_area(S, {x = 300, y = 300}, {x = 302, y = 302}, "dirt-7")
    local below = S.create_entity({name = "stone-furnace", position = {301, 301}, force = "player"})
    local fine_below = not remote.call("to-the-core", "built_on_surface", below) and below.valid
    -- A rocket silo: on the surface yes, below no (it needs open sky).
    local silo_spot = nauvis.find_non_colliding_position("rocket-silo", {0, -200}, 80, 1)
    local silo = nauvis.create_entity({name = "rocket-silo", position = silo_spot, force = "player"})
    local silo_kept = silo and not remote.call("to-the-core", "built_on_surface", silo) and silo.valid
    tunnel.open_area(S, {x = 310, y = 300}, {x = 320, y = 310}, "dirt-7")
    -- Taken down as it's built: create_entity gives nil.
    local could = S.can_place_entity({name = "rocket-silo", position = {315.5, 305.5}, force = "player"})
    S.create_entity({name = "rocket-silo", position = {315.5, 305.5}, force = "player", raise_built = true})
    local deep_silos = S.count_entities_filtered({name = "rocket-silo"})
    local given_back = S.count_entities_filtered({type = "item-entity", position = {315.5, 305.5}, radius = 6})
    check("a rocket silo can be built on the surface, not below", silo_kept and could and deep_silos == 0
      and given_back == 1, {silo_kept, could, deep_silos, given_back})
    check("on the surface a furnace stays but loses 1 health a second, a belt is unharmed; below, anything goes",
      harmed and furnace.valid and math.abs(furnace_lost - 2) < 1e-6 and kept and belt.health == belt_health
      and fine_below, {harmed, furnace_lost, kept, fine_below})
    check("turrets, walls, gates and radars stand the surface", defences["gun-turret"] and defences["stone-wall"]
      and defences["gate"] and defences["radar"], defences)
  elseif tick == 21255 then
    -- Radiation shielding equipment in an armor's grid (runtime/radiation.lua).
    local nauvis = game.surfaces.nauvis
    local function suited(armor_name, x)
      local spot = nauvis.find_non_colliding_position("character", {x, -170}, 50, 1)
      local body = nauvis.create_entity({name = "character", position = spot, force = "player"})
      local armor = body.get_inventory(defines.inventory.character_armor)
      armor.insert({name = armor_name, count = 1})
      return body, armor[1]
    end
    local passive, active = "ttc-passive-radiation-shielding", "ttc-active-radiation-shielding"
    -- Modular armor (60%) with two plates, then four (all its grid holds).
    local body, stack = suited("modular-armor", 0)
    stack.grid.put({name = passive})
    stack.grid.put({name = passive})
    local two = remote.call("to-the-core", "expose_to_radiation", body)
    local two_worn = 1 - stack.health
    stack.grid.put({name = passive})
    stack.grid.put({name = passive})
    local four = remote.call("to-the-core", "expose_to_radiation", body)
    body.destroy()
    -- Power armor MK2 (90%) with five: nothing gets through, no wear.
    body, stack = suited("power-armor-mk2", 10)
    for _ = 1, 5 do
      stack.grid.put({name = passive})
    end
    local five = remote.call("to-the-core", "expose_to_radiation", body)
    local five_health = stack.health
    body.destroy()
    -- Dealt every 2 s, 4 health bare.
    check("passive radiation shielding: 5% more kept off each, up to all of it",
      math.abs(two - 1.2) < 1e-6 and math.abs(four - 0.8) < 1e-6 and five == 0, {two, four, five})
    check("passive radiation shielding: armor wears 20% slower each, not at all with five",
      math.abs(two_worn - 2 / 360 * 0.6) < 1e-6 and five_health == 1, {two_worn, five_health})
    -- An active shield: nothing without power, everything with it.
    body, stack = suited("modular-armor", 20)
    local shield = stack.grid.put({name = active})
    local unpowered = remote.call("to-the-core", "expose_to_radiation", body)
    local unpowered_health = stack.health
    shield.energy = shield.max_energy
    local powered = remote.call("to-the-core", "expose_to_radiation", body)
    local drawn = shield.max_energy - shield.energy
    check("active radiation shielding: none unpowered, all of it powered, 50 kW drawn",
      math.abs(unpowered - 1.6) < 1e-6 and unpowered_health < 1 and powered == 0
      and stack.health == unpowered_health and math.abs(drawn - 100000) < 1,
      {unpowered, powered, unpowered_health, stack.health, drawn})
    body.destroy()
    -- The grid charges it, here from a battery.
    body, stack = suited("power-armor-mk2", 30)
    local battery = stack.grid.put({name = "battery-mk2-equipment"})
    battery.energy = battery.max_energy
    shield_test = {body = body, shield = stack.grid.put({name = active})}
  elseif tick == 21275 then
    local charged = shield_test.shield.valid and shield_test.shield.energy
    check("an active radiation shield charges from its grid", charged and charged > 0, charged)
    shield_test.body.destroy()
  elseif tick == 21210 then
    local force = game.forces.player
    check("a counted goal finishes once met", force.technologies["ttc-firearms"].researched
      and force.recipes["light-armor"].enabled and force.current_research == nil)
  elseif tick == 21212 then
    -- A kill goal (50 enemies): its prerequisites done, chosen.
    local force = game.forces.player
    local technology = force.technologies["physical-projectile-damage-1"]
    for _, prerequisite in pairs(technology.prerequisites) do
      prerequisite.researched = true
    end
    force.research_queue = {"physical-projectile-damage-1"}
  elseif tick == 21245 then
    -- Biters count; trees don't.
    local kills = game.forces.player.get_kill_count_statistics(game.surfaces.nauvis)
    kills.on_flow("small-biter", 30)
    kills.on_flow("tree-01", 40)
  elseif tick == 21310 then
    local force = game.forces.player
    check("a kill goal counts enemies killed while it's chosen, not trees",
      remote.call("to-the-core", "milestone_progress", force.index, "physical-projectile-damage-1") == 30
      and not force.technologies["physical-projectile-damage-1"].researched,
      remote.call("to-the-core", "milestone_progress", force.index, "physical-projectile-damage-1"))
    force.get_kill_count_statistics(game.surfaces.nauvis).on_flow("small-biter", 20)
  elseif tick == 21370 then
    check("a kill goal finishes once met", game.forces.player.technologies["physical-projectile-damage-1"].researched)
    -- A goal of two items (1000 iron plates and 200 copper plates): chosen,
    -- more than enough of one made, too little of the other.
    local force = game.forces.player
    for _, prerequisite in pairs(force.technologies["ttc-ore-grinding"].prerequisites) do
      prerequisite.researched = true
    end
    force.research_queue = {"ttc-ore-grinding"}
  elseif tick == 21372 then
    local statistics = game.forces.player.get_item_production_statistics(game.surfaces.nauvis)
    statistics.on_flow("iron-plate", 1500)
    statistics.on_flow("copper-plate", 100)
  elseif tick == 21440 then
    local force = game.forces.player
    check("a goal of two items counts each up to its own amount, and waits for both",
      remote.call("to-the-core", "milestone_progress", force.index, "ttc-ore-grinding") == 1100
      and not force.technologies["ttc-ore-grinding"].researched
      and math.abs(force.research_progress - 1100 / 1200) < 0.01,
      {remote.call("to-the-core", "milestone_progress", force.index, "ttc-ore-grinding"), force.research_progress})
    force.get_item_production_statistics(game.surfaces.nauvis).on_flow("copper-plate", 100)
  elseif tick == 21510 then
    local force = game.forces.player
    check("a goal of two items finishes once both are met, unlocking ore grinding",
      force.technologies["ttc-ore-grinding"].researched and force.recipes["ttc-grind-iron-ore"].enabled
      and force.recipes["ttc-grind-copper-ore"].enabled)
  elseif tick == 21380 then
    -- Floor 6: caverns, magma and gas; and each deep floor's evolution.
    local enemy = game.forces.enemy
    local deep_6 = game.surfaces[remote.call("to-the-core", "floor_surface", 6)]
    local deep_5 = game.surfaces[remote.call("to-the-core", "floor_surface", 5)]
    check("floors 5 and 6 start at evolution 0.55 and 0.85",
      math.abs(enemy.get_evolution_factor(deep_5) - 0.55) < 0.01
      and math.abs(enemy.get_evolution_factor(deep_6) - 0.85) < 0.01
      and enemy.get_evolution_factor(game.surfaces.nauvis) < 0.5,
      {enemy.get_evolution_factor(deep_5), enemy.get_evolution_factor(deep_6)})
    local found = {}
    for x = -300, 300, 2 do
      for y = -300, 300, 2 do
        local name = remote.call("to-the-core", "vein_at", deep_6.index, {x = x + 0.5, y = y + 0.5})
        if name and not found[name] then
          found[name] = {x = x + 0.5, y = y + 0.5}
        end
      end
    end
    deep_test = {surface = deep_6, found = found}
    check("floor 6 hides caverns, magma pockets and gas fissures", found["ttc-cavern"] and found["ttc-magma"]
      and found["ttc-gas"] and found["iron-ore"], found)
    if found["ttc-cavern"] then
      remote.call("to-the-core", "break_rock", deep_6.index, {found["ttc-cavern"]})
      local around = {{found["ttc-cavern"].x - 20, found["ttc-cavern"].y - 20},
        {found["ttc-cavern"].x + 20, found["ttc-cavern"].y + 20}}
      local open = deep_6.count_tiles_filtered({area = around, name = "ttc-floor-6-ground"})
      local nests = deep_6.count_entities_filtered({area = around, type = "unit-spawner", force = "enemy"})
      local worms = deep_6.count_entities_filtered({area = around, name = "big-worm-turret", force = "enemy"})
      check("breaking into a cavern opens all of it, nests and big worms waking", open > 30 and nests > 0
        and worms > 0, {open = open, nests = nests, worms = worms})
    end
    if found["ttc-magma"] then
      local spot = found["ttc-magma"]
      remote.call("to-the-core", "break_rock", deep_6.index, {spot})
      local magma = deep_6.find_tiles_filtered({area = {{spot.x - 12, spot.y - 12}, {spot.x + 12, spot.y + 12}},
        name = "ttc-magma"})
      local tap_at
      for _, tile in ipairs(magma) do
        local center = {x = tile.position.x + 0.5, y = tile.position.y + 0.5}
        if not tap_at and deep_6.can_place_entity({name = "ttc-magma-tap", position = center, force = "player"}) then
          tap_at = center
        end
      end
      -- Some dug-out ground away from the pocket, to try the tap on.
      local ground = {x = spot.x + 40, y = spot.y}
      tunnel.open_area(deep_6, {x = ground.x - 2, y = ground.y - 2}, {x = ground.x + 2, y = ground.y + 2},
        "ttc-floor-6-ground")
      check("a magma pocket fills with magma, which only a magma tap stands on", #magma > 4 and tap_at ~= nil
        and not deep_6.can_place_entity({name = "ttc-magma-tap", force = "player", position = ground})
        and not deep_6.can_place_entity({name = "ttc-mk2-bore", force = "player", position = magma[1].position}),
        {magma = #magma, tap = tap_at})
      if tap_at then
        deep_test.tap = deep_6.create_entity({name = "ttc-magma-tap", position = tap_at, force = "player"})
      end
    end
    if found["ttc-gas"] then
      remote.call("to-the-core", "break_rock", deep_6.index, {found["ttc-gas"]})
      deep_test.fissure = deep_6.find_entities_filtered({name = "ttc-gas-fissure",
        area = {{found["ttc-gas"].x - 1, found["ttc-gas"].y - 1}, {found["ttc-gas"].x + 1, found["ttc-gas"].y + 1}}})[1]
      check("breaking into a gas vein leaves a gas fissure", deep_test.fissure ~= nil)
      if deep_test.fissure then
        deep_test.pollution = deep_6.get_pollution(deep_test.fissure.position)
      end
    end
  elseif tick == 21450 then
    -- A core drill digs its shaft a tile at a time from the middle out
    -- (shared/shaft.lua `dig_order`), each a hole once through, and a core
    -- drill built over a shaft hole drills mostly dug only finishes it.
    local floor_1 = game.surfaces[remote.call("to-the-core", "floor_surface", 1)]
    local floor_2 = game.surfaces[remote.call("to-the-core", "floor_surface", 2)]
    local order = {{0, 0}, {0, -1}, {1, -1}, {1, 0}, {1, 1}, {0, 1}, {-1, 1}, {-1, 0}, {-1, -1},
      {0, -2}, {1, -2}, {2, -1}, {2, 0}, {2, 1}, {1, 2}, {0, 2}, {-1, 2}, {-2, 1}, {-2, 0}, {-2, -1}, {-1, -2}}
    tile_test = {floor_1 = floor_1, floor_2 = floor_2, fresh = {x = 900, y = 700}, finish = {x = 940, y = 700}}
    for _, centre in ipairs({tile_test.fresh, tile_test.finish}) do
      local rock = {}
      for dx = -3, 3 do
        for dy = -3, 3 do
          rock[#rock + 1] = {x = centre.x + dx + 0.5, y = centre.y + dy + 0.5}
        end
      end
      remote.call("to-the-core", "break_rock", floor_1.index, rock)
    end
    -- All but the last three of the second shaft's tiles holed (as hole
    -- drills would, the rock under them dug out).
    local below, above = {}, {}
    for index = 1, #order - 3 do
      local x, y = tile_test.finish.x + order[index][1], tile_test.finish.y + order[index][2]
      below[#below + 1] = {x = x + 0.5, y = y + 0.5}
      above[#above + 1] = {x, y}
    end
    remote.call("to-the-core", "break_rock", floor_2.index, below)
    tile_test.holed = remote.call("to-the-core", "open_holes", floor_1.index, above)
    local spot = {tile_test.finish.x + 0.5, tile_test.finish.y + 0.5}
    tile_test.placeable = floor_1.can_place_entity({name = "ttc-core-drill", position = spot,
      direction = defines.direction.east, force = "player"})
    for _, centre in ipairs({tile_test.fresh, tile_test.finish}) do
      local drill = floor_1.create_entity({name = "ttc-core-drill", position = {centre.x + 0.5, centre.y + 0.5},
        direction = defines.direction.east, force = "player", raise_built = true})
      drill.insert({name = "ttc-reinforced-drill-head", count = 2})
      drill.get_fuel_inventory().insert({name = "coal", count = 20})
      centre.drill = drill
    end
  elseif tick == 21530 and tile_test then
    -- About a second's digging, ~180 hits: the middle tile (95) through,
    -- the next one under way, the outer ring untouched.
    local floor_1, floor_2, centre = tile_test.floor_1, tile_test.floor_2, tile_test.fresh
    local function is_hole(dx, dy)
      return floor_1.get_tile(centre.x + dx, centre.y + dy).name == "ttc-hole"
    end
    local next_hits = remote.call("to-the-core", "hole_tile_hits", floor_1.index, {x = centre.x, y = centre.y - 1})
    local outer_hits = remote.call("to-the-core", "hole_tile_hits", floor_1.index, {x = centre.x, y = centre.y - 2})
    local dug_below = floor_2.get_tile(centre.x, centre.y).name
    check("a core drill digs its shaft a tile at a time from the middle: a hole once through, dug out below",
      is_hole(0, 0) and not is_hole(0, -1) and not is_hole(0, -2) and next_hits > 0 and outer_hits == 0
      and dug_below ~= "out-of-map" and centre.drill.valid,
      {is_hole(0, 0), is_hole(0, -1), next_hits, outer_hits, dug_below})
  elseif tick == 21650 and tile_test then
    local centre = tile_test.finish
    local arrived = tile_test.floor_2.find_entity("ttc-core-drill", {centre.x + 0.5, centre.y + 0.5})
    check("a core drill goes over holes hole drills left in its shaft, digs only the rest and breaks through",
      tile_test.holed == 18 and tile_test.placeable and arrived ~= nil and not centre.drill.valid,
      {tile_test.holed, tile_test.placeable, arrived ~= nil, centre.drill.valid})
  elseif tick == 21419 and deep_test and deep_test.fissure then
    local surface, fissure = deep_test.surface, deep_test.fissure
    local now = surface.get_pollution(fissure.position)
    check("an uncapped gas fissure seeps pollution", now > deep_test.pollution + 1, {deep_test.pollution, now})
    deep_test.extractor = surface.create_entity({name = "ttc-gas-extractor", position = fissure.position,
      force = "player"})
    deep_test.pollution = surface.get_pollution(fissure.position)
  elseif tick == 21490 and deep_test then
    if deep_test.fissure then
      local now = deep_test.surface.get_pollution(deep_test.fissure.position)
      check("a gas extractor caps the fissure: no more pollution, petroleum gas instead",
        deep_test.extractor and deep_test.extractor.valid and now <= deep_test.pollution + 0.01
        and deep_test.extractor.mining_target == deep_test.fissure
        and deep_test.fissure.prototype.mineable_properties.products[1].name == "petroleum-gas",
        {deep_test.pollution, now})
    end
    -- 20 MW into the 10 MJ a degree a nuclear reactor holds: 2 °C a second.
    check("a magma tap heats up for nothing", deep_test.tap and deep_test.tap.valid and deep_test.tap.temperature > 16,
      deep_test.tap and deep_test.tap.valid and deep_test.tap.temperature)
  elseif tick == 21500 then
    -- The shafts' stairs are ordinary stairs now: either end lost, the pair
    -- goes, and the pit's fence behind each end. The surface pit's flight
    -- down on its north rim (shaft 1: "ns"); then, on floor 1, the flight up
    -- on its south rim, whose flight down is the surface pit's other one.
    local nauvis = game.surfaces.nauvis
    local floor_1 = game.surfaces[remote.call("to-the-core", "floor_surface", 1)]
    local north = {x = drill_position.x, y = drill_position.y - 2}
    local south = {x = drill_position.x, y = drill_position.y + 2}
    local down = nauvis.find_entity("ttc-stairs", north)
    pit_test = {
      down_kind = down and {down.minable_flag, down.destructible, down.prototype.is_military_target},
      rails_before = nauvis.count_entities_filtered({name = {"ttc-stairs-rail-h", "ttc-stairs-rail-v"}, position = drill_position, radius = 3}),
      floor_rails_before = floor_1.count_entities_filtered({name = {"ttc-stairs-rail-h", "ttc-stairs-rail-v"}, position = drill_position, radius = 3})
    }
    if down then
      down.die()
    end
    pit_test.partner_left = floor_1.find_entity("ttc-stairs-up", north) ~= nil
    -- Built back by a player: the partner below goes over floor 1's pit
    -- arm, holes now its stairs are gone.
    pit_test.can_rebuild = nauvis.can_place_entity({name = "ttc-stairs", position = north,
      direction = defines.direction.east, force = "player", build_check_type = defines.build_check_type.manual})
    local rebuilt = nauvis.create_entity({name = "ttc-stairs", position = north, direction = defines.direction.east,
      force = "player", raise_built = true})
    local rebuilt_up = floor_1.find_entity("ttc-stairs-up", north)
    pit_test.rebuilt = rebuilt and rebuilt.valid and rebuilt_up ~= nil
      and floor_1.get_tile(north.x - 1, north.y).name == "ttc-stairwell"
    pit_test.up_minable = rebuilt_up and rebuilt_up.minable_flag
    if rebuilt and rebuilt.valid then
      rebuilt.die()
    end
    pit_test.north_rails = nauvis.count_entities_filtered({name = {"ttc-stairs-rail-h", "ttc-stairs-rail-v"},
      position = {drill_position.x, drill_position.y - 1.5}, radius = 1.1})
    pit_test.hole_again = nauvis.get_tile(drill_position.x - 1, drill_position.y - 2).name
    local up = floor_1.find_entity("ttc-stairs-up", south)
    pit_test.up_destructible = up and up.destructible
    if up then
      up.die()
    end
    pit_test.south_down_left = nauvis.find_entity("ttc-stairs", south) ~= nil
    pit_test.floor_rails_after = floor_1.count_entities_filtered({name = {"ttc-stairs-rail-h", "ttc-stairs-rail-v"}, position = drill_position,
      radius = 3})
    pit_test.rails_after = nauvis.count_entities_filtered({name = {"ttc-stairs-rail-h", "ttc-stairs-rail-v"}, position = drill_position, radius = 3})
    -- Stairs built from below (stranded on floor 2): the flight up there,
    -- the flight down on floor 1 over holes it breaks through; under rock
    -- above, refused.
    local stranded_floor = game.surfaces[remote.call("to-the-core", "floor_surface", 2)]
    local up_spot = {x = 820.5, y = 600.5}
    tunnel.open_area(stranded_floor, {x = 816, y = 596}, {x = 824, y = 604}, "ttc-floor-2-ground")
    tunnel.open_area(floor_1, {x = 816, y = 596}, {x = 824, y = 604}, "ttc-floor-1-ground")
    remote.call("to-the-core", "open_holes", floor_1.index, {{819, 600}, {820, 600}, {821, 600}})
    local placed_up = stranded_floor.create_entity({name = "ttc-stairs", position = up_spot, direction = defines.direction.east,
      force = "player"})
    local kept = remote.call("to-the-core", "build_stairs_up", placed_up)
    local flights_down, problems_down = stairs_problems(floor_1, up_spot, 1)
    local flights_up, problems_up = stairs_problems(stranded_floor, up_spot, 1)
    local rock_spot = {x = 820.5, y = 640.5}
    tunnel.open_area(stranded_floor, {x = 816, y = 636}, {x = 824, y = 644}, "ttc-floor-2-ground")
    local under_rock = stranded_floor.create_entity({name = "ttc-stairs", position = rock_spot,
      direction = defines.direction.east, force = "player"})
    local rock_kept = remote.call("to-the-core", "build_stairs_up", under_rock)
    pit_test.from_below = {kept = kept, flights = {flights_down, flights_up}, problems = {problems_down, problems_up},
      stairwell = floor_1.get_tile(819, 600).name,
      rock_kept = rock_kept, new_rail = 0, rock_stairs = stranded_floor.count_entities_filtered({name = {"ttc-stairs", "ttc-stairs-up"},
        position = rock_spot, radius = 2})}
    -- A hole opened beside them: a rail on that edge.
    remote.call("to-the-core", "open_holes", floor_1.index, {{820, 601}})
    pit_test.from_below.new_rail = floor_1.count_entities_filtered({name = "ttc-stairs-rail-h",
      position = {820.5, 601}, radius = 0.1})
    -- A core drill may go in the silo's reserved shaft (floor 2's, under
    -- the stake): it can dig part of it.
    local floor_2 = game.surfaces[remote.call("to-the-core", "floor_surface", 2)]
    local placed = floor_2.create_entity({name = "ttc-core-drill", position = {640.5, 600.5}, force = "player"})
    pit_test.drill_in_silo = remote.call("to-the-core", "build_as_player", placed) and placed.valid
    if placed.valid then
      placed.destroy({raise_destroy = true})
    end
    -- A platform can push a core drill, on any floor (here floor 5, with
    -- floors below), its loaders coming along: on mobile floor, a pusher
    -- behind it.
    local deep_5 = game.surfaces[remote.call("to-the-core", "floor_surface", 5)]
    local spot = {x = 300.5, y = -400.5}
    tunnel.open_area(deep_5, {x = 297, y = -405}, {x = 303, y = -394}, "ttc-floor-5-ground")
    local platform = {}
    for x = 299, 301 do
      for y = -404, -399 do
        platform[#platform + 1] = {name = "ttc-mobile-floor", position = {x, y}}
      end
    end
    deep_5.set_tiles(platform)
    pit_test.deep_drill = deep_5.create_entity({name = "ttc-core-drill", position = spot, force = "player",
      raise_built = true})
    remote.call("to-the-core", "set_core_drill_options", pit_test.deep_drill.unit_number, {use_loaders = true})
    pit_test.deep_surface, pit_test.deep_spot = deep_5, spot
    -- A stake over holes already there (as a core drill's pit) doesn't lock
    -- its silo: another force, on another spot.
    local pit_force = game.create_force("silo-pit-test")
    remote.call("to-the-core", "set_veins", false)
    tunnel.open_area(floor_1, {x = 758, y = 598}, {x = 763, y = 603}, "ttc-floor-1-ground")
    remote.call("to-the-core", "open_holes", nauvis.index, {{760, 600}, {761, 600}, {760, 601}})
    pit_test.pit_stake = nauvis.create_entity({name = "ttc-silo-stake", position = {760.5, 600.5}, force = pit_force,
      raise_built = true})
    remote.call("to-the-core", "set_veins", true)
    pit_test.pit_force = pit_force.index
  elseif tick == 21600 then
    -- Endless mining productivity: 100000 uranium ore for level 4, twice as
    -- much for each level after.
    local force = game.forces.player
    local technology = force.technologies["mining-productivity-4"]
    for _, prerequisite in pairs(technology.prerequisites) do
      prerequisite.researched = true
    end
    endless_test = {bonus = force.mining_drill_productivity_bonus, level = technology.level}
    force.research_queue = {"mining-productivity-4"}
  elseif tick == 21602 then
    game.forces.player.get_item_production_statistics(game.surfaces.nauvis).on_flow("uranium-ore", 100000)
  elseif tick == 21670 then
    local force = game.forces.player
    local technology = force.technologies["mining-productivity-4"]
    check("endless mining productivity: a level done goes on to the next, its bonus given",
      endless_test.level == 4 and technology.level == 5 and not technology.researched
      and math.abs(force.mining_drill_productivity_bonus - endless_test.bonus - 0.1) < 1e-6,
      {technology.level, technology.researched, force.mining_drill_productivity_bonus, endless_test.bonus})
    force.research_queue = {"mining-productivity-4"}
  elseif tick == 21672 then
    game.forces.player.get_item_production_statistics(game.surfaces.nauvis).on_flow("uranium-ore", 150000)
  elseif tick == 21740 then
    local force = game.forces.player
    local technology = force.technologies["mining-productivity-4"]
    check("the next level takes twice the uranium ore",
      technology.level == 5 and math.abs(force.research_progress - 0.75) < 0.01,
      {technology.level, force.research_progress})
    force.get_item_production_statistics(game.surfaces.nauvis).on_flow("uranium-ore", 50000)
  elseif tick == 21810 then
    check("and is done once it's met", game.forces.player.technologies["mining-productivity-4"].level == 6,
      game.forces.player.technologies["mining-productivity-4"].level)
  elseif tick == 21560 and pit_test then
    pit_test.loaders_before = pit_test.deep_surface.count_entities_filtered({name = "ttc-fast-loader",
      position = pit_test.deep_spot, radius = 3.5})
    pit_test.pusher = pusher_at(pit_test.deep_surface, {300.5, -403.5}, defines.direction.south)
  elseif tick == 21900 and pit_test then
    check("a shaft's stairs are ordinary stairs: picked up or destroyed (biters go for them), the pair goes",
      pit_test.down_kind and pit_test.down_kind[1] and pit_test.down_kind[2] and pit_test.down_kind[3]
      and pit_test.up_destructible and not pit_test.partner_left and not pit_test.south_down_left
      and pit_test.hole_again == "ttc-hole", pit_test)
    local from_below = pit_test.from_below
    check("stairs built from below lead up to three holes above; refused without them",
      from_below.kept and from_below.flights[1] == 1 and from_below.flights[2] == 1 and #from_below.problems[1] == 0
      and #from_below.problems[2] == 0 and from_below.stairwell == "ttc-stairwell" and from_below.rock_kept == false
      and from_below.rock_stairs == 0, from_below)
    local up_mined = prototypes.entity["ttc-stairs-up"].mineable_properties
    check("stairs taken from a pit can be built back, over the pit's arm below too; either end picks them up",
      pit_test.can_rebuild and pit_test.rebuilt and pit_test.up_minable and up_mined.minable
      and up_mined.products[1].name == "ttc-stairs",
      {pit_test.can_rebuild, pit_test.rebuilt, pit_test.up_minable})
    check("stairs' rails go with them; where they stood, their neighbours' rails",
      pit_test.rails_before == 6 and pit_test.north_rails == 0 and pit_test.rails_after == 0
      and pit_test.floor_rails_before == 12 and pit_test.floor_rails_after == 6
      and pit_test.from_below.new_rail == 1, pit_test)
    local plans = prototypes.technology["ttc-core-drill-plans"]
    local plans_trigger = research_trigger("ttc-core-drill-plans")
    check("the core drill plans rebuild a lost core drill, from floor 2's iron",
      plans.prerequisites["ttc-first-iron"] ~= nil and plans_trigger.type == "craft-item"
      and plans_trigger.item.name == "iron-plate" and plans.effects[1].recipe == "ttc-core-drill"
      and not prototypes.entity["ttc-core-drill"].mineable_properties.minable, plans_trigger)
    local pushed = pit_test.deep_drill
    local loaders_after = pushed.valid and pit_test.deep_surface.count_entities_filtered({name = "ttc-fast-loader",
      position = pushed.position, radius = 3.5})
    check("platforms can push a core drill on any floor, its loaders coming along",
      pushed.valid and pushed.position.y > pit_test.deep_spot.y + 0.5 and pit_test.loaders_before == 2
      and loaders_after == 2,
      {pushed.valid and pushed.position, pit_test.loaders_before, loaders_after,
        pit_test.pusher.valid and pit_test.pusher.custom_status})
    local pit_silo = remote.call("to-the-core", "silo", pit_test.pit_force)
    check("a core drill may stand in the silo's shaft, and a stake over a pit already there doesn't lock",
      pit_test.drill_in_silo == true and pit_silo and not pit_silo.locked and pit_silo.stories[1].holes == 3
      and pit_silo.stories[1].holes_total == 69, {pit_test.drill_in_silo, pit_silo})
    local nauvis = game.surfaces.nauvis
    check("the silo's section stands on the round shaft: its 7x7 and four rims",
      nauvis.count_entities_filtered({name = {"ttc-silo-rim-ns", "ttc-silo-rim-we"}, position = {640.5, 600.5},
        radius = 4.5}) == 4)
  end
end)
