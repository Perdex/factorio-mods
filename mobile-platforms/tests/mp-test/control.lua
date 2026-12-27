-- Mobile Platforms on its own, in vanilla: its technologies, a push, a turn,
-- a builder's settings through a blueprint, builders laying tiles and
-- deconstructors taking buildings and tiles apart. Logs "MP PASS/FAIL" lines.
-- Each result also goes to script-output for tests/run.sh to sum up
-- (tests/checks.py); "DONE" once the last tick has run.
local results_file = "mp-checks.txt"
local last_tick = 1495

local function check(name, ok, detail)
  log("MP " .. (ok and "PASS " or "FAIL ") .. name .. " " .. serpent.line(detail or ""))
  helpers.write_file(results_file, (ok and "PASS\t" or "FAIL\t") .. name .. "\n", true)
end

local east = defines.direction.east
local unpushables, rival_pusher, rival_chest, rival_floor_pusher, rival_floor_chest
local s, floor_pusher, floor_chest, plain_pusher, plain_chest, turner, turned_chest, tree_pusher, tree,
  wooded_pusher, wooded_tree
local bystander, bystander_chest, rider, rider_pusher
local deconstructions = {}
local tile_builders = {}
local tile_takers = {}
local grower, grower_source
local long_builder
local reroute
local natural_takings = {}
local paver
local floor_over_concrete

-- What a character stands inside of, apart from itself and other characters.
local function overlapping(character)
  local box = character.bounding_box
  local layers = {}
  for layer in pairs(character.prototype.collision_mask.layers) do
    layers[#layers + 1] = layer
  end
  local found = {}
  for _, entity in pairs(character.surface.find_entities_filtered({collision_mask = layers,
    area = {{box.left_top.x + 0.01, box.left_top.y + 0.01}, {box.right_bottom.x - 0.01, box.right_bottom.y - 0.01}}})) do
    if entity.type ~= "character" then
      found[#found + 1] = entity.name
    end
  end
  return found
end

local function floor(x0, y0, x1, y1)
  local tiles = {}
  for x = x0, x1 do
    for y = y0, y1 do
      tiles[#tiles + 1] = {name = "ttc-mobile-floor", position = {x, y}}
    end
  end
  s.set_tiles(tiles)
end

script.on_event(defines.events.on_tick, function(event)
  local tick = event.tick
  if tick == last_tick then
    helpers.write_file(results_file, "DONE\n", true)
  end
  -- Whether each deconstructor's building was ever marked for deconstruction.
  for _, d in ipairs(deconstructions) do
    if d.building.valid and d.building.to_be_deconstructed() then
      d.marked = true
    end
  end
  if tick == 1 then
    s = game.surfaces.nauvis
    -- Flat ground to work on.
    local tiles = {}
    for x = -10, 40 do
      for y = -10, 20 do
        tiles[#tiles + 1] = {name = "grass-1", position = {x, y}}
      end
    end
    s.set_tiles(tiles)
    for _, entity in pairs(s.find_entities_filtered({area = {{-10, -10}, {41, 21}}, type = {"tree", "simple-entity",
      "resource", "cliff"}})) do
      entity.destroy()
    end
    local base_tech = prototypes.technology["mobile-platforms"]
    local unlocks = {}
    for _, effect in ipairs(base_tech.effects) do
      unlocks[effect.recipe] = true
    end
    check("science unlocks mobile floor, burner pushers and builders", base_tech.research_unit_count == 50
      and unlocks["ttc-mobile-floor"] and unlocks["ttc-burner-pusher"] and unlocks["ttc-builder-inserter"],
      unlocks)
    local base_inserter = prototypes.entity["inserter"]
    for _, name in ipairs({"ttc-builder-inserter", "ttc-deconstructor-inserter"}) do
      local inserter = prototypes.entity[name]
      check(name .. " is electric, as fast as an inserter, and needs electronics",
        inserter.electric_energy_source_prototype ~= nil and inserter.burner_prototype == nil
        and inserter.get_inserter_rotation_speed() == base_inserter.get_inserter_rotation_speed()
        and inserter.get_inserter_extension_speed() == base_inserter.get_inserter_extension_speed()
        and prototypes.technology["mobile-platforms"].prerequisites["electronics"] ~= nil)
    end
    check("the electric pusher and rotator come later",
      prototypes.technology["mobile-platforms-2"].prerequisites["mobile-platforms"] ~= nil)
    -- A burner pusher on a 2x1 platform with a chest.
    floor(0, 0, 1, 0)
    floor_pusher = s.create_entity({name = "ttc-burner-pusher", position = {0.5, 0.5}, direction = east,
      force = "player", raise_built = true})
    floor_pusher.insert({name = "coal", count = 5})
    floor_chest = s.create_entity({name = "iron-chest", position = {1.5, 0.5}, force = "player"})
    -- A burner pusher on a 2x1 platform, concrete and a stone path ahead.
    local ground = {}
    for x = 40, 52 do
      ground[#ground + 1] = {name = "grass-1", position = {x, 24}}
    end
    s.set_tiles(ground)
    for _, entity in pairs(s.find_entities_filtered({area = {{40, 23}, {53, 26}}, type = {"tree", "simple-entity",
      "cliff"}})) do
      entity.destroy()
    end
    s.set_tiles({{name = "concrete", position = {42, 24}}, {name = "stone-path", position = {43, 24}}})
    floor(40, 24, 41, 24)
    paver = s.create_entity({name = "ttc-burner-pusher", position = {40.5, 24.5}, direction = east,
      force = "player", raise_built = true})
    paver.insert({name = "coal", count = 5})
    -- A burner pusher off mobile floor, with a chest in front.
    plain_pusher = s.create_entity({name = "ttc-burner-pusher", position = {0.5, 5.5}, direction = east,
      force = "player", raise_built = true})
    plain_pusher.insert({name = "coal", count = 5})
    plain_chest = s.create_entity({name = "iron-chest", position = {1.5, 5.5}, force = "player"})
    -- A burner pusher facing a tree, and one on a platform with a tree on it.
    tree_pusher = s.create_entity({name = "ttc-burner-pusher", position = {0.5, 10.5}, direction = east,
      force = "player", raise_built = true})
    tree_pusher.insert({name = "coal", count = 5})
    tree = s.create_entity({name = "tree-01", position = {1.5, 10.5}})
    floor(0, 14, 2, 14)
    wooded_pusher = s.create_entity({name = "ttc-burner-pusher", position = {0.5, 14.5}, direction = east,
      force = "player", raise_built = true})
    wooded_pusher.insert({name = "coal", count = 5})
    wooded_tree = s.create_entity({name = "tree-01", position = {2.5, 14.5}})
    -- Pushers facing a rock, a piece of wreckage and a cliff: each placed
    -- first (cliffs snap to a grid of their own), the pusher just west of it.
    unpushables = {}
    for i, spec in ipairs({{name = "huge-rock"}, {name = "crash-site-spaceship-wreck-small-1"},
      {name = "cliff", cliff_orientation = "west-to-east"}}) do
      spec.position = {8, 18 + i * 8}
      spec.force = spec.name:find("crash") and "neutral" or nil
      local thing = s.create_entity(spec)
      local box = thing.bounding_box
      local pusher = s.create_entity({name = "ttc-burner-pusher", direction = east, force = "player",
        position = {math.floor(box.left_top.x) - 0.5, math.floor(thing.position.y) + 0.5}, raise_built = true})
      pusher.insert({name = "coal", count = 5})
      unpushables[#unpushables + 1] = {pusher = pusher, thing = thing, x = thing.position.x, start = pusher.position.x}
    end
    -- A rival force's chests, one in front of a pusher and one on a
    -- platform; with "push other forces' buildings" off.
    local rival = game.create_force("rival")
    remote.call("mobile-platforms", "set_push_foreign", false)
    rival_pusher = s.create_entity({name = "ttc-burner-pusher", position = {20.5, 0.5}, direction = east,
      force = "player", raise_built = true})
    rival_pusher.insert({name = "coal", count = 5})
    rival_chest = s.create_entity({name = "iron-chest", position = {21.5, 0.5}, force = rival})
    floor(20, 4, 21, 4)
    rival_floor_pusher = s.create_entity({name = "ttc-burner-pusher", position = {20.5, 4.5}, direction = east,
      force = "player", raise_built = true})
    rival_floor_pusher.insert({name = "coal", count = 5})
    rival_floor_chest = s.create_entity({name = "iron-chest", position = {21.5, 4.5}, force = rival})
    -- A powered rotator on a 3x3 platform with a chest, asked to turn.
    s.create_entity({name = "mp-test-generator", position = {20.5, 10.5}, force = "player"})
    s.create_entity({name = "mp-test-pole", position = {20.5, 10.5}, force = "player"})
    floor(19, 9, 21, 11)
    turner = s.create_entity({name = "ttc-rotator", position = {20.5, 10.5}, force = "player", raise_built = true})
    turned_chest = s.create_entity({name = "iron-chest", position = {21.5, 10.5}, force = "player"})
    remote.call("mobile-platforms", "rotate_platform", turner.unit_number, "clockwise")
    -- A builder inserter through a blueprint.
    local builder = s.create_entity({name = "ttc-builder-inserter", position = {30.5, 0.5},
      direction = defines.direction.west, force = "player", raise_built = true})
    remote.call("mobile-platforms", "set_builder_options", builder.unit_number, {rotation = 3, side = "right",
      long = true})
    local inventory = game.create_inventory(1)
    inventory.insert({name = "blueprint"})
    local mapping = inventory[1].create_blueprint({surface = s, force = "player", area = {{30, 0}, {31, 1}}})
    remote.call("mobile-platforms", "tag_blueprint", inventory[1], mapping)
    local ghost = inventory[1].build_blueprint({surface = s, force = "player", position = {34.5, 0.5},
      build_mode = defines.build_mode.forced})[1]
    local _, built = ghost.revive({raise_revive = true})
    local settings = built and remote.call("mobile-platforms", "get_settings", built)
    check("a builder's settings go through a blueprint", settings and settings.rotation == 3
      and settings.side == "right" and settings.long == true, settings)
    inventory.destroy()
    -- Builders with tiles: stone bricks onto grass and onto concrete (a
    -- placed tile: left alone), landfill onto grass (refused, as by hand) and
    -- onto water.
    for i, case in ipairs({
      {item = "stone-brick", ground = "grass-1", expect = "stone-path", used = 1},
      {item = "stone-brick", ground = "concrete", expect = "concrete", used = 0},
      {item = "landfill", ground = "grass-1", expect = "grass-1", used = 0},
      {item = "landfill", ground = "water", expect = "landfill", used = 1},
      {item = "ttc-mobile-floor", ground = "grass-1", expect = "ttc-mobile-floor", used = 1},
      {item = "ttc-mobile-floor", ground = "ttc-mobile-floor", expect = "ttc-mobile-floor", used = 0},
      {item = "ttc-mobile-floor", ground = "concrete", expect = "ttc-mobile-floor", used = 1}
    }) do
      local placer = s.create_entity({name = "ttc-builder-inserter", position = {36.5, -12.5 + i * 3},
        direction = east, force = "player", raise_built = true})
      local source = s.create_entity({name = "iron-chest", position = placer.pickup_position, force = "player"})
      source.insert({name = case.item, count = 5})
      local drop = {x = math.floor(placer.drop_position.x), y = math.floor(placer.drop_position.y)}
      s.set_tiles({{name = case.ground, position = drop}})
      tile_builders[i] = {source = source, drop = drop, case = case, placer = placer}
    end
    -- Deconstructors, each with a building at its pickup spot and a chest
    -- where it drops: an iron chest of plates (marked for deconstruction as
    -- it starts), and with marking off, a fuelled stone furnace.
    for i, case in ipairs({
      {name = "iron-chest", contents = {{name = "iron-plate", count = 3}}, mark = true},
      {name = "stone-furnace", contents = {{name = "coal", count = 2}}, mark = false}
    }) do
      local taker = s.create_entity({name = "ttc-deconstructor-inserter", position = {0.5, -6.5 + i * 3},
        direction = east, force = "player", raise_built = true})
      remote.call("mobile-platforms", "set_deconstructor_options", taker.unit_number, {mark = case.mark})
      local pickup, drop = taker.pickup_position, taker.drop_position
      local building = s.create_entity({name = case.name, position = pickup, force = "player"})
      for _, stack in ipairs(case.contents) do
        building.insert(stack)
      end
      local into = s.create_entity({name = "wooden-chest", position = drop, force = "player"})
      deconstructions[i] = {taker = taker, building = building, into = into, case = case}
    end
    -- Deconstructors with a tree and a rock at their pickup spots, as they
    -- grow: off the tile's middle (the tree's trunk doesn't cover it).
    for _, found in pairs(s.find_entities_filtered({area = {{58, -12}, {64, -4}}})) do
      if found.type ~= "character" then
        found.destroy()
      end
    end
    for i, case in ipairs({
      {name = "tree-01", offset = {0.45, -0.35}, item = "wood"},
      {name = "big-rock", offset = {0.5, 0.5}, item = "stone"}
    }) do
      local taker = s.create_entity({name = "ttc-deconstructor-inserter", position = {61.5, -12.5 + i * 3},
        direction = east, force = "player", raise_built = true})
      local pickup = taker.pickup_position
      local natural = s.create_entity({name = case.name,
        position = {math.floor(pickup.x) + 0.5 + case.offset[1], math.floor(pickup.y) + 0.5 + case.offset[2]}})
      local into = s.create_entity({name = "wooden-chest", position = taker.drop_position, force = "player"})
      natural_takings[i] = {natural = natural, into = into, case = case}
    end
    -- Deconstructors over tiles on grass: mobile floor and stone path (taken
    -- up, grass left), grass itself (nothing to take) and mobile floor under
    -- another force's chest (left alone).
    local rival_force = game.forces["mp-rival"] or game.create_force("mp-rival")
    for i, case in ipairs({
      {tile = "ttc-mobile-floor", expect = "grass-1", item = "ttc-mobile-floor", count = 1},
      {tile = "stone-path", expect = "grass-1", item = "stone-brick", count = 1},
      {tile = "grass-1", expect = "grass-1"},
      {tile = "ttc-mobile-floor", expect = "ttc-mobile-floor", blocked = true}
    }) do
      local taker = s.create_entity({name = "ttc-deconstructor-inserter", position = {4.5, -9.5 + i * 2},
        direction = east, force = "player", raise_built = true})
      local pickup = {x = math.floor(taker.pickup_position.x), y = math.floor(taker.pickup_position.y)}
      s.set_tiles({{name = "grass-1", position = pickup}})
      s.set_tiles({{name = case.tile, position = pickup}})
      if case.blocked then
        s.create_entity({name = "wooden-chest", position = taker.pickup_position, force = rival_force})
      end
      local into = s.create_entity({name = "wooden-chest", position = taker.drop_position, force = "player"})
      tile_takers[i] = {pickup = pickup, into = into, case = case}
    end
    -- A stationary builder laying mobile floor behind a platform a pusher
    -- moves away from it: the platform grows as it goes.
    floor(12, -9, 12, -9)
    grower = s.create_entity({name = "ttc-burner-pusher", position = {12.5, -8.5}, direction = east,
      force = "player", raise_built = true})
    grower.insert({name = "coal", count = 5})
    local layer = s.create_entity({name = "ttc-builder-inserter", position = {10.5, -8.5},
      direction = defines.direction.west,
      force = "player", raise_built = true})
    grower_source = s.create_entity({name = "iron-chest", position = layer.pickup_position, force = "player"})
    grower_source.insert({name = "ttc-mobile-floor", count = 20})
    -- A long-handed builder: picks up two tiles behind, builds two in front.
    long_builder = s.create_entity({name = "ttc-builder-inserter", position = {24.5, -6.5}, direction = defines.direction.west,
      force = "player", raise_built = true})
    remote.call("mobile-platforms", "set_builder_options", long_builder.unit_number, {long = true})
    local long_source = s.create_entity({name = "iron-chest", position = long_builder.pickup_position, force = "player"})
    long_source.insert({name = "wooden-chest", count = 1})
    -- A builder on a platform laying a pole just off it, between pole A on
    -- the platform and pole B off it, wired copper and red: the wires go
    -- through the new pole. B's wire to F, off the platform, stays.
    for _, found in pairs(s.find_entities_filtered({area = {{40, -23}, {55, -17}}})) do
      if found.type ~= "character" then
        found.destroy()
      end
    end
    floor(50, -21, 52, -19)
    local wiring = s.create_entity({name = "ttc-builder-inserter", position = {50.5, -20.5}, direction = east,
      force = "player", raise_built = true})
    local pole_source = s.create_entity({name = "iron-chest", position = wiring.pickup_position, force = "player"})
    pole_source.insert({name = "small-electric-pole", count = 1})
    reroute = {drop = wiring.drop_position}
    for key, x in pairs({a = 52.5, b = 46.5, f = 42.5}) do
      reroute[key] = s.create_entity({name = "small-electric-pole", position = {x, key == "a" and -19.5 or -20.5},
        force = "player"})
    end
    for _, id in ipairs({defines.wire_connector_id.pole_copper, defines.wire_connector_id.circuit_red}) do
      for _, pair in ipairs({{"a", "b"}, {"b", "f"}}) do
        reroute[pair[1]].get_wire_connector(id, true).connect_to(reroute[pair[2]].get_wire_connector(id, true), false)
      end
    end
    -- A player standing where a pusher pushes a chest, and one riding a
    -- platform.
    local pushing = s.create_entity({name = "ttc-burner-pusher", position = {30.5, 8.5}, direction = east,
      force = "player", raise_built = true})
    pushing.insert({name = "coal", count = 5})
    bystander_chest = s.create_entity({name = "iron-chest", position = {31.5, 8.5}, force = "player"})
    bystander = s.create_entity({name = "character", position = {32.5, 8.5}, force = "player"})
    floor(30, 12, 31, 12)
    rider_pusher = s.create_entity({name = "ttc-burner-pusher", position = {30.5, 12.5}, direction = east,
      force = "player", raise_built = true})
    rider_pusher.insert({name = "coal", count = 5})
    rider = s.create_entity({name = "character", position = {31.5, 12.5}, force = "player"})
  elseif tick == 400 then
    check("a pusher moves its platform", floor_pusher.position.x > 0.5 and floor_chest.position.x > 1.5,
      {floor_pusher.position, floor_chest.position, floor_pusher.custom_status})
    check("off mobile floor, a pusher pushes the building in front", plain_pusher.position.x > 0.5
      and plain_chest.position.x > 1.5, {plain_pusher.position, plain_chest.position})
    local tree_label = tree_pusher.custom_status and tree_pusher.custom_status.label
    check("a pusher can't push a tree, and says so", tree.valid and tree.position.x == 1.5
      and tree_pusher.position.x == 0.5 and tree_label and tree_label[1] == "mobile-platforms-status.push-cant-move",
      tree_label)
    check("a platform with a tree on it doesn't move", wooded_tree.valid and wooded_tree.position.x == 2.5
      and wooded_pusher.position.x == 0.5, wooded_pusher.custom_status)
    for _, case in ipairs(unpushables) do
      local label = case.pusher.custom_status and case.pusher.custom_status.label
      check("a pusher can't push " .. case.thing.name, case.thing.valid and case.thing.position.x == case.x
        and case.pusher.position.x == case.start and label and label[1] == "mobile-platforms-status.push-cant-move",
        {label, case.pusher.position, case.thing.valid and case.thing.position, case.thing.valid and case.thing.bounding_box})
    end
    local rival_label = rival_pusher.custom_status and rival_pusher.custom_status.label
    check("with the setting off, a pusher leaves another force's building alone", rival_chest.position.x == 21.5
      and rival_label and rival_label[1] == "mobile-platforms-status.push-foreign", rival_label)
    check("with the setting off, a platform carrying one doesn't move", rival_floor_chest.position.x == 21.5,
      rival_floor_pusher.custom_status)
    remote.call("mobile-platforms", "set_push_foreign", true)
    check("a rotator turns its platform", turned_chest.position.x == 20.5 and turned_chest.position.y == 11.5,
      {turned_chest.position, turner.custom_status})
    check("a player a chest is pushed onto is nudged free", bystander_chest.position.x > 31.5
      and #overlapping(bystander) == 0, {bystander.position, bystander_chest.position, overlapping(bystander)})
    local ridden = rider.position.x - 31.5
    check("a player riding a platform goes along, not nudged", rider_pusher.position.x > 30.5
      and ridden == rider_pusher.position.x - 30.5 and rider.position.y == 12.5,
      {rider.position, rider_pusher.position})
  elseif tick == 20 then
    -- A laser ranger on open ground, a wall 5 tiles east and a chest 3 west;
    -- water between it and the wall, and south of it, which it doesn't see.
    s.request_to_generate_chunks({1, 50}, 3)
    s.force_generate_chunk_requests()
    for _, area in ipairs({{{-10, 18}, {10, 19}}, {{1, 19}, {2, 90}}}) do
      for _, found in pairs(s.find_entities_filtered({area = area})) do
        if found.type ~= "character" then
          found.destroy()
        end
      end
    end
    local open = {}
    for y = 19, 90 do
      open[#open + 1] = {name = "grass-1", position = {1, y}}
    end
    open[#open + 1] = {name = "water", position = {1, 25}}
    open[#open + 1] = {name = "water", position = {3, 18}}
    s.set_tiles(open)
    local wall = s.create_entity({name = "stone-wall", position = {5.5, 18.5}, force = "player"})
    local chest = s.create_entity({name = "wooden-chest", position = {-2.5, 18.5}, force = "player"})
    local laser = s.create_entity({name = "ttc-laser-ranger", position = {0.5, 18.5}, direction = east,
      force = "player", raise_built = true})
    local function measured()
      return remote.call("mobile-platforms", "read_laser_ranger", laser)
    end
    local function output()
      local filters = laser.get_control_behavior().get_section(1).filters
      return filters[1] and filters[1].value.name == "signal-R" and filters[1].min or nil
    end
    local east_reading, east_output = measured(), output()
    laser.direction = defines.direction.west
    local west_reading = measured()
    laser.teleport({1.5, 18.5})
    local moved_reading = measured()
    laser.direction = defines.direction.south
    local south_reading, south_output = measured(), output()
    check("a laser ranger reads the distance to the nearest building the way it's turned, as signal R, not seeing water", east_reading == 5
      and east_output == 5 and west_reading == 3 and moved_reading == 4 and south_reading == nil
      and south_output == nil, {east_reading, east_output, west_reading, moved_reading, south_reading})
    check("the laser ranger unlocks with the electric pusher and rotator", (function()
      for _, effect in ipairs(prototypes.technology["mobile-platforms-2"].effects) do
        if effect.recipe == "ttc-laser-ranger" then
          return true
        end
      end
      return false
    end)())
    laser.destroy({raise_destroy = true})
    wall.destroy()
    chest.destroy()
  elseif tick == 200 then
    local chest_case, furnace_case = deconstructions[1], deconstructions[2]
    check("a deconstructor marks the building for deconstruction as it starts emptying it",
      chest_case.marked and chest_case.into.get_item_count("iron-plate") > 0,
      {chest_case.marked, chest_case.into.get_item_count("iron-plate")})
    check("with marking off, it empties the building without marking it", not furnace_case.marked
      and furnace_case.into.get_item_count("coal") > 0, {furnace_case.marked, furnace_case.into.get_item_count("coal")})
    for _, t in ipairs(tile_builders) do
      local case = t.case
      local tile = s.get_tile(t.drop.x, t.drop.y).name
      check("a builder with " .. case.item .. " in front of " .. case.ground .. " leaves " .. case.expect,
        tile == case.expect and t.source.get_item_count(case.item) == 5 - case.used,
        {tile, t.source.get_item_count(case.item)})
    end
    local reach = math.abs(long_builder.pickup_position.x - long_builder.position.x)
    check("a long-handed builder picks up two tiles behind and builds two tiles in front", reach == 2
      and s.find_entity("wooden-chest", {26.5, -6.5}) ~= nil and s.find_entity("wooden-chest", {25.5, -6.5}) == nil,
      {long_builder.pickup_position, s.count_entities_filtered({area = {{25, -7}, {28, -6}}, name = "wooden-chest"})})
    -- The mobile floor laid over concrete, taken up by a deconstructor: the
    -- concrete comes back, and it takes that up too.
    local laid = tile_builders[#tile_builders]
    laid.placer.destroy({raise_destroy = true})
    local taker = s.create_entity({name = "ttc-deconstructor-inserter", position = {laid.drop.x - 0.5, laid.drop.y + 0.5},
      direction = east, force = "player", raise_built = true})
    floor_over_concrete = {drop = laid.drop,
      into = s.create_entity({name = "wooden-chest", position = taker.drop_position, force = "player"})}
    -- Turned: its hand keeps its reach.
    long_builder.direction = defines.direction.north
    for _, t in ipairs(tile_takers) do
      local case = t.case
      local tile = s.get_tile(t.pickup.x, t.pickup.y).name
      local contents = t.into.get_inventory(defines.inventory.chest).get_contents()
      check("a deconstructor over " .. case.tile .. (case.blocked and " under another force's chest" or "")
        .. " leaves " .. case.expect, tile == case.expect and (case.item and t.into.get_item_count(case.item) == case.count
          or not case.item and #contents == 0), {tile, contents})
    end
  elseif tick == 1400 then
    local passed = {s.get_tile(42, 24).name, s.get_tile(43, 24).name, s.get_tile(41, 24).name, paver.position.x, paver.custom_status}
    check("a platform puts back the concrete and stone path it went over", paver.position.x >= 44.5
      and passed[1] == "concrete" and passed[2] == "stone-path" and passed[3] == "grass-1", passed)
    local laid = s.count_tiles_filtered({area = {{9, -9}, {30, -8}}, name = "ttc-mobile-floor"})
    check("a stationary builder lays mobile floor behind a platform moving away, which grows as it goes",
      grower.position.x > 13.5 and laid > 2 and laid == 1 + 20 - grower_source.get_item_count("ttc-mobile-floor"),
      {grower.position, laid, grower_source.get_item_count("ttc-mobile-floor"), grower.custom_status})
    for _, d in ipairs(deconstructions) do
      local item = d.case.contents[1]
      check("a deconstructor empties a " .. d.case.name .. ", then takes it apart into its drop spot",
        not d.building.valid and d.into.get_item_count(item.name) == item.count
          and d.into.get_item_count(d.case.name) == 1,
        {d.building.valid, d.into.get_inventory(defines.inventory.chest).get_contents()})
    end
  elseif tick == 230 then
    for _, t in ipairs(natural_takings) do
      check("a deconstructor takes apart a " .. t.case.name .. " at its pickup spot, even off the tile's middle",
        t.natural and not t.natural.valid and t.into.get_item_count(t.case.item) > 0,
        {t.natural and t.natural.valid, t.into.get_inventory(defines.inventory.chest).get_contents()})
    end
    local drop_x, drop_y = math.floor(reroute.drop.x), math.floor(reroute.drop.y)
    local built = s.find_entities_filtered({name = "small-electric-pole",
      area = {{drop_x, drop_y}, {drop_x + 1, drop_y + 1}}})[1]
    local function wired(x, y, id)
      return x and y and x.valid and y.valid
        and x.get_wire_connector(id, true).is_connected_to(y.get_wire_connector(id, true)) or false
    end
    local states = {}
    for name, id in pairs({copper = defines.wire_connector_id.pole_copper, red = defines.wire_connector_id.circuit_red}) do
      states[name] = {a_b = wired(reroute.a, reroute.b, id), a_new = wired(reroute.a, built, id),
        new_b = wired(built, reroute.b, id), b_f = wired(reroute.b, reroute.f, id)}
    end
    local function rerouted(st)
      return not st.a_b and st.a_new and st.new_b and st.b_f
    end
    check("a pole a builder lays off its platform takes the wires from the platform's poles to the poles off it",
      built ~= nil and rerouted(states.copper) and rerouted(states.red), {reroute.drop, built ~= nil, states})
    local pickup, drop = long_builder.pickup_position, long_builder.drop_position
    check("a long-handed builder keeps its reach when turned", pickup.x == 24.5 and pickup.y == -8.5
      and math.abs(drop.y - long_builder.position.y) > 2, {pickup, drop})
  elseif tick == 460 then
    local tile = s.get_tile(floor_over_concrete.drop.x, floor_over_concrete.drop.y).name
    check("mobile floor a builder lays over concrete keeps it: a deconstructor takes up the floor, then the concrete",
      tile == "grass-1" and floor_over_concrete.into.get_item_count("ttc-mobile-floor") == 1
      and floor_over_concrete.into.get_item_count("concrete") == 1,
      {tile, floor_over_concrete.into.get_inventory(defines.inventory.chest).get_contents()})
    check("with the setting on, they go", rival_chest.position.x > 21.5 and rival_floor_chest.position.x > 21.5,
      {rival_chest.position, rival_floor_chest.position})
  end
end)
