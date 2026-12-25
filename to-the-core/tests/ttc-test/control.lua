-- Engine test for To the Core, run by tests/run.sh. Logs "TTC ..." lines;
-- checks print PASS/FAIL.
local tunnel = require("__to-the-core__/runtime/tunnel")
local layer_configs = require("__to-the-core__/shared/layers")
local wall_config = require("__to-the-core__/shared/tunnel")

local function L(...)
  local n = select("#", ...)
  local t = {...}
  for i = 1, n do
    local v = t[i]
    t[i] = type(v) == "table" and serpent.line(v) or tostring(v)
  end
  log("TTC " .. table.concat(t, " "))
end

-- The floor whose arrival technology unlocks a recipe, if any.
local function unlocked_on_floor(recipe)
  for floor = 1, 6 do
    for _, effect in ipairs(prototypes.technology["ttc-reach-floor-" .. floor].effects) do
      if effect.type == "unlock-recipe" and effect.recipe == recipe then
        return floor
      end
    end
  end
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
local last_tick = 21495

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
  end
  return {type = "scripted", trigger_description = {"ttc-trigger.discover", "[item=" .. goal.name .. "]"}}
end

local S, B, D, M, W, C, chute, pipe, stray, combinator, reinforced, obstacle, V, vein_tile
local crusher, crush_tile
local mud_mk3
local hole_test
local fed_loader, fed_plates, fluid_drill, vent, vent_spot, air_exchanger, air_discharge, air_pump, drill_reader,
  pocket_egg_spot, chest_egg_spot
local vein_drops = {}
local stocker_wear, stocker, stocker_x, platform_pusher, platform_chest, platform_belt, platform_inserter
local lane_bore, lane_x, lane_belts = nil, 211, 0
local picky_tile, picky, wall_shy, arrival_spare, lone_pusher
-- The surface core drill's head wear just before it broke through, when it
-- arrived below, and the arrived drill's wear on its first update there.
local departing_wear, arrival_tick, arrival_wear
-- A bore with its output full, one fed only by belt, and one of another force.
local blocked_bore, blocked_wear, fed_bore, rival_bore, crumbly_bore, from_below_pipe
-- Two winnowers handing dust on, and a chest beside them.
local pass_source, pass_target, pass_chest, pass_inserter
local refused_chest, wire_pole, travelling_pole, belt_wire_source, built_pole_source
local stuck_pusher, paired_pusher, paired_digging, paired_idle
local deep_test
local pulse_turner, pulse_marker, pulser, crowded_turner, crowded_marker, bystander, turner, stuck_turner, stuck_chest, lost_turner, signal_turner, signal_turns, turned_builder_inserter, dropped_plan_spot, landing_pusher, chest_pusher, headless_bore, soft_bore, wide_label, regrown_bore, regrown_label, regrown_x, flip_bore, crowded_bore, crowded_chest, uranium_bore, wide_bore, half_bore, rock_grinder, hole, stray_hole, lift, lift_pump, hot_mk2, hot_mk3, egg_chest, beside, grinder, winnower, T, pulses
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

script.on_event(defines.events.on_tick, function(event)
  local tick = event.tick
  if tick == last_tick then
    helpers.write_file(results_file, "DONE\n", true)
  end
  -- Keep the first Mk3 cooled while it digs; from tick 589 on its use is
  -- measured.
  if C and C.valid and tick > 300 and tick < 590 then
    C.set_fluid(1, {name = "ttc-coolant", amount = 200})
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
    -- No heads of its own: they come down a belt into its input loader.
    fed_bore = S.create_entity({name = "ttc-mk2-bore", position = spot(-36), direction = east, force = "player",
      raise_built = true})
    for _, loader in pairs(S.find_entities_filtered({name = "ttc-loader", position = fed_bore.position, radius = 3})) do
      if loader.loader_type == "input" then
        local belt = S.create_entity({name = "transport-belt", position = {loader.position.x - 1, loader.position.y},
          direction = east, force = "player"})
        for lane = 1, 2 do
          belt.get_transport_line(lane).insert_at_back({name = "ttc-clay-drill-head", count = 1})
        end
      end
    end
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
    -- link of its own, and it turns.
    local top_connections = raised_pipe.get_fluid_box_pipe_connections(1)
    local facing = raised_pipe.direction
    local turned = raised_pipe.rotate()
    check("a floor pipe's top end is a pipe-to-ground: one side, no underground link, and it turns",
      raised_pipe.type == "pipe-to-ground" and #top_connections == 1
        and top_connections[1].connection_type == "normal" and turned and raised_pipe.direction ~= facing,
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
    local fed_label = fed_bore.custom_status and fed_bore.custom_status.label
    check("a bore fed by belt takes its drill heads in and digs", fed_bore.is_crafting()
      and fed_label and fed_label[1] == "ttc-status.digging", {fed_bore.is_crafting(), fed_label})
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
  end
  -- Four belts for the lane bore's supply lane, one at a time.
  if lane_bore and lane_belts < 4 and tick % 20 == 0 then
    local loader = S.find_entity("ttc-loader", {lane_bore.position.x - 1.5, 84.5})
    if loader and loader.get_transport_line(1).insert_at_back({name = "transport-belt", count = 1}) then
      lane_belts = lane_belts + 1
    end
  end
  if lane_bore and lane_bore.valid and tick % 20 == 0 then
    lane_bore.get_output_inventory().clear()
  end
  if T and T.valid and T.get_signal({type = "virtual", name = "signal-check"},
    defines.wire_connector_id.circuit_red) > 0 then
    pulses = pulses + 1
  end
  if tick == 1 then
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
    -- Whatever is built where the pit and its stairs open up gets destroyed.
    obstacle = game.surfaces.nauvis.create_entity({name = "wooden-chest", position = {drill_position.x - 3, drill_position.y}, force = "player"})

    local unfired = prototypes.recipe["ttc-dig-unfired_clay"]
    check("an unfired clay head digs once, at one hit a second", unfired and game.forces.player.recipes["ttc-dig-unfired_clay"].enabled
      and unfired.ingredients[1].name == "ttc-unfired-clay-drill-head" and unfired.energy == 1
      and prototypes.recipe["ttc-shaft-unfired_clay"] ~= nil, unfired and unfired.energy)
    check("a bore takes any drill head from the start", game.forces.player.recipes["ttc-dig-clay"].enabled
      and game.forces.player.recipes["ttc-dig-reinforced"].enabled)
    check("iron drill heads are not craftable before iron is found",
      not game.forces.player.recipes["ttc-iron-drill-head"].enabled)

    -- A second bore on the origin platform, never given belts: wooden heads
    -- last 10 hits, so a 20-hit clay face (two tiles) takes two of them.
    W = S.create_entity({name = "ttc-mk1-bore", position = {6, 0}, direction = east, force = "player", raise_built = true})
    W.insert({name = "wood", count = 20})
    W.insert({name = "ttc-wooden-drill-head", count = 2})
    pusher_at(S, {4.5, 0.5})

    -- A Mk3 on the origin platform's west edge, with heads and fuel but no
    -- water yet.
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
    -- A pusher where its loader would be, and a wire that should stay on.
    remote.call("to-the-core", "set_bore_options", B.unit_number, {use_loaders = false})
    pusher_at(S, {27.5, 0.5})
    combinator = S.create_entity({name = "constant-combinator", position = {26.5, -2.5}, force = "player"})
    combinator.get_wire_connector(defines.wire_connector_id.circuit_green, true)
      .connect_to(B.get_wire_connector(defines.wire_connector_id.circuit_green, true))
    snap("start")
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
      check("Mk3 waits for coolant", C.custom_status and C.custom_status.label[1] == "ttc-status.needs-coolant",
        C.custom_status and serpent.line(C.custom_status.label))
      C.set_fluid(1, {name = "ttc-coolant", amount = 200})
    end
    if tick == 600 then
      -- One or two bore updates (every 10 ticks) since the last top-up, at
      -- 100 a second: 16.7 each.
      local coolant = C.get_fluid(1)
      check("Mk3 digs using 100 coolant a second", C.custom_status and C.custom_status.label[1]:find("ttc-status.digging", 1, true)
        and coolant and coolant.amount > 200 - 33.4 and coolant.amount < 200 - 16.6,
        {coolant and coolant.amount, C.custom_status and C.custom_status.label})
      local function unlocked_by(technology)
        local recipes = {}
        for _, effect in ipairs(prototypes.technology[technology].effects) do
          recipes[effect.recipe or ""] = true
        end
        return recipes
      end
      local function inputs(name)
        local recipe = prototypes.recipe[name]
        local found = {}
        for _, ingredient in ipairs(recipe.ingredients) do
          found[ingredient.name] = ingredient.amount
        end
        return found, recipe.categories[1] == "chemistry" and recipe.products[1].name == "ttc-coolant"
          and recipe.products[1].amount == 100
      end
      local oil = unlocked_by("oil-processing")
      check("the Mk3 and petroleum coolant come with oil processing", oil["ttc-mk3-bore"]
        and oil["ttc-coolant-from-petroleum"] and unlocked_by("lubricant")["ttc-coolant-from-lubricant"]
        and prototypes.technology["ttc-mk3-bore"] == nil)
      local petroleum, petroleum_ok = inputs("ttc-coolant-from-petroleum")
      local lubricant, lubricant_ok = inputs("ttc-coolant-from-lubricant")
      check("coolant is water with a little petroleum gas or lubricant, and dust", petroleum_ok and lubricant_ok
        and petroleum.water == 100 and petroleum["petroleum-gas"] == 20 and petroleum["ttc-dust"] == 2
        and lubricant.water == 100 and lubricant.lubricant == 4 and lubricant["ttc-dust"] == 2,
        serpent.line({petroleum, lubricant}))
      -- Drill heads come floor by floor.
      local head_floors = {}
      for floor = 1, 6 do
        for recipe in pairs(unlocked_by("ttc-reach-floor-" .. floor)) do
          head_floors[recipe] = floor
        end
      end
      local clay_trigger = research_trigger("ttc-clay-drill-head")
      check("clay heads come with the first bore", clay_trigger.type == "craft-item"
        and clay_trigger.item.name == "ttc-mk1-bore" and clay_trigger.count == 1
        and unlocked_by("ttc-clay-drill-head")["ttc-clay-drill-head"]
        and unlocked_by("ttc-clay-drill-head")["ttc-unfired-clay-drill-head"], serpent.line(clay_trigger))
      check("drill heads unlock floor by floor", head_floors["ttc-clay-drill-head"] == nil
        and unlocked_by("electronics")["ttc-iron-drill-head"] and head_floors["ttc-reinforced-drill-head"] == 4
        and unlocked_by("uranium-processing")["ttc-depleted-uranium-drill-head"]
        and not unlocked_by("ttc-iron-discovery")["ttc-iron-drill-head"]
        and prototypes.technology["ttc-reinforced-drill-head"] == nil, serpent.line(head_floors))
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
    local fences = nauvis.count_entities_filtered({name = "ttc-shaft-fence-ns", position = drill_position, radius = 3})
    local corner = nauvis.get_tile(drill_position.x + 2, drill_position.y + 2).name
    local under_stairs = nauvis.get_tile(drill_position.x - 1, drill_position.y - 2).name
    local under_up = game.surfaces["ttc-floor-1"].get_tile(drill_position.x - 1, drill_position.y - 2).name
    check("the stairs up beside the core drill below stand on stairwell", under_up == "ttc-stairwell", under_up)
    check("the pit is a plus, its stairs over stairwell at two ends, fenced inside the stairs and corners",
      pit_holes == 15 and under_stairs == "ttc-stairwell" and corner ~= "ttc-hole" and corner ~= "ttc-stairwell"
      and fences == 2 and nauvis.count_entities_filtered({name = {"ttc-shaft-fence-short-ns", "ttc-shaft-fence-short-we"},
        position = drill_position, radius = 4}) == 0, {pit_holes, under_stairs, corner, fences})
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
    check("belts, inserters and arms wait for iron; the burner mining drill never comes",
      not recipes["transport-belt"].enabled and not recipes["burner-inserter"].enabled
      and not recipes["firearm-magazine"].enabled and not recipes["light-armor"].enabled
      and not recipes["stone-wall"].enabled
      and not recipes["burner-mining-drill"].enabled)
    local military_0 = prototypes.technology["ttc-firearms"]
    local walls_there = false
    for _, effect in ipairs(military_0.effects) do
      walls_there = walls_there or effect.recipe == "stone-wall"
    end
    check("military 0 brings ammunition, armour and walls; the wall technology is gone", walls_there
      and prototypes.technology["stone-wall"].hidden and #prototypes.technology["stone-wall"].effects == 0
      and prototypes.technology["gate"].prerequisites["ttc-firearms"] ~= nil)
    check("the burner inserter needs no fuel", prototypes.entity["burner-inserter"].burner_prototype == nil
      and prototypes.entity["burner-inserter"].void_energy_source_prototype ~= nil)
    check("pipes need glass", (function()
      for _, ingredient in ipairs(prototypes.recipe["pipe"].ingredients) do
        if ingredient.name == "ttc-glass" then return true end
      end
    end)())
    local bore_recipe = prototypes.recipe["ttc-mk1-bore"]
    local needs_iron = false
    for _, ingredient in ipairs(bore_recipe.ingredients) do
      needs_iron = needs_iron or ingredient.name:find("iron") ~= nil
    end
    check("tunnel bore is craftable without iron", not needs_iron)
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
      check("blades are gone", prototypes.item["ttc-blade"] == nil)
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
    check("landing is the shaft's 5x5 and two rows beyond each stairs, stairwell under the stairs up",
      open + paved == 25 + 2 * 2 * 5 and paved == 6, {open, paved})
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
    check("the shaft's stairs are a pair of stairs, 3 long, that can't be picked up", down_stairs and up_stairs
      and not down_stairs.minable_flag and not up_stairs.minable_flag and down_stairs.direction == defines.direction.east
      and up_stairs.direction == defines.direction.east
      and down_stairs.bounding_box.right_bottom.x - down_stairs.bounding_box.left_top.x > 2.8,
      down_stairs and {down_stairs.minable_flag, down_stairs.direction, down_stairs.bounding_box})
    check("nothing can be built on the stairs", not S.can_place_entity({name = "wooden-chest", position = stair, force = "player"})
      and not game.surfaces.nauvis.can_place_entity({name = "wooden-chest", position = stair_top, force = "player"}))
    check("players can still walk the stairs", S.can_place_entity({name = "character", position = stair}))

    check("the core drill takes any drill head", prototypes.recipe["ttc-shaft-wooden"] ~= nil
      and prototypes.recipe["ttc-shaft-reinforced"] ~= nil and prototypes.recipe["ttc-shaft-floor_2"] == nil)
    nauvis.request_to_generate_chunks({0, 0}, 4)
    nauvis.force_generate_chunk_requests()
    check("no ore on the starting surface", nauvis.count_entities_filtered({type = "resource"}) == 0,
      nauvis.count_entities_filtered({type = "resource"}))

    -- Stairs: shaft 1 has them along the north and south rims.
    local d = defines.direction
    local function travel(surface, dx, dy, direction)
      return remote.call("to-the-core", "travel_target", surface.index,
        {x = drill_position.x + dx, y = drill_position.y + dy}, direction)
    end
    local function lands(result, surface, dx, dy)
      return result ~= nil and result.surface_index == surface.index
        and result.position.x == drill_position.x + dx and result.position.y == drill_position.y + dy
    end
    -- Both ways the player arrives halfway along the same stairs.
    check("north stairs down: east end walking east", lands(travel(nauvis, 1, -2, d.east), S, 0, -2),
      serpent.line(travel(nauvis, 1, -2, d.east)))
    check("south stairs down: west end walking west", lands(travel(nauvis, -1, 2, d.west), S, 0, 2))
    check("no descent walking up the stairs", travel(nauvis, 1, -2, d.west) == nil)
    check("descent from the middle of the stairs", lands(travel(nauvis, 0, -2, d.east), S, 0, -2))
    check("no descent on the upper half", travel(nauvis, -1, -2, d.east) == nil)
    check("north stairs up: west end walking west", lands(travel(S, -1, -2, d.west), nauvis, 0, -2))
    check("south stairs up: east end walking east", lands(travel(S, 1, 2, d.northeast), nauvis, 0, 2))
    check("no ascent walking down the stairs", travel(S, -1, -2, d.east) == nil)
  elseif tick == 9930 then
    -- Dig out the core drill's east loader spot (checked at 10001); the
    -- loaders are off until ticked.
    tunnel.open(S, {{x = M.position.x + 3, y = M.position.y}}, "dirt-7")
    check("a core drill uses no loaders until told to",
      S.count_entities_filtered({name = "ttc-fast-loader", position = M.position, radius = 4}) == 0)
    remote.call("to-the-core", "set_core_drill_options", M.unit_number, {use_loaders = true})
    -- Science is gone: red, green, military and blue technologies unlock by
    -- progression.
    local mapped_packs = {
      ["automation-science-pack"] = true,
      ["logistic-science-pack"] = true,
      ["military-science-pack"] = true,
      ["chemical-science-pack"] = true
    }
    local left = {}
    for name, technology in pairs(prototypes.technology) do
      if not technology.hidden and technology.research_unit_ingredients then
        local mapped = #technology.research_unit_ingredients > 0
        for _, ingredient in ipairs(technology.research_unit_ingredients) do
          mapped = mapped and mapped_packs[ingredient.name]
        end
        if mapped then
          left[#left + 1] = name
        end
      end
    end
    check("no red, green, military or blue science costs left", #left == 0, table.concat(left, " "))
    check("science pack technologies removed", prototypes.technology["logistic-science-pack"].hidden
      and prototypes.technology["automation-science-pack"].hidden)
    check("lab removed", prototypes.item["lab"].hidden and not game.forces.player.recipes["lab"].enabled)
    local function trigger(name)
      return research_trigger(name)
    end
    local function needs(name, prerequisite)
      return prototypes.technology[name].prerequisites[prerequisite] ~= nil
    end
    check("the first grinder crafted unlocks automation", trigger("automation").item.name == "ttc-grinder"
      and trigger("automation").count == 1 and needs("automation", "ttc-reach-floor-2"))
    check("technologies keep what the science packs needed", needs("military-3", "military-2")
      and needs("military-3", "advanced-circuit") and needs("defender", "military-2")
      and needs("advanced-oil-processing", "sulfur-processing") and needs("processing-unit", "advanced-circuit"))
    check("floor technologies wait for their floor", needs("military", "ttc-reach-floor-2")
      and needs("military-3", "ttc-reach-floor-4") and needs("uranium-processing", "ttc-reach-floor-5")
      and needs("steam-power", "ttc-reach-floor-3") and needs("landfill", "ttc-reach-floor-6"))
    check("floors are named one by one, not as levels of one technology",
      prototypes.technology["ttc-reach-floor-2"].localised_name[1] == "technology-name.ttc-reach-floor-2"
      and prototypes.technology["ttc-reach-floor-2"].localised_description[1] == "technology-description.ttc-reach-floor-2")
    check("only the first floor shows from the start", (function()
      for name, technology in pairs(prototypes.technology) do
        if not technology.hidden and name ~= "ttc-reach-floor-1" and not next(technology.prerequisites) then
          return false
        end
      end
      return true
    end)())
    check("production and utility tiers on floors 5 and 6, the rocket silo on 6, endless levels out",
      needs("logistics-3", "ttc-reach-floor-5") and needs("military-4", "ttc-reach-floor-5")
      and needs("rocket-silo", "ttc-reach-floor-6") and needs("logistic-system", "ttc-reach-floor-6")
      and prototypes.technology["mining-productivity-4"].hidden
      and prototypes.technology["physical-projectile-damage-7"].hidden)
    check("10 belts unlock logistics", trigger("logistics").type == "craft-item" and trigger("logistics").count == 10)
    check("200 yellow belts unlock red belts", trigger("logistics-2").type == "craft-item"
      and trigger("logistics-2").item.name == "transport-belt" and trigger("logistics-2").count == 200,
      trigger("logistics-2"))
    local winnower_cost = {}
    for _, ingredient in ipairs(prototypes.recipe["ttc-winnower"].ingredients) do
      winnower_cost[ingredient.name] = ingredient.amount
    end
    check("a winnower is bricks and iron, no wood", winnower_cost["stone-brick"] == 20 and winnower_cost["wood"] == nil,
      winnower_cost)
    -- Wood belongs to the burner stage: no electric building takes any, at
    -- any depth of its recipe (the electric grinder's grinder has none).
    local makers = {}
    for name, recipe in pairs(prototypes.recipe) do
      if not recipe.hidden then
        for _, product in ipairs(recipe.products) do
          if product.name == name then
            makers[name] = recipe
          end
        end
      end
    end
    local function wood_in(item, seen)
      if item == "wood" then
        return {"wood"}
      end
      local recipe = makers[item]
      if not recipe or seen[item] then
        return nil
      end
      seen[item] = true
      for _, ingredient in ipairs(recipe.ingredients) do
        local path = wood_in(ingredient.name, seen)
        if path then
          table.insert(path, 1, item)
          return path
        end
      end
    end
    local wooden, electric = {}, 0
    for _, entity in pairs(prototypes.entity) do
      local item = entity.items_to_place_this and entity.items_to_place_this[1]
      if entity.electric_energy_source_prototype and item and not entity.hidden then
        electric = electric + 1
        local path = wood_in(item.name, {})
        if path then
          wooden[#wooden + 1] = table.concat(path, " <- ")
        end
      end
    end
    table.sort(wooden)
    check("no electric building takes wood", electric > 10 and #wooden == 0,
      electric .. " electric buildings; " .. table.concat(wooden, "; "))
    check("military waits for floor 4", trigger("military").type == "scripted"
      and not game.forces.player.technologies["military"].researched)
    local turret_prerequisites = game.forces.player.technologies["physical-projectile-damage-1"].prerequisites
    check("gun turrets come with 20 copper plates, their upgrades with enemies killed: 50, then 250",
      trigger("gun-turret").type == "craft-item" and trigger("gun-turret").item.name == "copper-plate"
      and trigger("gun-turret").count == 20
      and trigger("physical-projectile-damage-1").kill == 50 and trigger("weapon-shooting-speed-1").kill == 50
      and trigger("physical-projectile-damage-2").kill == 250 and trigger("weapon-shooting-speed-2").kill == 250
      and trigger("concrete").count == 200
      and turret_prerequisites["gun-turret"] ~= nil and turret_prerequisites["military"] == nil,
      serpent.line({trigger("gun-turret"), trigger("physical-projectile-damage-1")}))
    local separate = prototypes.recipe["ttc-separate-oil-sand"]
    local separated = {}
    for _, product in ipairs(separate.products) do
      separated[product.name] = product.amount
    end
    local oil_effects = {}
    for _, effect in ipairs(game.forces.player.technologies["oil-gathering"].prototype.effects) do
      oil_effects[effect.recipe or ""] = true
    end
    check("oily rock grinds to oil sand, which separates into sand and crude oil, no pumpjacks",
      prototypes.recipe["ttc-grind-oily-rock"].products[2].name == "ttc-oil-sand"
      and separated["crude-oil"] == 25 and separated["ttc-sand"] == 1
      and oil_effects["ttc-oil-separator"] and not oil_effects["pumpjack"]
      and trigger("oil-processing").type == "craft-fluid", serpent.line({separated, oil_effects}))
    check("biter eggs hatch", prototypes.item["ttc-biter-egg"].get_spoil_ticks() > 0
      and prototypes.item["ttc-medium-biter-egg"].get_spoil_ticks() > 0)
    check("landfill waits for floor 6", serpent.line(trigger("landfill").trigger_description):find('"6"') ~= nil,
      serpent.line(trigger("landfill").trigger_description))
    check("uranium processing waits for the first uranium dug up", trigger("uranium-processing").type == "scripted"
      and trigger("uranium-processing").trigger_description[1] == "ttc-trigger.discover")
    check("no lab speed upgrades left", prototypes.technology["research-speed-5"].hidden
      and prototypes.technology["research-speed-6"].hidden)
    local wooden = prototypes.recipe["ttc-wooden-drill-head"].ingredients
    check("wooden drill heads are wood and stone", #wooden == 2)
    local function uses(recipe, item)
      for _, ingredient in ipairs(prototypes.recipe[recipe].ingredients) do
        if ingredient.name == item then
          return true
        end
      end
      return false
    end
    check("bricks are fired from clay", uses("stone-brick", "ttc-clay") and not uses("stone-brick", "stone")
      and prototypes.recipe["stone-brick"].ingredients[1].amount == 4)
    -- Grinding takes 1, 3 and 9 s; winnowing the dust away 27.
    local steps = {{"ttc-grind-stone", 1}, {"ttc-grind-gravel", 3}, {"ttc-grind-sand", 9}, {"ttc-winnow-dust", 27}}
    local chain = true
    for _, step in ipairs(steps) do
      local recipe = prototypes.recipe[step[1]]
      chain = chain and recipe.ingredients[1].amount == 3 and recipe.energy == step[2]
        and (#recipe.products == 0 or recipe.products[1].amount == 2)
    end
    check("grinding turns 3 into 2, each step three times slower", chain)
    check("metal-rich rock takes 1 s a piece to grind", prototypes.recipe["ttc-grind-iron-rich-rock"].energy == 1
      and prototypes.recipe["ttc-grind-copper-rich-rock"].energy == 1
      and prototypes.recipe["ttc-grind-stone"].energy == 1 and prototypes.recipe["ttc-grind-gravel"].energy == 3
      and prototypes.recipe["ttc-grind-sand"].energy == 9)
    check("grinders wait for floor 2", not game.forces.player.recipes["ttc-grinder"].enabled)
    local ground = rock_grinder.get_output_inventory()
    check("ground iron-rich rock gives gravel and iron granules, no copper", ground.get_item_count("ttc-gravel") >= 30
      and ground.get_item_count("ttc-iron-granules") > 0 and ground.get_item_count("ttc-copper-granules") == 0,
      serpent.line(ground.get_contents()))
    -- A product's chance: its independent chance times its share of the
    -- recipe's one shared roll.
    local function products(name)
      local found = {}
      for _, product in ipairs(prototypes.recipe[name].products) do
        local shared = product.shared_probability
        local chance = (product.independent_probability or 1) * (shared and shared.max - shared.min or 1)
        found[product.name] = math.floor(chance * 1000 + 0.5) / 1000
      end
      return found
    end
    local sorted = products("ttc-sort-iron-rich-rock")
    check("iron-rich rock is sorted only by hand, in a second: a stone and 80% an iron granule",
      prototypes.recipe["ttc-sort-iron-rich-rock"].categories[1] == "hand-crafting"
      and prototypes.recipe["ttc-sort-iron-rich-rock"].energy == 1
      and sorted["ttc-iron-granules"] == 0.8 and sorted.stone == 1 and not sorted["iron-ore"]
      and not sorted["ttc-copper-granules"] and table_size(sorted) == 2, serpent.line(sorted))
    local grains = products("ttc-grind-iron-rich-rock")
    local copper_grains = products("ttc-grind-copper-rich-rock")
    check("grinding gives 80% granules of the rock's metal", grains["ttc-gravel"] == 1
      and grains["ttc-iron-granules"] == 0.8 and not grains["ttc-copper-granules"]
      and copper_grains["ttc-copper-granules"] == 0.8, serpent.line({grains, copper_grains}))
    check("copper-rich rock is only ground, not sorted by hand, and smelted from floor 3",
      prototypes.recipe["ttc-sort-copper-rich-rock"] == nil and unlocked_on_floor("ttc-copper-plate-from-granules") == 3)
    local pot = prototypes.entity["ttc-clay-pot"]
    local shaped, fired = prototypes.recipe["ttc-unfired-clay-pot"], prototypes.recipe["ttc-clay-pot"]
    local wooden_slots = prototypes.entity["wooden-chest"].get_inventory_size(defines.inventory.chest)
    local iron_slots = prototypes.entity["iron-chest"].get_inventory_size(defines.inventory.chest)
    local pot_slots = pot.get_inventory_size(defines.inventory.chest)
    check("a clay pot is 8 clay, fired, and holds more than wood, less than iron",
      shaped.ingredients[1].name == "ttc-clay" and shaped.ingredients[1].amount == 8
      and fired.categories[1] == "smelting" and fired.ingredients[1].name == "ttc-unfired-clay-pot"
      and pot.type == "container" and wooden_slots < pot_slots and pot_slots < iron_slots,
      serpent.line({wooden_slots, pot_slots, iron_slots}))
    local floor_3 = {}
    for _, drop in ipairs(layer_configs[3].drops) do
      floor_3[drop.name] = drop.chance
    end
    -- Copper is scarce in floor 3's walls: under a third of the iron.
    check("floor 3's walls give iron-rich rock, ~1/3.375 as much copper-rich, no plain ore",
      floor_3["ttc-iron-rich-rock"] and floor_3["ttc-copper-rich-rock"]
      and math.abs(floor_3["ttc-copper-rich-rock"] * 3.375 - floor_3["ttc-iron-rich-rock"]) < 0.002
      and not floor_3["iron-ore"] and not floor_3["copper-ore"], serpent.line(floor_3))
    local assembler = prototypes.entity["assembling-machine-1"]
    local assembler_parts = {}
    for _, ingredient in ipairs(prototypes.recipe["assembling-machine-1"].ingredients) do
      assembler_parts[ingredient.name] = true
    end
    check("the first assembling machine burns fuel and needs no circuits", assembler.burner_prototype ~= nil
      and not assembler_parts["electronic-circuit"], serpent.line(assembler_parts))
    local steam = {}
    for _, effect in ipairs(prototypes.technology["steam-power"].effects) do
      steam[effect.recipe or ""] = true
    end
    local water_pipes = {}
    for _, effect in ipairs(prototypes.technology["ttc-water-pipes"].effects) do
      water_pipes[effect.recipe or ""] = true
    end
    check("power waits for the first copper-rich rock; pipes come on floor 2, for the core drill's water",
      research_trigger("steam-power").type == "scripted" and steam["boiler"] and not steam["pipe"]
      and water_pipes["pipe"] and water_pipes["offshore-pump"] and water_pipes["ttc-pipe-down"]
      and prototypes.technology["ttc-water-pipes"].prerequisites["ttc-first-iron"] ~= nil)
    local smelt = prototypes.recipe["ttc-copper-plate-from-granules"]
    check("granules smelt 4:1 into plates", smelt.categories[1] == "smelting" and smelt.ingredients[1].amount == 4
      and smelt.products[1].name == "copper-plate" and smelt.products[1].amount == 1)
    local floor_2 = {}
    for _, drop in ipairs(layer_configs[2].drops) do
      floor_2[drop.name] = drop.chance
    end
    check("floor 2's walls give iron-rich rock and under a quarter as much stone, no iron ore", floor_2["ttc-iron-rich-rock"]
      and floor_2.stone * 4.5 == floor_2["ttc-iron-rich-rock"] and not floor_2["iron-ore"], floor_2)
    local half_stone = true
    -- Floor 3's copper was cut afterwards, leaving it a little stonier.
    for index = 4, #layer_configs do
      local stone, useful = 0, 0
      for _, drop in ipairs(layer_configs[index].drops) do
        if drop.name == "stone" then
          stone = stone + drop.chance
        elseif not drop.name:find("biter%-egg") then
          useful = useful + drop.chance
        end
      end
      half_stone = half_stone and math.abs(stone - useful) < 1e-9
    end
    check("from floor 4 down, half of what walls give is stone", half_stone)
    local floor_2_veins = {}
    for _, vein in ipairs(layer_configs[2].veins) do
      floor_2_veins[vein.name] = true
    end
    local shaft_drops = {}
    for _, drop in ipairs(layer_configs[2].shaft.drops) do
      shaft_drops[drop.name] = drop.chance
    end
    local function unlocks_recipe(technology, recipe)
      for _, effect in ipairs(prototypes.technology[technology].effects) do
        if effect.type == "unlock-recipe" and effect.recipe == recipe then
          return true
        end
      end
      return false
    end
    check("the shaft to floor 2 brings up stone and some iron-rich rock, sortable once iron is discovered",
      shaft_drops.stone == 0.1 and shaft_drops["ttc-iron-rich-rock"] * 2000 == 75
      and unlocks_recipe("ttc-iron-discovery", "ttc-sort-iron-rich-rock"), serpent.line(shaft_drops))
    local discovery = prototypes.technology["ttc-iron-discovery"].prerequisites
    check("iron is discovered on floor 1, from what the shaft to floor 2 brings up",
      discovery["ttc-reach-floor-1"] ~= nil and discovery["ttc-reach-floor-2"] == nil, discovery)
    local deep = {}
    for _, drop in ipairs(layer_configs[4].shaft.drops) do
      deep[drop.name] = true
    end
    check("a push makes nothing real", prototypes.recipe["ttc-burner-pusher-push"].products[1].name == "ttc-push"
      and prototypes.recipe["ttc-burner-pusher-push"].products[1].amount == 0 and prototypes.item["ttc-push"].hidden)
    check("pushers: burner once per 5 s, electric once per second, burner with the first bore",
      prototypes.recipe["ttc-burner-pusher-push"].energy == 5 and prototypes.recipe["ttc-electric-pusher-push"].energy == 1
      and research_trigger("ttc-burner-pusher").item.name == "ttc-mk1-bore")
    local function craft_trigger(technology)
      local trigger = research_trigger(technology)
      return trigger.type == "craft-item" and trigger.item.name, trigger.count
    end
    local winnower_item, winnower_count = craft_trigger("ttc-winnower")
    check("the second grinder unlocks the winnower", winnower_item == "ttc-grinder" and winnower_count == 2,
      {winnower_item, winnower_count})
    local builder_item, builder_count = craft_trigger("ttc-builder-inserter")
    local circuits_item, circuits_count = craft_trigger("circuit-network")
    check("20 electronic circuits unlock the circuit network", circuits_item == "electronic-circuit"
      and circuits_count == 20, {circuits_item, circuits_count})
    local machinery_item, machinery_count = craft_trigger("ttc-electric-machinery")
    local electric_grinder = prototypes.entity["ttc-electric-grinder"]
    check("the first steam engine brings electric machinery: the electric grinder and assembling machine 2",
      machinery_item == "steam-engine" and machinery_count == 1
      and unlocks_recipe("ttc-electric-machinery", "ttc-electric-grinder")
      and unlocks_recipe("ttc-electric-machinery", "assembling-machine-2")
      and prototypes.technology["automation-2"].hidden and #prototypes.technology["automation-2"].effects == 0,
      {machinery_item, machinery_count})
    local ventilation_item, ventilation_count = craft_trigger("ttc-ventilation")
    local air_machines = {"ttc-air-pump", "ttc-air-exchanger", "ttc-air-discharge"}
    local in_ventilation, in_machinery = true, false
    for _, name in ipairs(air_machines) do
      in_ventilation = in_ventilation and unlocks_recipe("ttc-ventilation", name)
      in_machinery = in_machinery or unlocks_recipe("ttc-electric-machinery", name)
    end
    check("ventilation (the air machines) comes after electric machinery, with 4 floor pipes crafted",
      ventilation_item == "ttc-pipe-down" and ventilation_count == 4 and in_ventilation and not in_machinery
      and prototypes.technology["ttc-ventilation"].prerequisites["ttc-electric-machinery"] ~= nil,
      {ventilation_item, ventilation_count})
    check("the electric grinder grinds twice as fast, on electricity",
      electric_grinder.get_crafting_speed() == 2 * prototypes.entity["ttc-grinder"].get_crafting_speed()
      and electric_grinder.electric_energy_source_prototype ~= nil
      and electric_grinder.crafting_categories["ttc-grinding"] ~= nil)
    local function drops_of(drops)
      local names = {}
      for _, drop in ipairs(drops) do
        names[drop.name] = drop.chance
      end
      return names
    end
    local floor_1_drops, floor_2_drops = drops_of(layer_configs[1].drops), drops_of(layer_configs[2].drops)
    check("plain rock holds no coal: floor 1 gives biomass, a quarter of coal, four times as often",
      not floor_1_drops.coal and not floor_2_drops.coal and not drops_of(layer_configs[3].shaft.drops).coal
      and floor_1_drops["ttc-biomass"] == 0.22 and prototypes.item["ttc-biomass"].fuel_value == 1000000,
      {floor_1_drops, floor_2_drops})
    local steel_parts = {}
    for _, ingredient in ipairs(prototypes.recipe["ttc-iron-drill-head"].ingredients) do
      steel_parts[ingredient.name] = ingredient.amount
    end
    check("the steel drill head: 2 steel, 4 iron sticks and 2 circuits, sticks and all with electronics",
      steel_parts["steel-plate"] == 2 and steel_parts["iron-stick"] == 4 and steel_parts["electronic-circuit"] == 2
      and unlocks_recipe("electronics", "ttc-iron-drill-head") and unlocks_recipe("electronics", "iron-stick"),
      steel_parts)
    local reinforced_parts = {}
    for _, ingredient in ipairs(prototypes.recipe["ttc-reinforced-drill-head"].ingredients) do
      reinforced_parts[ingredient.name] = ingredient.amount
    end
    local uranium_parts = {}
    for _, ingredient in ipairs(prototypes.recipe["ttc-depleted-uranium-drill-head"].ingredients) do
      uranium_parts[ingredient.name] = ingredient.amount
    end
    check("reinforced heads: steel, floor 4's sulfur and advanced circuits, 300 hits",
      reinforced_parts["steel-plate"] == 6 and reinforced_parts["sulfur"] == 4 and reinforced_parts["advanced-circuit"] == 3
      and reinforced_parts["plastic-bar"] == nil and reinforced_parts["electronic-circuit"] == nil
      and math.abs(prototypes.recipe["ttc-dig-reinforced"].energy - 300 / 9) < 0.001,
      {reinforced_parts, prototypes.recipe["ttc-dig-reinforced"].energy})
    check("depleted uranium heads: steel and floor 5's uranium-238, 3000 hits at 27 a second",
      uranium_parts["steel-plate"] == 5 and uranium_parts["uranium-238"] == 2 and uranium_parts["advanced-circuit"] == 1
      and math.abs(prototypes.recipe["ttc-dig-depleted_uranium"].energy - 3000 / 27) < 0.001
      and prototypes.item["ttc-hardened-drill-head"] == nil and prototypes.item["ttc-carbide-drill-head"] == nil,
      {uranium_parts, prototypes.recipe["ttc-dig-depleted_uranium"].energy})
    check("stone furnaces stack to 5, steel and electric ones to 50", prototypes.item["stone-furnace"].stack_size == 5
      and prototypes.item["steel-furnace"].stack_size == 50 and prototypes.item["electric-furnace"].stack_size == 50)
    local tipped_dig = prototypes.recipe["ttc-dig-iron_tipped_clay"]
    local tipped_parts = {}
    for _, ingredient in ipairs(prototypes.recipe["ttc-iron-tipped-clay-drill-head"].ingredients) do
      tipped_parts[ingredient.name] = ingredient.amount
    end
    check("an iron-tipped clay head: a clay head's life at an iron head's pace on any floor, with the first iron",
      math.abs(tipped_dig.energy - 25 / 3) < 0.001 and tipped_parts["ttc-clay-drill-head"] == 1
      and tipped_parts["iron-gear-wheel"] == 2 and unlocks_recipe("ttc-first-iron", "ttc-iron-tipped-clay-drill-head")
      and prototypes.item["ttc-iron-tipped-clay-drill-head"].localised_description[1] == "ttc.drill-head-description",
      {tipped_dig.energy, tipped_parts})
    local steel_tech = prototypes.technology["steel-processing"]
    local steel_prerequisites = {}
    for name in pairs(steel_tech.prerequisites) do
      steel_prerequisites[#steel_prerequisites + 1] = name
    end
    check("steel comes with floor 3", #steel_prerequisites == 1 and steel_prerequisites[1] == "ttc-reach-floor-3"
      and not unlocks_recipe("ttc-reach-floor-4", "ttc-power-connector"), steel_prerequisites)
    local distribution_item, distribution_count = craft_trigger("electric-energy-distribution-1")
    check("10 steel plates unlock power distribution and the power connector", distribution_item == "steel-plate"
      and distribution_count == 10 and unlocks_recipe("electric-energy-distribution-1", "ttc-power-connector"),
      {distribution_item, distribution_count})
    local mechanical, electric = prototypes.entity["burner-inserter"], prototypes.entity["inserter"]
    local builder_proto = prototypes.entity["ttc-builder-inserter"]
    check("mechanical inserters are slower, electric ones faster, builders as fast as electric ones",
      math.abs(mechanical.get_inserter_rotation_speed() - 0.013 * 0.85) < 0.0005
      and math.abs(electric.get_inserter_rotation_speed() - 0.014 * 1.2) < 0.0005
      and builder_proto.get_inserter_rotation_speed() == electric.get_inserter_rotation_speed()
      and builder_proto.get_inserter_extension_speed() == electric.get_inserter_extension_speed(),
      {mechanical.get_inserter_rotation_speed(), electric.get_inserter_rotation_speed(),
        builder_proto.get_inserter_rotation_speed()})
    -- A machine's fixed recipe (air pump, exchanger, grinders, bores...) is
    -- only the machine's: not in the player's crafting menu.
    local shown_fixed = {}
    for _, entity in pairs(prototypes.get_entity_filtered({{filter = "crafting-machine"}})) do
      local fixed = entity.fixed_recipe and prototypes.recipe[entity.fixed_recipe]
      if fixed and not fixed.hidden and not fixed.hidden_from_player_crafting then
        shown_fixed[#shown_fixed + 1] = fixed.name
      end
    end
    check("machines' fixed recipes stay out of the crafting menu", #shown_fixed == 0, shown_fixed)
    check("10 mobile floor unlock the builder inserter", builder_item == "ttc-mobile-floor" and builder_count == 10,
      {builder_item, builder_count})
    local deconstructor_proto = prototypes.entity["ttc-deconstructor-inserter"]
    local builder_technology = prototypes.technology["ttc-builder-inserter"]
    check("builder and deconstructor inserters are electric, come with power, and the deconstructor with the builder",
      unlocks_recipe("ttc-builder-inserter", "ttc-deconstructor-inserter")
      and builder_proto.electric_energy_source_prototype ~= nil
      and deconstructor_proto.electric_energy_source_prototype ~= nil
      and builder_technology.prerequisites["electronics"] ~= nil and builder_technology.prerequisites["steam-power"] ~= nil
      and deconstructor_proto.get_inserter_rotation_speed() == electric.get_inserter_rotation_speed())
    local with_automation = {}
    for _, effect in ipairs(prototypes.technology["automation"].effects) do
      with_automation[effect.recipe or ""] = true
    end
    check("mobile floor takes 4 bricks and 2 iron plates and comes with automation",
      with_automation["ttc-mobile-floor"] and not unlocked_on_floor("ttc-mobile-floor") and #prototypes.recipe["ttc-mobile-floor"].ingredients == 2)
    check("a head lasts its stated hits in the core drill, which hits 20 times as fast",
      prototypes.recipe["ttc-shaft-clay"].energy == 25 and prototypes.recipe["ttc-dig-clay"].energy == 25
      and prototypes.entity["ttc-core-drill"].get_crafting_speed() == 20 and layer_configs[1].shaft.hits == 100,
      prototypes.recipe["ttc-shaft-clay"].energy)
    check("the drill on floor 2 brings up mostly stone, 2 at a time", layer_configs[3].shaft.drops[1].name == "stone"
      and layer_configs[3].shaft.drops[1].minimum == 2)
    local deepest = {}
    for _, drop in ipairs(layer_configs[5].shaft.drops) do
      deepest[drop.name] = true
    end
    check("the deep shafts bring up hardened stone", deep["ttc-hardened-stone"] and deepest["ttc-hardened-stone"]
      and table_size(deep) == 1 and table_size(deepest) == 1, serpent.line({deep, deepest}))
    check("gravel stacks to 40, sand and dust to 50", prototypes.item["ttc-gravel"].stack_size == 40
      and prototypes.item["ttc-sand"].stack_size == 50 and prototypes.item["ttc-dust"].stack_size == 50)
    check("stone stacks to 20, hardened stone not at all, and grinds in 5 s", prototypes.item["stone"].stack_size == 20
      and prototypes.item["ttc-hardened-stone"].stack_size == 1
      and prototypes.recipe["ttc-grind-hardened-stone"].energy == 5)
    local wall_uranium = false
    for _, drop in ipairs(layer_configs[5].drops) do
      wall_uranium = wall_uranium or drop.name == "uranium-ore"
    end
    check("uranium only in veins", not wall_uranium)
    check("floor 2 has stone and coal veins, no iron", floor_2_veins.stone and floor_2_veins.coal
      and not floor_2_veins["iron-ore"])
    check("floor 2's walls take 40 hits a tile, 45 iron-rich rock a 2-wide step", layer_configs[2].hits_per_tile == 40
      and layer_configs[2].drops[1].chance * 40 * 2 == 45)
    check("a grinder grinds stone to gravel", grinder.get_output_inventory().get_item_count("ttc-gravel") > 0,
      serpent.line(grinder.get_output_inventory().get_contents()))
    check("a winnower lets dust blow away on the surface",
      winnower.get_inventory(defines.inventory.crafter_input).get_item_count("ttc-dust") + (winnower.is_crafting() and 3 or 0) < 10)
    local underground = S.create_entity({name = "ttc-winnower", position = {0, 0}, force = "player", raise_built = true})
    check("a winnower underground is taken back", not (underground and underground.valid))
    check("bricks are called clay bricks", prototypes.item["stone-brick"].localised_name[1] == "item-name.stone-brick")
    check("bore Mk1 is bricks and glass, no iron", uses("ttc-mk1-bore", "stone-brick") and uses("ttc-mk1-bore", "ttc-glass")
      and not uses("ttc-mk1-bore", "iron-plate"))
    check("bore Mk2 takes plenty of iron", uses("ttc-mk2-bore", "iron-plate"))
    check("the burner bore burns fuel, the electric and large bores run on electricity",
      prototypes.entity["ttc-mk1-bore"].burner_prototype ~= nil
      and prototypes.entity["ttc-mk2-bore"].electric_energy_source_prototype ~= nil
      and prototypes.entity["ttc-mk3-bore"].electric_energy_source_prototype ~= nil)
    local head_rows = {}
    for _, name in ipairs({"ttc-wooden-drill-head", "ttc-clay-drill-head", "ttc-iron-drill-head",
      "ttc-depleted-uranium-drill-head"}) do
      head_rows[prototypes.recipe[name].subgroup.name] = true
    end
    check("drill head recipes have a row of their own", head_rows["ttc-drill-heads"] and next(head_rows, next(head_rows)) == nil
      and prototypes.recipe["ttc-mk1-bore"].subgroup.name == "ttc-boring", head_rows)
    local platform_row = prototypes.item["ttc-burner-pusher"].subgroup
    local connector, substation = prototypes.item["ttc-power-connector"], prototypes.item["substation"]
    check("Mobile Platforms' buildings have their own Logistics row; the power connector follows the electric poles",
      platform_row.name == "mobile-platforms" and platform_row.group.name == "logistics"
      and prototypes.item["ttc-mobile-floor"].subgroup.name == "mobile-platforms"
      and connector.subgroup.name == substation.subgroup.name and connector.order > substation.order,
      {platform_row.name, connector.subgroup.name, connector.order})
    check("the electric bore comes with electric machinery", unlocks_recipe("ttc-electric-machinery", "ttc-mk2-bore")
      and not unlocks_recipe("ttc-iron-discovery", "ttc-mk2-bore") and uses("ttc-mk2-bore", "electronic-circuit"))
    check("the one core drill can't be mined or crafted", prototypes.entity["ttc-core-drill"].mineable_properties.minable == false
      and prototypes.recipe["ttc-core-drill"] == nil)
    check("lamps need glass, boilers and steam engines bricks", uses("small-lamp", "ttc-glass")
      and uses("boiler", "stone-brick") and uses("steam-engine", "stone-brick"))
    check("electric mining drill removed", prototypes.item["electric-mining-drill"].hidden
      and prototypes.technology["electric-mining-drill"].hidden)
    local function amounts(list)
      local found = {}
      for _, entry in ipairs(list) do
        found[entry.name] = entry.amount
      end
      return found
    end
    local function unlocks(technology, recipe)
      for _, effect in ipairs(prototypes.technology[technology].effects) do
        if effect.type == "unlock-recipe" and effect.recipe == recipe then
          return true
        end
      end
      return false
    end
    local down = amounts(prototypes.recipe["ttc-underground-belt-down"].products)
    local up = amounts(prototypes.recipe["ttc-underground-belt-up"].products)
    check("underground belts come as a down and an up end", prototypes.item["underground-belt"].hidden
      and prototypes.recipe["underground-belt"].hidden and unlocks("logistics", "ttc-underground-belt-down")
      and down["ttc-underground-belt-down"] == 1 and table_size(down) == 1
      and up["ttc-underground-belt-up"] == 1 and table_size(up) == 1, serpent.line({down, up}))
    check("belt up ends come with their down ends", unlocks("logistics", "ttc-underground-belt-up")
      and not unlocks("ttc-reach-floor-3", "ttc-underground-belt-up")
      and unlocks("logistics-2", "ttc-fast-underground-belt-up"))
    local floor_pipe = amounts(prototypes.recipe["ttc-pipe-down"].products)
    check("pipes-to-ground become one floor pipe", prototypes.item["ttc-pipe-up"] == nil
      and prototypes.recipe["ttc-pipe-up"] == nil and prototypes.recipe["pipe-to-ground"].hidden
      and floor_pipe["ttc-pipe-down"] == 1 and table_size(floor_pipe) == 1, serpent.line(floor_pipe))
    local hinted = true
    for _, name in ipairs({"ttc-pipe-down", "ttc-power-connector", "ttc-underground-belt-down", "ttc-fast-underground-belt-up"}) do
      local description = prototypes.item[name] and prototypes.item[name].localised_description
      hinted = hinted and type(description) == "table" and description[4] and description[4][1] == "ttc.build-from-below-hint"
    end
    check("through-floor pieces say they can be built from below", hinted, {prototypes.item["ttc-pipe-down"].localised_description, prototypes.item["ttc-power-connector"].localised_description})
    local fast_down = amounts(prototypes.recipe["ttc-fast-underground-belt-down"].ingredients)
    local fast_up = amounts(prototypes.recipe["ttc-fast-underground-belt-up"].ingredients)
    check("faster ends are made from the ends below them", fast_down["ttc-underground-belt-down"] == 1
      and fast_up["ttc-underground-belt-up"] == 1 and not fast_down["ttc-underground-belt-up"],
      serpent.line({fast_down, fast_up}))
    check("hole drills and scaffolding come halfway down to floor 4", research_trigger("ttc-manhole").type == "scripted"
      and not game.forces.player.recipes["ttc-hole-drill"].enabled
      and not game.forces.player.recipes["ttc-scaffolding"].enabled)
    check("bore Mk1 has no loaders", #S.find_entities_filtered({name = "ttc-loader", area = {{0, -3}, {12, 3}}}) == 0)
    check("buildings in the pit's way are dropped on the ground", not obstacle.valid
      and #game.surfaces.nauvis.find_entities_filtered({type = "item-entity", position = drill_position, radius = 8}) > 0)
  elseif tick == 9940 then
    M.insert({name = "coal", count = 50})
  elseif tick == 10050 then
    -- Resource radar: nothing above ground; underground the nearest vein not
    -- yet found, other than stone, with its ore shown on its nearest tile.
    local why = remote.call("to-the-core", "locate_vein", game.surfaces.nauvis.index, {x = 0, y = 0}).reason
    check("the resource radar does nothing above ground", why == "radar-above-ground", why)
    local function radar_unlocks(technology, recipe)
      for _, effect in ipairs(prototypes.technology[technology].effects) do
        if effect.type == "unlock-recipe" and effect.recipe == recipe then
          return true
        end
      end
      return false
    end
    check("each floor has a radar of its own, the first in the ship", prototypes.item["ttc-resource-radar"].type == "capsule"
      and radar_unlocks("ttc-reach-floor-1", "ttc-resource-radar")
      and radar_unlocks("ttc-reach-floor-2", "ttc-resource-radar-2")
      and radar_unlocks("ttc-reach-floor-3", "ttc-resource-radar-3")
      and prototypes.technology["ttc-resource-radar-4"] == nil
      and research_trigger("ttc-resource-radar-5").item.name == "processing-unit"
      and prototypes.technology["ttc-resource-radar"] == nil)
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
    -- The hidden lane bore, moving itself as long as it has belts, somewhere
    -- its way is plain rock.
    local function lane_clear(x, top)
      for dx = 1, 2 do
        for y = top, top + 1 do
          if remote.call("to-the-core", "vein_at", S.index, {x = x + dx + 0.5, y = y + 0.5}) then
            return false
          end
        end
      end
      return true
    end
    while not (lane_clear(lane_x, 84) and lane_clear(lane_x, 88)) do
      lane_x = lane_x + 3
    end
    tunnel.open_area(S, {x = lane_x - 3, y = 84}, {x = lane_x, y = 85}, "stone-path")
    lane_bore = S.create_entity({name = "ttc-lane-bore", position = {lane_x, 85}, direction = east, force = "player",
      raise_built = true})
    lane_bore.insert({name = "ttc-depleted-uranium-drill-head", count = 2})
    lane_bore.insert({name = "coal", count = 20})
    -- A bore on the same plain rock, set not to mine walls.
    tunnel.open_area(S, {x = lane_x - 1, y = 88}, {x = lane_x, y = 89}, "stone-path")
    wall_shy = S.create_entity({name = "ttc-mk1-bore", position = {lane_x, 89}, direction = east, force = "player",
      raise_built = true})
    wall_shy.insert({name = "ttc-iron-drill-head", count = 2})
    wall_shy.insert({name = "coal", count = 5})
    remote.call("to-the-core", "set_bore_options", wall_shy.unit_number, {mine_walls = false})
    check("the lane bore is hidden and has no recipe", prototypes.item["ttc-lane-bore"].hidden
      and prototypes.entity["ttc-lane-bore"].hidden and not prototypes.recipe["ttc-lane-bore"])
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
    remote.call("to-the-core", "set_bore_options", T.unit_number, {read_hits = true, read_blocked = true})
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
    -- A builder's settings go into a blueprint, onto its ghosts and the
    -- builders built from them.
    local copied = S.create_entity({name = "ttc-builder-inserter", position = {171.5, 49.5},
      direction = defines.direction.west, force = "player", raise_built = true})
    remote.call("mobile-platforms", "set_builder_options", copied.unit_number, {rotation = 3, side = "right"})
    local print_inventory = game.create_inventory(1)
    print_inventory.insert({name = "blueprint"})
    local print_stack = print_inventory[1]
    local mapping = print_stack.create_blueprint({surface = S, force = "player", area = {{171, 49}, {172, 50}}})
    remote.call("mobile-platforms", "tag_blueprint", print_stack, mapping)
    local ghosts = print_stack.build_blueprint({surface = S, force = "player", position = {174.5, 49.5},
      build_mode = defines.build_mode.forced})
    local ghost = ghosts[1]
    local ghost_tags = ghost and ghost.tags and ghost.tags.ttc_builder
    local ghost_options = remote.call("mobile-platforms", "get_settings", ghost)
    local _, revived = ghost.revive({raise_revive = true})
    local options = revived and remote.call("mobile-platforms", "get_settings", revived)
    check("a builder's settings go through blueprints and ghosts", ghost_tags and ghost_tags.turn == 3
      and ghost_options and ghost_options.rotation == 3
      and options and options.rotation == 3 and options.side == "right", {ghost_tags, ghost_options, options})
    revived.destroy({raise_destroy = true})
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
    -- And a pusher's and a bore's, with its right loader flipped to an output.
    tunnel.open_area(S, {x = 200, y = 44}, {x = 222, y = 49}, "stone-path")
    local source_pusher = pusher_at(S, {201.5, 44.5})
    remote.call("mobile-platforms", "set_pusher_options", source_pusher.unit_number, {read_moved = true})
    local source_bore = S.create_entity({name = "ttc-mk2-bore", position = {205, 47}, direction = east,
      force = "player", raise_built = true})
    remote.call("to-the-core", "set_bore_options", source_bore.unit_number,
      {mine_veins = false, read_hits = true, read_blocked = true})
    local fresh_types = {}
    for _, loader in pairs(S.find_entities_filtered({name = "ttc-loader", position = source_bore.position, radius = 3})) do
      fresh_types[#fresh_types + 1] = loader.loader_type
      -- Facing east, its right is south.
      if loader.position.y > source_bore.position.y then
        loader.rotate()
      end
    end
    check("a bore's loaders are both inputs at first", #fresh_types == 2 and fresh_types[1] == "input"
      and fresh_types[2] == "input", fresh_types)
    print_inventory = game.create_inventory(1)
    print_inventory.insert({name = "blueprint"})
    print_stack = print_inventory[1]
    mapping = print_stack.create_blueprint({surface = S, force = "player", area = {{200, 44}, {207, 49}}})
    remote.call("to-the-core", "tag_blueprint", print_stack, mapping)
    remote.call("mobile-platforms", "tag_blueprint", print_stack, mapping)
    local copies = {}
    for _, built_ghost in pairs(print_stack.build_blueprint({surface = S, force = "player", position = {214, 47},
      build_mode = defines.build_mode.forced})) do
      local ghost_name = built_ghost.ghost_name
      if ghost_name == "ttc-burner-pusher" or ghost_name == "ttc-mk2-bore" then
        local _, copy = built_ghost.revive({raise_revive = true})
        copies[ghost_name] = copy
      else
        built_ghost.destroy()
      end
    end
    local pusher_copy, bore_copy = copies["ttc-burner-pusher"], copies["ttc-mk2-bore"]
    local pusher_options = pusher_copy and remote.call("mobile-platforms", "get_settings", pusher_copy)
    local bore_options = bore_copy and remote.call("to-the-core", "get_settings", bore_copy)
    check("a pusher's settings go through blueprints and ghosts", pusher_options and pusher_options.read_moved == true,
      pusher_options)
    check("a bore's settings and loaders go through blueprints and ghosts", bore_options
      and bore_options.mine_veins == false and bore_options.output_loader_type == "output"
      and bore_options.input_loader_type == "input", bore_options)
    check("a bore's read hits and cannot move go through blueprints and ghosts", bore_options
      and bore_options.read_hits == true and bore_options.read_blocked == true, bore_options)
    local paste_target = S.create_entity({name = "ttc-mk2-bore", position = {218, 47}, direction = east,
      force = "player", raise_built = true})
    remote.call("to-the-core", "paste_settings", source_bore, paste_target)
    local paste_options = paste_target and remote.call("to-the-core", "get_settings", paste_target)
    check("a bore's read hits and cannot move copy-paste", paste_options and paste_options.read_hits == true
      and paste_options.read_blocked == true, paste_options)
    -- Each loader switches on its own; "use loaders" (old saves, the remote)
    -- switches both. On ground of its own, room for both loaders.
    tunnel.open_area(S, {x = 230, y = 60}, {x = 236, y = 64}, "stone-path")
    local switched = S.create_entity({name = "ttc-mk2-bore", position = {234, 62}, direction = east,
      force = "player", raise_built = true})
    local function loaders_at(entity)
      return S.find_entities_filtered({name = "ttc-loader", position = entity.position, radius = 3})
    end
    local both_at_first = #loaders_at(switched)
    remote.call("to-the-core", "set_bore_options", switched.unit_number, {use_left_loader = false})
    local right_only = loaders_at(switched)
    check("switching off a bore's left loader leaves its right one", both_at_first == 2 and #right_only == 1
      and right_only[1].position.y > switched.position.y, {both_at_first, #right_only})
    remote.call("to-the-core", "set_bore_options", switched.unit_number, {use_loaders = true})
    check("use loaders switches both of a bore's loaders on", #loaders_at(switched) == 2, #loaders_at(switched))
    switched.destroy({raise_destroy = true})
    if paste_target and paste_target.valid then
      paste_target.destroy({raise_destroy = true})
    end
    local flipped = 0
    for _, loader in pairs(S.find_entities_filtered({name = "ttc-loader", position = bore_copy.position, radius = 3})) do
      flipped = flipped + (loader.loader_type == "output" and loader.position.y > bore_copy.position.y and 1 or 0)
    end
    check("a bore built from a blueprint turns its loaders that way", flipped == 1, flipped)
    local pasted = S.create_entity({name = "entity-ghost", inner_name = "ttc-burner-pusher", position = {220.5, 44.5},
      force = "player"})
    remote.call("mobile-platforms", "paste_settings", source_pusher, pasted)
    local pasted_options = remote.call("mobile-platforms", "get_settings", pasted)
    check("settings paste onto ghosts", pasted_options and pasted_options.read_moved == true, pasted_options)
    for _, placed in pairs({source_pusher, source_bore, pusher_copy, bore_copy, pasted}) do
      if placed and placed.valid then
        placed.destroy({raise_destroy = true})
      end
    end
    print_inventory.destroy()
    -- A Mk2 on a platform with a loader flipped: pushed, it stays flipped.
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
    -- Another with a chest where one of its loaders would go: pushed, the
    -- chest comes along and the loader stays off it.
    tunnel.open_area(S, {x = 147, y = 81}, {x = 166, y = 82}, "dirt-7")
    local crowded_tiles = {}
    for x = 149, 153 do
      for y = 81, 82 do
        crowded_tiles[#crowded_tiles + 1] = {name = "ttc-mobile-floor", position = {x, y}}
      end
    end
    S.set_tiles(crowded_tiles)
    pusher_at(S, {149.5, 81.5})
    crowded_chest = S.create_entity({name = "iron-chest", position = {151.5, 82.5}, force = "player"})
    crowded_bore = S.create_entity({name = "ttc-mk2-bore", position = {153, 82}, direction = east, force = "player",
      raise_built = true})
    for _, loader in pairs(S.find_entities_filtered({name = "ttc-loader", position = flip_bore.position, radius = 2})) do
      if loader.loader_type == "output" then
        loader.rotate()
      end
    end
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
    -- Find a stone vein out east and set a bore up facing it, with plain
    -- rock beside the vein on the other half of the face.
    for x = 200, 400 do
      for y = -40, 40 do
        if (not vein_tile or (not picky_tile and math.abs(x - vein_tile.x) > 6)
          or (picky_tile and not crush_tile and math.abs(x - picky_tile.x) > 6))
          and remote.call("to-the-core", "vein_at", S.index, {x = x, y = y}) == "stone"
          and not remote.call("to-the-core", "vein_at", S.index, {x = x - 2, y = y})
          and not remote.call("to-the-core", "vein_at", S.index, {x = x - 1, y = y})
          and not remote.call("to-the-core", "vein_at", S.index, {x = x, y = y + 1}) then
          crush_tile = picky_tile and {x = x, y = y}
          picky_tile = picky_tile or (vein_tile and {x = x, y = y})
          vein_tile = vein_tile or {x = x, y = y}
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
      check("vein crushing comes with 100 copper plates crafted",
        research_trigger("ttc-vein-crushing").type == "craft-item"
        and research_trigger("ttc-vein-crushing").item.name == "copper-plate"
        and research_trigger("ttc-vein-crushing").count == 100, research_trigger("ttc-vein-crushing"))
      crushing.researched = true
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
    check("the core drill's and the large bore's loaders are red: a fast belt's speed",
      prototypes.entity["ttc-fast-loader"].belt_speed == prototypes.entity["fast-transport-belt"].belt_speed
      and prototypes.entity["ttc-loader"].belt_speed == prototypes.entity["transport-belt"].belt_speed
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
    -- Floor 5 is too hot for bores without coolant.
    local hot = game.create_surface("ttc-floor-5", {width = 1, height = 1})
    tunnel.open_area(hot, {x = -6, y = -3}, {x = 6, y = 3}, "red-desert-0")
    hot_mk2 = hot.create_entity({name = "ttc-mk2-bore", position = {6, -1}, direction = east, force = "player", raise_built = true})
    hot_mk2.insert({name = "ttc-depleted-uranium-drill-head", count = 1})
    hot_mk2.insert({name = "coal", count = 10})
    hot_mk3 = hot.create_entity({name = "ttc-mk3-bore", position = {-4.5, -0.5}, direction = defines.direction.west, force = "player", raise_built = true})
    hot_mk3.insert({name = "ttc-depleted-uranium-drill-head", count = 1})
    hot_mk3.insert({name = "coal", count = 10})
    hot_mk3.set_fluid(1, {name = "ttc-coolant", amount = 200})
    -- One beside it on drilling mud: half speed.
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
    -- The vein bore's output, counted up before it's cleared.
    if V and V.valid then
      for _, item in pairs(V.get_output_inventory().get_contents()) do
        vein_drops[item.name] = (vein_drops[item.name] or 0) + item.count
      end
      V.get_output_inventory().clear()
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
        and seen.coal > 0 and seen.stone > 0 and seen.done > 0 and seen.done + seen.left == 500000, seen)
      remote.call("to-the-core", "set_core_drill_options", fluid_drill.unit_number, {read_outputs = false,
        read_hits_done = false})
    else
      check("turned off, a core drill's readings leave the wire", seen.stone == 0 and seen.done == 0
        and seen.heads > 0 and seen.left > 0, seen)
      local copied = remote.call("to-the-core", "get_settings", fluid_drill)
      check("a core drill's circuit options go with copy-paste and blueprints", copied and copied.read_inputs == true
        and copied.read_outputs == false and copied.read_hits_left == true, copied)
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
    local lane_status = lane_bore.custom_status and lane_bore.custom_status.label
    check("a lane bore moves itself, laying 2 belts a tile, until it runs out", lane_bore.position.x == lane_x + 2
      and lane_status and lane_status[1] == "ttc-status.needs-belts"
      and S.count_entities_filtered({name = "transport-belt", area = {{lane_x - 3, 83}, {lane_x + 5, 87}}}) == 4,
      {lane_bore.position, lane_status})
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
    check("a Mk2 has its loaders", S.count_entities_filtered({name = "ttc-loader", position = stocker.position, radius = 4}) > 0)
    remote.call("to-the-core", "set_bore_options", stocker.unit_number, {use_loaders = false})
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
    local flip_types = {}
    for _, loader in pairs(S.find_entities_filtered({name = "ttc-loader", position = flip_bore.position, radius = 2})) do
      flip_types[#flip_types + 1] = loader.loader_type
    end
    local under_chest = S.count_entities_filtered({name = "ttc-loader", position = crowded_chest.position})
    local crowded_loaders = S.count_entities_filtered({name = "ttc-loader", position = crowded_bore.position, radius = 2})
    check("a pushed bore puts no loader under what moved in", crowded_bore.position.x > 153
      and crowded_chest.position.x == crowded_bore.position.x - 1.5 and under_chest == 0 and crowded_loaders == 1,
      {crowded_bore.position, crowded_chest.position, under_chest, crowded_loaders})
    check("a pushed bore's loaders stay turned as they were", flip_bore.position.x > 153 and #flip_types == 2
      and flip_types[1] == "input" and flip_types[2] == "input", {flip_bore.position, flip_types})
    check("a bore starts again once it may mine walls", wall_shy.custom_status
      and wall_shy.custom_status.label[1] ~= "ttc-status.wall-ahead", wall_shy.custom_status)
    check("a bore with its loaders off drops them", stocker and stocker.valid
      and S.count_entities_filtered({name = "ttc-loader", position = stocker.position, radius = 4}) == 0)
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
      and tunnel.is_void(S, {x = lane_x + 1.5, y = 88.5}) and tunnel.is_void(S, {x = lane_x + 1.5, y = 89.5}), shy_status)
    remote.call("to-the-core", "set_bore_options", wall_shy.unit_number, {mine_walls = true})
  elseif tick == 11001 then
    -- From here on the vein bore stops at the vein it's in.
    if V and V.valid then
      remote.call("to-the-core", "set_bore_options", V.unit_number, {mine_veins = false})
    end
    -- Hits alternate between the vein (stone) and the plain rock beside it
    -- (floor 1's clay), so the drops mix.
    check("each tile yields its own drops", (vein_drops.stone or 0) > 0 and (vein_drops["ttc-clay"] or 0) > 0,
      vein_drops)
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
    check("the bore outputs that it can't move", T and T.get_signal({type = "virtual", name = "signal-X"},
      defines.wire_connector_id.circuit_red) == 1)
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
    check("bores without coolant are too hot on floor 5", hot_mk2.custom_status
      and hot_mk2.custom_status.label[1] == "ttc-status.too-hot")
    check("a Mk3 digs on floor 5", hot_mk3.crafting_progress > 0, hot_mk3.crafting_progress)
    local ratio = mud_mk3.crafting_progress / hot_mk3.crafting_progress
    check("a Mk3 on drilling mud digs at half speed", ratio > 0.4 and ratio < 0.6,
      {mud_mk3.crafting_progress, hot_mk3.crafting_progress})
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
    check("reaching floor 2 researches its technologies, and what waited only for it",
      game.forces.player.technologies["ttc-reach-floor-2"].researched
      and game.forces.player.technologies["military"].researched)
    local hot = game.surfaces["ttc-floor-5"]
    local uranium = hot and game.forces.player.get_item_production_statistics(hot).get_input_count("uranium-ore") or 0
    local player_force = game.forces.player
    check("counted goals wait to be chosen, whatever's been made", uranium > 0
      and not player_force.technologies["ttc-firearms"].researched
      and not player_force.technologies["ttc-water-pipes"].researched, uranium)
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
    local function travel(dx, dy, direction)
      return remote.call("to-the-core", "travel_target", S.index,
        {x = drill_position.x + dx, y = drill_position.y + dy}, direction)
    end
    local up = travel(-1, -2, defines.direction.west)
    local down = travel(2, 1, defines.direction.south)
    check("floor 1 stairs still lead up to the surface", up and up.surface_index == game.surfaces.nauvis.index, serpent.line(up))
    check("floor 1 pit stairs lead down to floor 2", down and floor_2 and down.surface_index == floor_2.index, serpent.line(down))
    local floor_fences = S.count_entities_filtered({name = {"ttc-shaft-fence-ns", "ttc-shaft-fence-we",
      "ttc-shaft-fence-short-ns", "ttc-shaft-fence-short-we"}, position = drill_position, radius = 3})
    check("a floor's pit is fenced all round: no falling from the stairs up", floor_fences == 4, floor_fences)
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
    local again = travel(2, 1, defines.direction.south)
    check("moving the shafts' stairs again leaves them as they were", again and floor_2
      and again.surface_index == floor_2.index
      and S.count_entities_filtered({name = "ttc-stairs", position = drill_position, radius = 3}) == 2
      and S.count_entities_filtered({name = {"ttc-shaft-fence-ns", "ttc-shaft-fence-we", "ttc-shaft-fence-short-ns",
        "ttc-shaft-fence-short-we"}, position = drill_position, radius = 3}) == 4
      and S.count_entities_filtered({name = "ttc-stairs-art", position = drill_position, radius = 4}) == 2,
      serpent.line(again))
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
      and not partner.minable_flag, {built_stairs and built_stairs.valid, partner ~= nil})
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
    -- A silo survey: a stake on the surface with floor 1's 13x13 dug out; a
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
    hole_test.progress_before = remote.call("to-the-core", "silo", game.forces.player.index)
    remote.call("to-the-core", "open_holes", nauvis.index, {{638, 598}})
    local rival = game.create_force("silo-rival")
    remote.call("to-the-core", "set_veins", false)
    local rival_stake = nauvis.create_entity({name = "ttc-silo-stake", position = {700.5, 600.5}, force = rival,
      raise_built = true})
    remote.call("to-the-core", "set_veins", true)
    hole_test.rival_had = remote.call("to-the-core", "silo", rival.index) ~= nil
    rival_stake.destroy({raise_destroy = true})
    hole_test.rival_index = rival.index
    -- Hole drills, powered: one on floor 1 with reinforced heads (80 hits a
    -- tile into floor 2), one on the surface over rock on floor 1.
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
  elseif tick == 21065 then
    -- The silo's surface shaft broken through whole (the stake is locked by
    -- now): its section appears.
    local nauvis = game.surfaces.nauvis
    local shaft = {}
    for x = 636, 644 do
      for y = 596, 604 do
        shaft[#shaft + 1] = {x, y}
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
  elseif tick == 21190 then
    local section = game.surfaces.nauvis.find_entity("ttc-silo-walls-0", {640.5, 600.5})
    hole_test.walls = section ~= nil
    if section then
      section.insert({name = "concrete", count = 400})
      section.insert({name = "steel-plate", count = 120})
    end
  elseif tick == 21200 then
    local section = game.surfaces.nauvis.find_entity("ttc-silo-walls-0", {640.5, 600.5})
    if section and section.is_crafting() then
      section.crafting_progress = 0.99
    end
  elseif tick == 21345 then
    -- The surface story done: the real rocket silo; floor 1's segment, once
    -- made, is carried up into it.
    local force = game.forces.player.index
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
      radius = 6})[1]
    check("a biter takes at most half its health falling: a small one survives", small ~= nil
      and hole_test.small_landed == "ttc-floor-1" and small.health > 7 and small.health < 8.5,
      {hole_test.small_landed, small and small.health})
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
      and floor_1_story.dug == 169 and floor_1_story.holes == 0 and before.stories[7].holes == nil,
      {before and before.position, hole_test.second_stake ~= nil, floor_1_story})
    local reserved = hole_test.reserved
    check("the silo's shaft is reserved on every story, but not the ring around it, nor for drills",
      reserved.surface_chest == false and reserved.floor_chest == false and reserved.apron_chest == true
      and reserved.drill == true, reserved)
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
    check("a hole drill over rock below says so", rock_label and rock_label[1] == "ttc-status.hole-rock-below"
      and nauvis.get_tile(620, 603).name ~= "ttc-hole", rock_label)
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
    -- It flips, like a chemical plant (and flips back for the checks below).
    air_exchanger.mirroring = true
    local flipped = air_exchanger.mirroring
    air_exchanger.mirroring = false
    check("an air exchanger can be flipped", flipped == true and air_exchanger.mirroring == false, flipped)
    -- And the rest of both mods' machines, like the base game's.
    local unflippable = {}
    for index, name in ipairs({"ttc-air-pump", "ttc-oil-separator", "ttc-core-drill", "ttc-mk1-bore", "ttc-mk2-bore",
      "ttc-mk3-bore", "ttc-burner-pusher", "ttc-electric-pusher"}) do
      local sample = game.surfaces.nauvis.create_entity({name = name, position = {200 + index * 8, -400},
        force = "player"})
      if sample then
        sample.mirroring = true
        if not sample.mirroring then
          unflippable[#unflippable + 1] = name
        end
        sample.destroy()
      else
        unflippable[#unflippable + 1] = name .. " (not placed)"
      end
    end
    check("the mods' machines with a direction can all be flipped", #unflippable == 0, unflippable)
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
    local low_room = {
      walk = top.can_place_entity({name = "character", position = {300.5, row}}),
      build = top.can_place_entity({name = "wooden-chest", position = {301.5, row}, force = "player"}),
      double = top.can_place_entity({name = "ttc-low-pipe", position = {300.5, row}, force = "player"}),
      rock = S.can_place_entity({name = "ttc-low-pipe", position = {900.5, 900.5}, force = "player"})
    }
    check("a low pipe can be walked on and built on, but not doubled up or laid on rock",
      low_room.walk and low_room.build and not low_room.double and not low_room.rock, low_room)
    -- Drawn on the floor, under what stands on them, in the shape of what
    -- they connect to: an end by the normal pipe, a straight run to the riser.
    local drawn_a = remote.call("to-the-core", "low_pipe_drawing", low_a)
    local drawn_b = remote.call("to-the-core", "low_pipe_drawing", low_b)
    check("low pipes are drawn on the floor, in the shape of what they connect to",
      drawn_a and drawn_a.render_layer == "floor" and drawn_a.sprite == "ttc-low-pipe-ending-right"
        and drawn_b and drawn_b.render_layer == "floor" and drawn_b.sprite:find("^ttc%-low%-pipe%-straight%-horizontal"),
      {drawn_a, drawn_b})
    local low_recipe = {}
    for _, ingredient in ipairs(prototypes.recipe["ttc-low-pipe"].ingredients) do
      low_recipe[ingredient.name] = ingredient.amount
    end
    local with_floor_3 = false
    for _, effect in ipairs(prototypes.technology["ttc-reach-floor-3"].effects) do
      with_floor_3 = with_floor_3 or effect.recipe == "ttc-low-pipe"
    end
    check("low pipes take an iron and a copper plate, and come with floor 3", low_recipe["iron-plate"] == 1
      and low_recipe["copper-plate"] == 1 and with_floor_3, low_recipe)
    local riser_results = prototypes.recipe["ttc-low-pipe-riser"].products
    check("the riser recipe makes two risers", #riser_results == 1 and riser_results[1].name == "ttc-low-pipe-riser"
      and riser_results[1].amount == 2, riser_results)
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
    for _, effect in ipairs(prototypes.technology["ttc-reach-floor-2"].effects) do
      unlocks_monitor = unlocks_monitor or effect.recipe == "ttc-pollution-monitor"
    end
    check("a pollution monitor shows and outputs its chunk's pollution, from floor 2", shown == 250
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
    local function foul_air(recipe)
      for _, ingredient in pairs(prototypes.recipe[recipe].ingredients) do
        if ingredient.name == "ttc-compressed-air" then
          return ingredient.amount, ingredient.minimum_temperature
        end
      end
    end
    local poison_air, poison_heat = foul_air("poison-capsule")
    local slowdown_air, slowdown_heat = foul_air("slowdown-capsule")
    check("poison and slowdown capsules take compressed air at 100 °C or more",
      poison_air == 1000 and slowdown_air == 500 and poison_heat == 100 and slowdown_heat == 100,
      {poison_air, poison_heat, slowdown_air, slowdown_heat})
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
    for i, name in ipairs({"gun-turret", "stone-wall", "gate"}) do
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
    check("turrets, walls and gates stand the surface", defences["gun-turret"] and defences["stone-wall"]
      and defences["gate"], defences)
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
  end
end)
