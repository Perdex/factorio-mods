-- The rocket silo through the floors (SILO.md, shared/silo.lua). So far: the
-- survey. A stake on any story (the surface or a floor) marks the shaft, at
-- the same spot on every story (never over magma, within its round 13);
-- every story (the surface and floors 1 to the bottom one) gets its outline
-- drawn along the tiles to dig or break through (red) and the apron round
-- it to dig out (yellow). Nothing is refused there: once a story's shaft
-- is broken through and its apron dug out, whatever still stands or lies
-- in the shaft (a building, a floor tile) gets a warning, and once it's
-- clear the story's section appears. Mining the stake cancels the silo,
-- until a hole is broken through in it (holes there before the survey, a
-- core drill's pit say, don't count); then the stake stays.
local config = require("shared.silo")
local shaft_config = require("shared.shaft")
local holes = require("runtime.holes")
local holes_config = require("shared.holes")
local layer_configs = require("shared.layers")
local layers = require("runtime.layers")
local transfer = require("runtime.transfer")
local tunnel = require("runtime.tunnel")
local veins = require("runtime.veins")

local silo = {}

local outline_colours = {
  cleared = {r = 0.9, g = 0.7, b = 0.2, a = 0.6},
  shaft = {r = 0.9, g = 0.25, b = 0.15, a = 0.7}
}

local function records()
  storage.ttc.silos = storage.ttc.silos or {}
  return storage.ttc.silos
end

function silo.of_force(force)
  return records()[force.index]
end

-- The stories, top down: {index (0 for the surface), surface or nil if not
-- reached yet}.
local function stories(record)
  local list = {{index = 0, surface = game.surfaces[record.surface_index]}}
  for index = 1, config.bottom_floor do
    local layer = layer_configs[index]
    list[#list + 1] = {index = index, surface = layer and game.surfaces[layer.surface_name]}
  end
  return list
end

-- The square round the shaft as a world area.
local function shaft_area(record)
  local left_top, right_bottom = config.square(record.position, config.shaft_size)
  return {left_top = left_top, right_bottom = {x = right_bottom.x + 1, y = right_bottom.y + 1}}
end

-- Whether a floor's tile is dug out.
local function is_open(surface, tile)
  return tunnel.is_open(surface, {x = tile.x + 0.5, y = tile.y + 0.5})
end

-- Whether a box covers any of the round shaft's tiles (not just touches).
local function covers_shaft(record, box)
  local epsilon = 0.01
  local x, y = math.floor(record.position.x), math.floor(record.position.y)
  for tx = math.floor(box.left_top.x + epsilon), math.ceil(box.right_bottom.x - epsilon) - 1 do
    for ty = math.floor(box.left_top.y + epsilon), math.ceil(box.right_bottom.y - epsilon) - 1 do
      if config.in_shaft(tx - x, ty - y) then
        return true
      end
    end
  end
  return false
end

-- Magma ---------------------------------------------------------------------------
-- Pockets of magma (floor 6's) follow from the map seed (runtime/veins.lua),
-- so they're known before anything is dug, even before the floor is reached.

-- The floors down to the bottom one that have magma pockets, each as what
-- veins.at needs of a surface.
local function magma_floors()
  local list = {}
  for index = 1, math.min(config.bottom_floor, #layer_configs) do
    local layer = layer_configs[index]
    for _, vein in ipairs(layer.veins or {}) do
      if vein.magma then
        local surface = game.surfaces[layer.surface_name]
        list[#list + 1] = {name = layer.surface_name, index = surface and surface.index or 0}
        break
      end
    end
  end
  return list
end

-- Whether any floor has magma at the tile.
function silo.magma_at(position)
  for _, floor in ipairs(magma_floors()) do
    local vein = veins.at(floor, position)
    if vein and vein.magma then
      return true
    end
  end
  return false
end

-- Whether a silo with its middle at `position` would have magma in its
-- round 13.
function silo.magma_in(position)
  local floors = magma_floors()
  if #floors == 0 then
    return false
  end
  local x, y = math.floor(position.x), math.floor(position.y)
  for _, offset in ipairs(config.disc(config.cleared_radius)) do
    for _, floor in ipairs(floors) do
      local vein = veins.at(floor, {x = x + offset.x + 0.5, y = y + offset.y + 0.5})
      if vein and vein.magma then
        return true
      end
    end
  end
  return false
end

-- Outlines ------------------------------------------------------------------------

-- The outline of a set of tiles (offsets from the middle tile, `inside`
-- says whether one is in), along the tiles' own edges: each run of edges
-- between a tile in and one out, as one line {from, to} in offsets from the
-- middle tile's left top corner.
local function tile_outline(radius)
  local inside = {}
  for _, offset in ipairs(config.disc(radius)) do
    inside[offset.x .. "," .. offset.y] = true
  end
  local function is_in(x, y)
    return inside[x .. "," .. y] == true
  end
  local reach = math.floor(radius) + 1
  local lines = {}
  -- Horizontal edges: the line at y between rows y - 1 and y.
  for y = -reach, reach + 1 do
    local start
    for x = -reach, reach + 1 do
      local edge = is_in(x, y - 1) ~= is_in(x, y)
      if edge and not start then
        start = x
      elseif not edge and start then
        lines[#lines + 1] = {{start, y}, {x, y}}
        start = nil
      end
    end
  end
  -- Vertical edges: the line at x between columns x - 1 and x.
  for x = -reach, reach + 1 do
    local start
    for y = -reach, reach + 1 do
      local edge = is_in(x - 1, y) ~= is_in(x, y)
      if edge and not start then
        start = y
      elseif not edge and start then
        lines[#lines + 1] = {{x, start}, {x, y}}
        start = nil
      end
    end
  end
  return lines
end
local shaft_outline = tile_outline(config.shaft_radius)
local cleared_outline = tile_outline(config.cleared_radius)
silo.shaft_outline = shaft_outline

-- How the outlines are drawn: saves drawn another way are drawn again.
local outline_style = 2

-- Every story's outline: the shaft to dig or break through, tile by tile
-- (red), and the apron round it (yellow), room for what feeds it.
local function draw(record, surface)
  record.drawn = record.drawn or {}
  if record.drawn[surface.index] then
    return
  end
  local ids = {}
  local x, y = math.floor(record.position.x), math.floor(record.position.y)
  for _, outline in ipairs({{lines = cleared_outline, colour = outline_colours.cleared},
    {lines = shaft_outline, colour = outline_colours.shaft}}) do
    for _, line in ipairs(outline.lines) do
      local object = rendering.draw_line({color = outline.colour, width = 3, surface = surface,
        from = {x + line[1][1], y + line[1][2]}, to = {x + line[2][1], y + line[2][2]},
        draw_on_ground = true, forces = {record.force_index}})
      ids[#ids + 1] = object.id
    end
  end
  local label = rendering.draw_text({text = {"ttc.silo-outline"}, surface = surface,
    target = {record.position.x, record.position.y}, color = outline_colours.shaft, scale = 2,
    alignment = "center", vertical_alignment = "middle", draw_on_ground = true, forces = {record.force_index}})
  ids[#ids + 1] = label.id
  record.drawn[surface.index] = ids
end

-- Takes the outlines away (and any warnings, drawn again at the next look).
local function erase(record)
  for _, group in ipairs({record.drawn or {}, record.warnings or {}}) do
    for _, ids in pairs(group) do
      for _, id in ipairs(ids) do
        local object = rendering.get_object_by_id(id)
        if object then
          object.destroy()
        end
      end
    end
  end
  record.drawn = {}
  record.warnings = {}
end

-- Progress ------------------------------------------------------------------------

-- Each story's progress: holes in the round shaft (all but the bottom); the
-- bottom floor, its shaft dug out (by the holes above it, or bores). The
-- apron needn't be dug: only for room to feed the section, or drills on
-- several floors at once.
function silo.progress(record)
  local tiles = config.shaft_tiles(record.position)
  local apron = config.apron_tiles(record.position)
  local result = {}
  for _, story in ipairs(stories(record)) do
    local entry = {index = story.index, reached = story.surface ~= nil, needs = (record.waiting or {})[story.index]}
    local section = (record.sections or {})[story.index]
    if section and section.entity and section.entity.valid then
      entry.stage = section.stage
      entry.crafting = section.entity.crafting_progress
      if section.entity.type == "rocket-silo" then
        entry.ready = section.entity.rocket_silo_status == defines.rocket_silo_status.rocket_ready
      else
        entry.ready = section.stage == "segment"
          and section.entity.get_inventory(defines.inventory.crafter_output).get_item_count() > 0
      end
    end
    local surface = story.surface
    if story.index == config.bottom_floor then
      entry.dug, entry.dug_total = 0, #tiles
      if surface then
        for _, tile in ipairs(tiles) do
          if tunnel.is_open(surface, {x = tile.x + 0.5, y = tile.y + 0.5}) then
            entry.dug = entry.dug + 1
          end
        end
      end
    end
    if story.index < config.bottom_floor then
      entry.holes, entry.holes_total = 0, #tiles
      if surface then
        for _, tile in ipairs(tiles) do
          if holes.is_hole(surface, tile.x, tile.y) then
            entry.holes = entry.holes + 1
          end
        end
      end
    end
    -- A floor's apron, to dig out round it.
    if story.index > 0 then
      entry.apron, entry.apron_total = 0, #apron
      if surface then
        for _, tile in ipairs(apron) do
          if is_open(surface, tile) then
            entry.apron = entry.apron + 1
          end
        end
      end
    end
    entry.blocked = (record.blocked or {})[story.index]
    result[#result + 1] = entry
  end
  return result
end

-- Sections ------------------------------------------------------------------------
-- Once a story's shaft is open (all bare holes, nothing standing in it, the
-- stairs of a core drill's pit taken up too; floor 6: dug out), its section
-- appears: walls, then fit-out,
-- then making its rocket segment, each a machine swapped for the next as its
-- recipe finishes. A section gets its stage's recipe (locked: the player
-- can't change it) only once that's unlocked; until then it stands with none,
-- in its stage's look, and takes nothing in. Each story goes ahead on its own.

local section_names = {}
for story in pairs(config.stories) do
  for _, stage in ipairs(config.stages) do
    section_names[#section_names + 1] = config.section_name(stage, story)
  end
end
silo.section_names = section_names

local carry_up

local function next_stage(stage)
  for index, name in ipairs(config.stages) do
    if name == stage then
      return config.stages[index + 1]
    end
  end
end

-- What doesn't keep a section out: it moves, or falls, or is nothing much.
local passing = {character = true, unit = true, ["item-entity"] = true, fish = true, corpse = true,
  ["character-corpse"] = true, ["entity-ghost"] = true, ["tile-ghost"] = true}

-- Whether a story is dug: its shaft broken through (the bottom story's dug
-- out), and on a floor the apron round it dug out too. The surface's apron
-- is ordinary ground.
local function dug(record, story, surface)
  for _, tile in ipairs(config.shaft_tiles(record.position)) do
    if story < config.bottom_floor then
      if not holes.is_hole(surface, tile.x, tile.y) then
        return false
      end
    elseif not is_open(surface, tile) then
      return false
    end
  end
  if story > 0 then
    -- (A hole in the apron counts as dug: it only wants scaffolding over
    -- it, which in_the_way asks for.)
    for _, tile in ipairs(config.apron_tiles(record.position)) do
      if not (is_open(surface, tile) or holes.is_hole(surface, tile.x, tile.y)) then
        return false
      end
    end
  end
  return true
end

-- What keeps a dug story's section out: buildings standing over the shaft
-- (the stake aside), floor tiles laid in it (scaffolding, mobile floor,
-- concrete: any tile something places), and bare holes in the apron round
-- it (fine once scaffolding covers them). {entities = {...}, tiles = {...}}.
local function in_the_way(record, surface)
  local found = {entities = {}, tiles = {}}
  local area = shaft_area(record)
  for _, entity in pairs(surface.find_entities_filtered({area = {area.left_top, area.right_bottom}})) do
    if entity.name ~= config.stake and not passing[entity.type] and next(entity.prototype.collision_mask.layers)
      and covers_shaft(record, entity.bounding_box) then
      found.entities[#found.entities + 1] = entity
    end
  end
  for _, tile in ipairs(config.shaft_tiles(record.position)) do
    local placed_by = surface.get_tile(tile.x, tile.y).prototype.items_to_place_this
    if placed_by and #placed_by > 0 then
      found.tiles[#found.tiles + 1] = tile
    end
  end
  for _, tile in ipairs(config.apron_tiles(record.position)) do
    if surface.get_tile(tile.x, tile.y).name == holes_config.tile then
      found.tiles[#found.tiles + 1] = tile
    end
  end
  return found
end

-- Warnings on what's in the way, for the force that's building the silo:
-- drawn afresh at each look, gone once nothing is.
local function clear_warnings(record, story)
  record.warnings = record.warnings or {}
  for _, id in ipairs(record.warnings[story] or {}) do
    local object = rendering.get_object_by_id(id)
    if object then
      object.destroy()
    end
  end
  record.warnings[story] = nil
end

local function warn(record, story, surface, found)
  clear_warnings(record, story)
  local ids = {}
  local function draw_at(target)
    ids[#ids + 1] = rendering.draw_sprite({sprite = "utility/warning_icon", target = target, surface = surface,
      forces = {record.force_index}, x_scale = 0.5, y_scale = 0.5, render_layer = "entity-info-icon-above"}).id
  end
  for _, entity in ipairs(found.entities) do
    draw_at(entity)
  end
  for _, tile in ipairs(found.tiles) do
    draw_at({tile.x + 0.5, tile.y + 0.5})
  end
  record.warnings[story] = ids
end

-- The pit and landing markers of core drills' shafts under the section go:
-- their holes are the silo's now.
local shaft_markers = {}
for _, axis in ipairs(shaft_config.axes) do
  shaft_markers[#shaft_markers + 1] = shaft_config.top_name(axis)
  shaft_markers[#shaft_markers + 1] = shaft_config.bottom_name(axis)
end

-- Whether a story's stage is unlocked: its recipe, by its technology
-- (shared/silo.lua). Until then the story waits, and says what for.
local function unlocked(record, stage, story)
  local recipe = game.forces[record.force_index].recipes[config.stage_recipe(stage, story)]
  return recipe and recipe.enabled
end

-- A section's recipe, once its stage is unlocked; until then a placeholder
-- naming the technology it waits for (takes nothing, never runs). Locked
-- either way, so the player can't pick one. Returns whether it has its
-- stage's recipe.
local function set_recipe(record, section, story)
  local entity = section.entity
  entity.recipe_locked = true
  local current = entity.get_recipe()
  local wanted = config.stage_recipe(section.stage, story)
  if current and current.name == wanted then
    return true
  end
  if unlocked(record, section.stage, story) then
    entity.set_recipe(wanted)
    return true
  end
  local placeholder = config.placeholder_recipe(config.stage_technology(section.stage, story))
  if not (current and current.name == placeholder) then
    entity.set_recipe(placeholder)
  end
  return false
end

local function place_section(record, story, stage, surface)
  local entity = surface.create_entity({name = config.section_name(stage, story), position = record.position,
    force = game.forces[record.force_index]})
  if entity then
    entity.destructible = false
    record.sections[story] = {stage = stage, entity = entity}
    set_recipe(record, record.sections[story], story)
    local x, y = math.floor(record.position.x), math.floor(record.position.y)
    for _, rim in ipairs(config.rims) do
      local spot = {x = record.position.x + rim.offset.x, y = record.position.y + rim.offset.y}
      if not surface.find_entity(rim.name, spot) then
        surface.create_entity({name = rim.name, position = spot})
      end
    end
    local area = shaft_area(record)
    for _, marker in pairs(surface.find_entities_filtered({name = shaft_markers,
      area = {area.left_top, area.right_bottom}})) do
      if config.in_shaft(math.floor(marker.position.x) - x, math.floor(marker.position.y) - y) then
        marker.destroy()
      end
    end
  end
  return entity
end

-- Leftover ingredients of a finished stage go on the ground beside it.
local function spill_leftovers(entity)
  local beside = {x = entity.position.x + config.shaft_size / 2 + 1, y = entity.position.y}
  local inventory = entity.get_inventory(defines.inventory.crafter_input)
  for _, item in ipairs(inventory and inventory.get_contents() or {}) do
    entity.surface.spill_item_stack({position = beside, stack = item, allow_belts = false})
  end
end

-- A floor's finished segment goes up to the rocket silo, one at a time
-- (each story keeps one more waiting in its own output).
carry_up = function(record, story, entity)
  local top = (record.sections or {})[0]
  local rocket_silo = top and top.stage == "segment" and top.entity
  if not (rocket_silo and rocket_silo.valid) then
    return
  end
  local item = config.segment_item(story)
  local output = entity.get_inventory(defines.inventory.crafter_output)
  local input = rocket_silo.get_inventory(defines.inventory.crafter_input)
  if output.get_item_count(item) > 0 and input.get_item_count(item) == 0 and input.insert({name = item, count = 1}) > 0 then
    output.remove({name = item, count = 1})
  end
end

local function tend_sections(record)
  record.sections = record.sections or {}
  record.waiting = {}
  -- Per story not yet built: how many things are in its way.
  record.blocked = {}
  for _, story in ipairs(stories(record)) do
    local surface = story.surface
    local section = record.sections[story.index]
    if section then
      local entity = section.entity
      if not (entity and entity.valid) then
        if surface then
          place_section(record, story.index, section.stage, surface)
        end
      elseif not set_recipe(record, section, story.index) then
        -- In its stage's look, its recipe a placeholder until its technology
        -- is done.
        record.waiting[story.index] = config.stage_technology(section.stage, story.index)
      elseif section.stage == "segment" and story.index > 0 then
        carry_up(record, story.index, entity)
      elseif section.stage ~= "segment" and entity.products_finished >= 1 then
        -- Done: the next stage's section goes in at once, recipe or not.
        spill_leftovers(entity)
        entity.destroy()
        local stage = next_stage(section.stage)
        local placed = place_section(record, story.index, stage, surface)
        if placed and placed.get_recipe().name ~= config.stage_recipe(stage, story.index) then
          record.waiting[story.index] = config.stage_technology(stage, story.index)
        end
      end
    elseif surface and dug(record, story.index, surface) then
      record.opened = true
      local found = in_the_way(record, surface)
      local count = #found.entities + #found.tiles
      record.blocked[story.index] = count > 0 and count or nil
      if count > 0 then
        warn(record, story.index, surface, found)
      elseif not unlocked(record, "walls", story.index) then
        record.waiting[story.index] = config.lining
      else
        if story.index == (record.stake_story or 0) and record.stake and record.stake.valid then
          record.stake.destroy()
          record.stake = nil
        end
        place_section(record, story.index, "walls", surface)
      end
    end
    if not record.blocked[story.index] then
      clear_warnings(record, story.index)
    end
  end
end

-- Researches a condition technology once `met` and its prerequisites are
-- done, as a floor's arrival is.
local function research_when(record, name, met)
  local force = game.forces[record.force_index]
  local technology = force and force.technologies[name]
  if not (met and technology and technology.enabled) or technology.researched then
    return
  end
  for _, prerequisite in pairs(technology.prerequisites) do
    if not prerequisite.researched then
      return
    end
  end
  technology.researched = true
end

-- Whether every level is fitted out: its fit-out done (the segment's
-- section, waiting for the rocket's stage or making segments).
local function all_fitted_out(record)
  for story = 0, config.bottom_floor do
    local section = (record.sections or {})[story]
    local entity = section and section.entity
    if not (entity and entity.valid) then
      return false
    end
    if section.stage ~= "segment" and not (section.stage == "fit-out" and entity.products_finished >= 1) then
      return false
    end
  end
  return true
end

-- Lining (2/4) comes once a level of the shaft is broken through; the
-- rocket (4/4) once every level is fitted out.
local function research_conditions(record)
  research_when(record, config.lining, record.opened)
  research_when(record, config.rocket_technology, all_fitted_out(record))
end

-- For the engine test (stages take minutes): puts a story's section at a
-- stage now, and runs the sections' upkeep once.
function silo.set_stage(record, story, stage)
  record.sections = record.sections or {}
  local section = record.sections[story]
  if section and section.entity and section.entity.valid then
    section.entity.destroy()
  end
  local surface = stories(record)[story + 1].surface
  return surface and place_section(record, story, stage, surface) ~= nil
end

function silo.tend(record)
  tend_sections(record)
  research_conditions(record)
end

-- Every stage a story has reached, its technology researched: for saves
-- from before stages waited for them.
function silo.research_built_stages()
  for force_index, record in pairs(records()) do
    local force = game.forces[force_index]
    for story, section in pairs(force and record.sections or {}) do
      for _, stage in ipairs(config.stages) do
        local technology = force.technologies[config.stage_technology(stage, story)]
        if technology and not technology.researched then
          technology.researched = true
        end
        if stage == section.stage then
          break
        end
      end
    end
  end
end

-- A stage's technology done: what waited for it goes ahead at once.
function silo.on_research_finished(event)
  local record = records()[event.research.force.index]
  if record and game.surfaces[record.surface_index] then
    tend_sections(record)
  end
end

-- Building ------------------------------------------------------------------------

local function refuse(entity, player, reason)
  local surface, position = entity.surface, entity.position
  if entity.type == "entity-ghost" then
    entity.destroy()
  else
    local items = entity.prototype.items_to_place_this
    local name = items and items[1] and items[1].name
    entity.destroy()
    if name then
      transfer.give_back(player, {name = name, count = 1}, surface, position)
    end
  end
  if player then
    player.create_local_flying_text({text = {"ttc." .. reason}, position = position})
  end
end

-- A stake goes on any story, the surface or a floor down to the bottom one:
-- the shaft is at the same spot on all of them.
local function place_stake(entity, player)
  local _, floor = layers.of_surface(entity.surface)
  if (floor and floor > config.bottom_floor) or (not floor and entity.surface ~= game.surfaces.nauvis) then
    refuse(entity, player, "silo-stake-stories-only")
    return
  end
  if silo.magma_in(entity.position) then
    refuse(entity, player, "silo-magma")
    return
  end
  local force = entity.force
  if records()[force.index] then
    refuse(entity, player, "silo-one-at-a-time")
    return
  end
  local position = {x = math.floor(entity.position.x) + 0.5, y = math.floor(entity.position.y) + 0.5}
  -- surface_index: the top story's (the starting surface); stake_story:
  -- the story the stake stands on (0 for the surface).
  local record = {force_index = force.index, surface_index = game.surfaces.nauvis.index, stake_story = floor or 0,
    position = position, stake = entity, outline = outline_style}
  -- Holes already there (a core drill's pit) don't lock it.
  record.holes_before = {}
  for _, entry in ipairs(silo.progress(record)) do
    record.holes_before[entry.index] = entry.holes
  end
  records()[force.index] = record
  for _, story in ipairs(stories(record)) do
    if story.surface then
      draw(record, story.surface)
    end
  end
end

-- A building by a player or a robot: only the stake is looked at (nothing
-- is refused in the shaft). Returns false if the stake was refused.
function silo.on_built(entity, player)
  local name = entity.type == "entity-ghost" and entity.ghost_name or entity.name
  if name == config.stake and entity.type ~= "entity-ghost" then
    place_stake(entity, player)
    return entity.valid
  end
  return true
end

-- The stake mined or destroyed: the silo is called off, unless it's locked
-- (a hole broken through), when the stake comes back.
function silo.on_removed(entity)
  if entity.name ~= config.stake then
    return
  end
  for force_index, record in pairs(records()) do
    if record.stake == entity then
      if record.locked then
        record.stake = nil
      else
        erase(record)
        records()[force_index] = nil
      end
    end
  end
end

local function lock(record)
  record.locked = true
  local stake = record.stake
  if stake and stake.valid then
    stake.minable_flag = false
    stake.destructible = false
  end
end

-- Now and then: outlines for floors reached since, the lock once a hole is
-- broken through (more than were there at the survey), a stake put back if
-- it was lost after the lock.
function silo.tick()
  for force_index, record in pairs(records()) do
    local surface = game.surfaces[record.surface_index]
    if not surface then
      erase(record)
      records()[force_index] = nil
    else
      if record.outline ~= outline_style then
        erase(record)
        record.outline = outline_style
      end
      local list = stories(record)
      for _, story in ipairs(list) do
        if story.surface then
          draw(record, story.surface)
        end
      end
      if not record.locked then
        for _, entry in ipairs(silo.progress(record)) do
          if (entry.holes or 0) > ((record.holes_before or {})[entry.index] or 0) then
            lock(record)
            break
          end
        end
      end
      tend_sections(record)
      research_conditions(record)
      local stake_story = record.stake_story or 0
      local stake_surface = list[stake_story + 1].surface
      if record.locked and stake_surface and not (record.stake and record.stake.valid)
        and not (record.sections or {})[stake_story] then
        record.stake = stake_surface.create_entity({name = config.stake, position = record.position,
          force = game.forces[force_index]})
        if record.stake then
          lock(record)
        end
      end
    end
  end
end

-- The silo window -------------------------------------------------------------
-- Beside any section's window, on any story: every story's stage and
-- progress, top down.

local window_name = "ttc-silo-window"
local is_section = {}
local machine_names = {}
for _, name in ipairs(section_names) do
  is_section[name] = true
  if name ~= config.rocket_silo then
    machine_names[#machine_names + 1] = name
  end
end
-- Each frame and the window it goes beside.
local anchors = {
  [window_name] = {gui = defines.relative_gui_type.assembling_machine_gui, position = defines.relative_gui_position.right,
    names = machine_names},
  [window_name .. "-rocket"] = {gui = defines.relative_gui_type.rocket_silo_gui,
    position = defines.relative_gui_position.right, name = config.rocket_silo}
}

local function story_name(index)
  if index == 0 then
    return {"ttc.silo-story-surface"}
  end
  local layer = layer_configs[index]
  return layer and {"ttc-layer-name." .. layer.name} or {"ttc.silo-story-floor", tostring(index)}
end

local function percent(value)
  return tostring(math.floor((value or 0) * 100 + 0.5))
end

-- What a story's row says.
function silo.row_text(entry)
  if not entry.reached then
    return {"ttc.silo-row-not-reached"}
  end
  if entry.needs then
    return {"ttc.silo-row-needs", {"technology-name." .. entry.needs}}
  end
  if entry.stage then
    if entry.stage == "segment" and entry.index == 0 then
      return entry.ready and {"ttc.silo-row-rocket-ready"} or {"ttc.silo-row-rocket", percent(entry.crafting)}
    end
    if entry.stage == "segment" then
      return entry.ready and {"ttc.silo-row-segment-ready"} or {"ttc.silo-row-stage", {"ttc-silo-stage.segment"},
        percent(entry.crafting)}
    end
    return {"ttc.silo-row-stage", {"ttc-silo-stage." .. entry.stage}, percent(entry.crafting)}
  end
  if entry.dug and entry.dug < entry.dug_total then
    return {"ttc.silo-row-dig", tostring(entry.dug), tostring(entry.dug_total)}
  end
  if entry.holes and entry.holes < entry.holes_total then
    return {"ttc.silo-row-break", tostring(entry.holes), tostring(entry.holes_total)}
  end
  if entry.apron and entry.apron < entry.apron_total then
    return {"ttc.silo-row-apron", tostring(entry.apron), tostring(entry.apron_total)}
  end
  if entry.blocked then
    return {"ttc.silo-row-in-the-way", tostring(entry.blocked)}
  end
  return {"ttc.silo-row-clear"}
end

-- Rows: the story, where it's at, and for a story waiting on a technology a
-- button that opens it in the research screen (its goal shows there). Built
-- again only when what the stories wait for changes, so a click isn't lost
-- to a refresh; otherwise only the text moves on.
local function fill_window(frame, record)
  local rows = frame.rows
  local entries = silo.progress(record)
  local key = {}
  for _, entry in ipairs(entries) do
    key[#key + 1] = entry.reached and (entry.needs or "-") or ""
  end
  key = table.concat(key, ",")
  if rows.tags.needs ~= key then
    rows.clear()
    rows.tags = {needs = key}
    for _, entry in ipairs(entries) do
      rows.add({type = "label", caption = story_name(entry.index)}).style.font = "default-semibold"
      rows.add({type = "label"})
      if entry.reached and entry.needs then
        rows.add({type = "sprite-button", sprite = "technology/" .. entry.needs, style = "mini_button",
          tooltip = {"ttc.silo-open-technology", {"technology-name." .. entry.needs}},
          tags = {ttc_silo_technology = entry.needs}})
      else
        rows.add({type = "empty-widget"})
      end
    end
  end
  local children = rows.children
  for index, entry in ipairs(entries) do
    children[3 * index - 1].caption = silo.row_text(entry)
  end
end

-- A row's button: its technology, in the research screen.
function silo.on_gui_click(event)
  local element = event.element
  local technology = element and element.valid and element.tags.ttc_silo_technology
  if technology then
    game.get_player(event.player_index).open_technology_gui(technology)
  end
end

local function show_window(player, record)
  for name, anchor in pairs(anchors) do
    local frame = player.gui.relative[name]
    -- (Saves from before the buttons had two columns.)
    if frame and frame.rows.column_count ~= 3 then
      frame.destroy()
      frame = nil
    end
    if not frame then
      frame = player.gui.relative.add({type = "frame", name = name, caption = {"ttc.silo-window-title"},
        direction = "vertical", anchor = anchor})
      frame.add({type = "table", name = "rows", column_count = 3}).style.horizontal_spacing = 16
    end
    fill_window(frame, record)
  end
end

function silo.on_gui_opened(event)
  local entity = event.entity
  if entity and entity.valid and is_section[entity.name] then
    local record = records()[entity.force.index]
    if record then
      show_window(game.get_player(event.player_index), record)
    end
  end
end

-- While open, the window keeps up.
function silo.refresh_windows()
  for _, player in pairs(game.connected_players) do
    local opened = player.opened
    if player.opened_gui_type == defines.gui_type.entity and opened and opened.valid and is_section[opened.name] then
      local record = records()[opened.force.index]
      for name in pairs(anchors) do
        local frame = player.gui.relative[name]
        if record and frame then
          fill_window(frame, record)
        end
      end
    end
  end
end

-- A launch from the silo: its exhaust goes down the shaft to the bottom floor
-- (and from there up through every story's holes). The win itself is the
-- game's own, as in vanilla.
function silo.on_rocket_launched(event)
  local rocket_silo = event.rocket_silo
  if not (rocket_silo and rocket_silo.valid and rocket_silo.name == config.rocket_silo) then
    return
  end
  local bottom = layer_configs[config.bottom_floor]
  local surface = bottom and game.surfaces[bottom.surface_name]
  if surface then
    surface.pollute(rocket_silo.position, config.launch_pollution)
  end
end

return silo
