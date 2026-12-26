-- Links to the floor below (shared/transfer.lua): underground belts going
-- down or coming up, the pipe between floors, and power connectors. Placing
-- a top end creates its bottom end directly below, which needs open ground
-- there; if it can't, the top end goes back into the player's hand. A top
-- end's ghost is refused there too, else its bottom end shows planned below. Removing
-- either end removes both. Belt ends are linked belts, so items cross at belt
-- speed on their own lane; the pipe's two ends share a linked fluidbox
-- connection, so the pipes on both floors are one fluid network; power
-- connectors' poles share a hidden wire.
local transfer_config = require("shared.transfer")
local layers = require("runtime.layers")
local tunnel = require("runtime.tunnel")

-- below_kinds: each piece's twin for building from below (an item, and the
-- copy of the bottom end it places) by name; item_kinds: by the piece's item.
local top_kinds, bottom_kinds, plan_names, below_kinds, item_kinds = {}, {}, {}, {}, {}
for key, kind in pairs(transfer_config.kinds) do
  if prototypes.entity[kind.top] then
    kind.key = key
    top_kinds[kind.top] = kind
    bottom_kinds[kind.bottom] = kind
    plan_names[transfer_config.plan_name(kind.bottom)] = kind
    -- A belt tier's item places its down end; R turns it up once built.
    if not kind.up then
      item_kinds[kind.item] = kind
    end
    local twin = transfer_config.from_below_name(kind.item)
    if not kind.up and prototypes.entity[twin] and prototypes.item[twin] then
      kind.from_below = twin
      below_kinds[twin] = kind
    end
  end
end

local transfer = {}

-- Links by top unit number; bottom ends map back to their top.
local function links()
  storage.ttc.transfers = storage.ttc.transfers or {}
  -- Saves from when links had an inlet and an outlet (power connectors).
  local old_outlets = storage.ttc.transfer_outlets
  if old_outlets then
    storage.ttc.transfer_bottoms = old_outlets
    storage.ttc.transfer_outlets = nil
    for _, link in pairs(storage.ttc.transfers) do
      link.top, link.bottom, link.inlet, link.outlet = link.inlet, link.outlet, nil, nil
    end
  end
  return storage.ttc.transfers
end

local function bottoms()
  storage.ttc.transfer_bottoms = storage.ttc.transfer_bottoms or {}
  return storage.ttc.transfer_bottoms
end

-- Joins a power connector's two poles with a copper wire across the floors,
-- one only scripts can see or change: their networks become one.
local function wire_poles(top, bottom)
  local id = defines.wire_connector_id.pole_copper
  top.get_wire_connector(id, true).connect_to(bottom.get_wire_connector(id, true), false, defines.wire_origin.script)
end

-- Joins a floor pipe's two ends: one pipe, across the floors.
local function link_pipes(top, bottom)
  if not top.get_fluid_box_linked_connection(1) then
    top.add_fluid_box_linked_connection(1, bottom, 1)
  end
end

-- Saves from when there was a pipe down and a pipe up: their links become
-- the pipe's, and pipes whose link the prototype migration lost (pipes up
-- became pipes down) are linked again to the end below them. Power
-- connectors from before their wire moved power through hidden buffers
-- (gone with their prototypes): their poles are wired instead. Pipes from
-- when the script moved fluid between their ends get linked.
function transfer.migrate()
  for _, link in pairs(links()) do
    if link.kind == "pipe_down" or link.kind == "pipe_up" then
      link.kind = "pipe"
    end
    link.sink, link.source, link.top_buffer, link.bottom_buffer = nil, nil, nil, nil
    local kind = transfer_config.kinds[link.kind]
    if kind and link.top and link.top.valid and link.bottom and link.bottom.valid then
      if kind.wired then
        wire_poles(link.top, link.bottom)
      elseif kind.fluid then
        link_pipes(link.top, link.bottom)
      end
    end
  end
  local kind = transfer_config.kinds.pipe
  if not top_kinds[kind.top] then
    return
  end
  for _, surface in pairs(game.surfaces) do
    local below = layers.below(surface)
    local target = below and game.surfaces[below.surface_name]
    if target then
      for _, top in pairs(surface.find_entities_filtered({name = kind.top})) do
        if not links()[top.unit_number] then
          local bottom = target.find_entity(kind.bottom, top.position)
          if bottom then
            links()[top.unit_number] = {kind = "pipe", top = top, bottom = bottom}
            bottoms()[bottom.unit_number] = top.unit_number
            link_pipes(top, bottom)
          end
        end
      end
    end
  end
end

function transfer.handles(entity)
  return top_kinds[entity.name] ~= nil or bottom_kinds[entity.name] ~= nil or below_kinds[entity.name] ~= nil
end

-- Puts the item back in the player's hand (or inventory), else on the ground.
function transfer.give_back(player, stack, surface, position)
  if player then
    local cursor = player.cursor_stack
    -- Building from below, the hand holds the item's twin.
    local held = cursor and cursor.valid_for_read and below_kinds[cursor.name]
    if cursor and cursor.valid_for_read and (cursor.name == stack.name or held and held.item == stack.name)
      and cursor.count < cursor.prototype.stack_size then
      cursor.count = cursor.count + 1
      return
    end
    if cursor and not cursor.valid_for_read and cursor.set_stack(stack) then
      return
    end
    if player.insert(stack) > 0 then
      return
    end
  end
  surface.spill_item_stack({position = position, stack = stack, allow_belts = false})
end

local function refund(entity, kind, player, reason)
  local surface, position = entity.surface, entity.position
  entity.destroy()
  transfer.give_back(player, {name = kind.item, count = 1}, surface, position)
  if player then
    player.create_local_flying_text({text = {"ttc." .. reason}, position = position})
  end
end

-- A belt end keeps its look when its type changes, reversing its direction:
-- an output facing east looks like an input facing west. A belt end placed
-- (or its ghost) is an input, so its bottom end, linked below, looks like
-- the same end turned round. These give the direction that makes one end
-- look like the other.
local function opposite(direction)
  return (direction + 8) % 16
end

local function turned_round(kind, direction)
  return kind.belt and opposite(direction) or direction
end

-- Belt ends: the down kinds take items in at the top, the up kinds at the
-- bottom; both ends face the same way.
local function link_belts(kind, top, bottom)
  top.disconnect_linked_belts()
  top.linked_belt_type = kind.up and "output" or "input"
  bottom.linked_belt_type = kind.up and "input" or "output"
  bottom.direction = top.direction
  top.connect_linked_belts(bottom)
end

-- Planned bottom ends shown below top ends' ghosts, by the ghost's unit
-- number: {top = ghost, plan = planned bottom end's ghost}.
local function plans()
  storage.ttc.transfer_plans = storage.ttc.transfer_plans or {}
  return storage.ttc.transfer_plans
end

-- Where a top end at position needs its bottom end: the floor below, if the
-- spot there is dug out and free. Else nil and why not.
local function spot_below(surface, position, kind, direction, force)
  local below = layers.below(surface)
  local target = below and game.surfaces[below.surface_name]
  if not target then
    return nil, "transfer-no-floor-below"
  end
  if not tunnel.is_open(target, position)
    or not target.can_place_entity({name = kind.bottom, position = position, direction = direction, force = force}) then
    return nil, "transfer-blocked-below"
  end
  return target
end

-- Shown as the bottom end will look.
local function plan_below(ghost, kind, target)
  return target.create_entity({name = "entity-ghost", inner_name = transfer_config.plan_name(kind.bottom),
    position = ghost.position, direction = turned_round(kind, ghost.direction), force = ghost.force})
end

-- Building from below ---------------------------------------------------------
-- A player can switch to building these from below (a hotkey and a shortcut,
-- per player): what they place then becomes the bottom end, and its top end
-- goes directly above, on the floor above (or the surface).

local function builds_from_below(player)
  return player ~= nil and storage.ttc.build_from_below ~= nil
    and storage.ttc.build_from_below[player.index] == true
end
-- Stairs follow it too (runtime/stairs.lua).
transfer.builds_from_below = builds_from_below

-- What's in hand, swapped for its twin while building from below (and back
-- otherwise): the hand shows the bottom end, as it will be built. A ghost in
-- hand too.
local function quality_of(stack)
  return stack.quality and stack.quality.name or nil
end

function transfer.refresh_cursor(player)
  local on = builds_from_below(player)
  local cursor = player.cursor_stack
  if cursor and cursor.valid_for_read then
    local kind = item_kinds[cursor.name]
    if on and kind and kind.from_below then
      cursor.set_stack({name = kind.from_below, count = cursor.count, quality = quality_of(cursor)})
    elseif not on and below_kinds[cursor.name] then
      cursor.set_stack({name = below_kinds[cursor.name].item, count = cursor.count, quality = quality_of(cursor)})
    end
    return
  end
  local ghost = player.cursor_ghost
  local name = ghost and ghost.name
  if type(name) == "table" then
    name = name.name
  end
  local quality = ghost and ghost.quality
  quality = type(quality) == "table" and quality.name or quality
  local kind = name and item_kinds[name]
  if on and kind and kind.from_below then
    player.cursor_ghost = {name = kind.from_below, quality = quality}
  elseif not on and name and below_kinds[name] then
    player.cursor_ghost = {name = below_kinds[name].item, quality = quality}
  end
end

-- The game refills an emptied hand from the same item only: after the last
-- twin is placed, the hand takes the next stack of the piece's item.
local function refill(player, kind, quality)
  local cursor = player.cursor_stack
  local inventory = player.get_main_inventory()
  if not (cursor and inventory) or cursor.valid_for_read then
    return
  end
  local have = inventory.get_item_count({name = kind.item, quality = quality})
  if have == 0 then
    return
  end
  local count = inventory.remove({name = kind.item, quality = quality,
    count = math.min(have, prototypes.item[kind.item].stack_size)})
  if count > 0 then
    cursor.set_stack({name = kind.from_below, count = count, quality = quality})
  end
end

-- Twins put away (a hand emptied into the inventory) turn back into the
-- piece's item.
function transfer.on_inventory_changed(player)
  local inventory = player.get_main_inventory()
  if not inventory then
    return
  end
  for twin, kind in pairs(below_kinds) do
    if inventory.get_item_count(twin) > 0 then
      for _, item in pairs(inventory.get_contents()) do
        if item.name == twin then
          local count = inventory.remove({name = twin, quality = item.quality, count = item.count})
          local put = inventory.insert({name = kind.item, quality = item.quality, count = count})
          if put < count then
            player.surface.spill_item_stack({position = player.position,
              stack = {name = kind.item, quality = item.quality, count = count - put}, allow_belts = false})
          end
        end
      end
    end
  end
end

function transfer.toggle_build_from_below(player)
  storage.ttc.build_from_below = storage.ttc.build_from_below or {}
  local on = not builds_from_below(player)
  storage.ttc.build_from_below[player.index] = on or nil
  player.set_shortcut_toggled(transfer_config.build_from_below, on)
  player.create_local_flying_text({text = {on and "ttc.build-from-below-on" or "ttc.build-from-below-off"},
    create_at_cursor = true})
  transfer.refresh_cursor(player)
end

-- Where a bottom end at position needs its top end: the floor above (or the
-- surface), if the spot there is free, and dug out on a floor. Else nil and
-- why not.
local function spot_above(surface, position, kind, direction, force)
  local target = layers.above(surface)
  if not target then
    return nil, "transfer-no-floor-above"
  end
  if (layers.of_surface(target) and not tunnel.is_open(target, position))
    or not target.can_place_entity({name = kind.top, position = position, direction = direction, force = force}) then
    return nil, "transfer-blocked-above"
  end
  return target
end

-- For the build preview (runtime/build_preview.lua): the kind an item places,
-- and whether one placed at position would find room on the other floor
-- (below, or above for a player building from below), without building.
function transfer.kind_of_item(item)
  return item_kinds[item] or below_kinds[item]
end

function transfer.fits_other_floor(player, kind, surface, position, force)
  local spot = builds_from_below(player) and spot_above or spot_below
  if spot(surface, position, kind, defines.direction.north, force) ~= nil then
    return true
  end
  -- Over another tier's end, which it upgrades.
  return kind.belt ~= nil and not builds_from_below(player)
    and surface.can_fast_replace({name = kind.top, position = position, force = force})
end

function transfer.builds_from_below(player)
  return builds_from_below(player)
end

-- Moves a placed top end (or its ghost) up a floor, where it makes its
-- bottom end here as usual; refused (the item back to the player, or on the
-- ground) where the floor above has no room for it. What was placed is the
-- bottom end, so it keeps the look it was placed with: a belt's top end goes
-- up turned round.
local function move_up(entity, kind, player, ghost)
  local surface, position, force = entity.surface, entity.position, entity.force
  local direction = turned_round(kind, entity.direction)
  local quality = entity.quality and entity.quality.name
  local target, reason = spot_above(surface, position, kind, direction, force)
  if not target then
    local stack = not ghost and {name = kind.item, count = 1, quality = quality}
    entity.destroy()
    if stack then
      transfer.give_back(player, stack, surface, position)
    end
    if player then
      player.create_local_flying_text({text = {"ttc." .. reason}, position = position})
    end
    return
  end
  entity.destroy()
  -- Raised, so this mod (and others) build it up as if placed up there.
  if ghost then
    return target.create_entity({name = "entity-ghost", inner_name = kind.top, position = position,
      direction = direction, force = force, quality = quality, raise_built = true})
  end
  return target.create_entity({name = kind.top, position = position, direction = direction, force = force,
    quality = quality, raise_built = true})
end

-- For a player building from below: moves what they placed up. Returns
-- whether it did.
local function build_from_below(entity, kind, player, ghost)
  if not builds_from_below(player) then
    return false
  end
  move_up(entity, kind, player, ghost)
  return true
end

-- As if placed by a player building from below (the engine test has no
-- players): the top end now above, or nil if it was refused.
function transfer.build_up(entity)
  local ghost = entity.type == "entity-ghost"
  local name = ghost and entity.ghost_name or entity.name
  local kind = top_kinds[name] or below_kinds[name]
  return kind and move_up(entity, kind, nil, ghost)
end

-- A top end's ghost: refused where its bottom end couldn't go, as the top
-- end itself would be; else its bottom end shows as a ghost below.
function transfer.on_ghost_built(ghost, player)
  -- Planned bottom ends come only from their top end's ghost (made here,
  -- raising nothing), not from a blueprint.
  if plan_names[ghost.ghost_name] then
    ghost.destroy()
    return
  end
  -- A twin's ghost (building from below, shift-placed): its top end's
  -- ghost goes above.
  local twin = below_kinds[ghost.ghost_name]
  if twin then
    move_up(ghost, twin, player, true)
    return
  end
  local kind = top_kinds[ghost.ghost_name]
  if not kind or build_from_below(ghost, kind, player, true) then
    return
  end
  local target, reason = spot_below(ghost.surface, ghost.position, kind, ghost.direction, ghost.force)
  if not target then
    local position = ghost.position
    ghost.destroy()
    if player then
      player.create_local_flying_text({text = {"ttc." .. reason}, position = position})
    end
    return
  end
  local plan = plan_below(ghost, kind, target)
  if plan then
    plans()[ghost.unit_number] = {top = ghost, plan = plan}
  end
end

-- Planned bottom ends whose top end's ghost is gone (built, removed) go too;
-- they turn with their ghost, and come back if removed by hand.
local function tend_plans()
  for number, entry in pairs(plans()) do
    if not entry.top.valid then
      if entry.plan.valid then
        entry.plan.destroy()
      end
      plans()[number] = nil
    elseif not entry.plan.valid then
      local kind = top_kinds[entry.top.ghost_name]
      local target = kind and spot_below(entry.top.surface, entry.top.position, kind, entry.top.direction,
        entry.top.force)
      entry.plan = target and plan_below(entry.top, kind, target) or entry.plan
      if not entry.plan.valid then
        plans()[number] = nil
      end
    else
      local kind = top_kinds[entry.top.ghost_name]
      local look = kind and turned_round(kind, entry.top.direction) or entry.top.direction
      if entry.plan.direction ~= look then
        entry.plan.direction = look
      end
    end
  end
end

-- Q over a planned bottom end would put the hidden plan item in the cursor:
-- the link's own item instead, as over a built bottom end.
function transfer.on_player_pipette(event)
  if event.item.name ~= transfer_config.plan_item then
    return
  end
  local player = game.get_player(event.player_index)
  local selected = player and player.selected
  local kind = selected and selected.valid and selected.type == "entity-ghost" and plan_names[selected.ghost_name]
  player.clear_cursor()
  if kind then
    player.pipette(kind.item, event.quality, true)
  end
end

local function link_of(entity)
  local top_number = top_kinds[entity.name] and entity.unit_number or bottoms()[entity.unit_number]
  return top_number and links()[top_number], top_number
end

-- Upgrades -----------------------------------------------------------------
-- A belt end built over by another tier's (by hand, or by robots with the
-- upgrade planner), on either floor, takes over its link: the other end is
-- built over to match, keeping its items, and the two are linked again. The
-- engine mines the old end first, so its other end has to stay then: a
-- player's on_pre_build says where they're building, and robots only build
-- over what is marked for upgrade. If no new end comes, the other end goes
-- after all (transfer.tick).

-- on_pre_build: where each player is building, this tick.
function transfer.on_pre_build(event)
  local player = game.get_player(event.player_index)
  if player then
    storage.ttc.transfer_building = storage.ttc.transfer_building or {}
    storage.ttc.transfer_building[event.player_index] = {tick = game.tick, surface = player.surface_index,
      position = event.position}
  end
end

-- Whether a belt end being mined (event: the mined event) is being built
-- over.
function transfer.is_replaced(entity, event)
  if entity.type ~= "linked-belt" then
    return false
  end
  if event.name == defines.events.on_robot_mined_entity then
    return entity.to_be_upgraded()
  end
  local building = event.name == defines.events.on_player_mined_entity and storage.ttc.transfer_building
    and storage.ttc.transfer_building[event.player_index]
  local at, position = building and building.position, entity.position
  return building ~= nil and building.tick == game.tick and building.surface == entity.surface_index
    and math.abs(at.x - position.x) < 0.5 and math.abs(at.y - position.y) < 0.5
end

-- A new belt end (`is_top`: a top end) where one of the same way was built
-- over: takes over that end's link. Returns whether it did.
local function take_over(entity, kind, is_top)
  local other_surface
  if is_top then
    local below = layers.below(entity.surface)
    other_surface = below and game.surfaces[below.surface_name]
  else
    other_surface = layers.above(entity.surface)
  end
  if not other_surface then
    return false
  end
  for _, other in pairs(other_surface.find_entities_filtered({type = "linked-belt", position = entity.position})) do
    local link, top_number = link_of(other)
    local old_kind = link and transfer_config.kinds[link.kind]
    local gone = link and (is_top and link.top or link.bottom)
    if old_kind and old_kind.belt and old_kind.up == kind.up and other == (is_top and link.bottom or link.top)
      and not (gone and gone.valid) then
      -- The other end, built over to match.
      local upgraded = other
      local other_name = is_top and kind.bottom or kind.top
      if other.name ~= other_name then
        if is_top then
          bottoms()[other.unit_number] = nil
        end
        upgraded = other_surface.create_entity({name = other_name, position = other.position,
          direction = other.direction, force = other.force, quality = entity.quality, fast_replace = true,
          spill = false}) or other
      end
      local top, bottom = upgraded, entity
      if is_top then
        top, bottom = entity, upgraded
      end
      -- The link keeps its way: the new end turns to it.
      link_belts(kind, top, bottom)
      if link.direction and top.direction ~= link.direction then
        top.direction = link.direction
        link_belts(kind, top, bottom)
      end
      links()[top_number] = nil
      link.kind, link.top, link.bottom, link.replaced, link.direction = kind.key, top, bottom, nil, top.direction
      links()[top.unit_number] = link
      bottoms()[bottom.unit_number] = top.unit_number
      return true
    end
  end
  return false
end

function transfer.on_built(entity, player)
  -- A twin, placed building from below: its top end goes above, and the
  -- hand refills as it would with the piece's own item.
  local twin = below_kinds[entity.name]
  if twin then
    local quality = entity.quality and entity.quality.name
    move_up(entity, twin, player, false)
    if player then
      refill(player, twin, quality)
    end
    return
  end
  local kind = top_kinds[entity.name]
  if not kind then
    -- A bottom end only comes from its top end (e.g. not from a blueprint),
    -- or over another tier's.
    local bottom_kind = bottom_kinds[entity.name]
    if not bottoms()[entity.unit_number] and not (bottom_kind.belt and take_over(entity, bottom_kind, false)) then
      refund(entity, bottom_kind, player, "transfer-bottom-alone")
    end
    return
  end
  if kind.belt and take_over(entity, kind, true) then
    return
  end
  if build_from_below(entity, kind, player, false) then
    return
  end

  local position = entity.position
  local target, reason = spot_below(entity.surface, position, kind, entity.direction, entity.force)
  if not target then
    return refund(entity, kind, player, reason)
  end
  -- Its planned bottom end, if it was a ghost, makes way for the real one.
  for _, plan in pairs(target.find_entities_filtered({ghost_name = transfer_config.plan_name(kind.bottom),
    position = position})) do
    plan.destroy()
  end

  local bottom = target.create_entity({name = kind.bottom, position = position, direction = entity.direction,
    force = entity.force})
  local link = {kind = kind.key, top = entity, bottom = bottom}
  if kind.belt then
    link_belts(kind, entity, bottom)
    link.direction = entity.direction
  end
  if kind.wired then
    wire_poles(entity, bottom)
  elseif kind.fluid then
    link_pipes(entity, bottom)
  end
  links()[entity.unit_number] = link
  bottoms()[bottom.unit_number] = entity.unit_number
end

-- Items still on a belt end, or in a chest.
local function contents(entity)
  if entity.type == "linked-belt" then
    local items = {}
    for index = 1, entity.get_max_transport_line_index() do
      for _, item in pairs(entity.get_transport_line(index).get_contents()) do
        items[#items + 1] = item
      end
    end
    return items
  end
  local inventory = entity.get_inventory(defines.inventory.chest)
  return inventory and inventory.get_contents() or {}
end

-- Turning either belt end turns both, keeping the link. The link remembers
-- its direction, so whichever end no longer matches it was turned.
local function sync_direction(link, kind)
  if link.top.direction == link.direction and link.bottom.direction == link.direction then
    return
  end
  if link.top.direction == link.direction then
    link.top.direction = link.bottom.direction
  end
  link.direction = link.top.direction
  link_belts(kind, link.top, link.bottom)
end

-- Turning a belt end round (R by a player, on either end): the link goes the
-- other way, down or up, each end keeping its look (an input facing east
-- looks like an output facing west), as R does to a base game underground
-- belt. Its items go to the player, or on the ground.
local function turn_round(link, top_number, player)
  local kind = transfer_config.kinds[link.kind]
  local other = transfer_config.other_way(kind)
  if not (other and other.key) then
    return false
  end
  local direction = opposite(link.direction or link.top.direction)
  local ends = {}
  for _, entity in ipairs({link.top, link.bottom}) do
    ends[#ends + 1] = {surface = entity.surface, position = entity.position, force = entity.force,
      quality = entity.quality and entity.quality.name, items = contents(entity)}
  end
  links()[top_number] = nil
  bottoms()[link.bottom.unit_number] = nil
  link.top.destroy()
  link.bottom.destroy()
  local made = {}
  for index, name in ipairs({other.top, other.bottom}) do
    local at = ends[index]
    made[index] = at.surface.create_entity({name = name, position = at.position, direction = direction,
      force = at.force, quality = at.quality})
  end
  local top, bottom = made[1], made[2]
  for _, at in ipairs(ends) do
    for _, item in ipairs(at.items) do
      local stack = {name = item.name, count = item.count, quality = item.quality}
      local given = player and player.insert(stack) or 0
      if given < item.count then
        stack.count = item.count - given
        at.surface.spill_item_stack({position = at.position, stack = stack, allow_belts = false})
      end
    end
  end
  if not (top and bottom) then
    -- Nothing should stand in the way of the same footprint; if something
    -- does, the piece comes back.
    for _, entity in ipairs(made) do
      entity.destroy()
    end
    transfer.give_back(player, {name = kind.item, count = 1, quality = ends[1].quality}, ends[1].surface,
      ends[1].position)
    return true
  end
  -- Changing an end's type turns it round: turned back to face its way.
  link_belts(other, top, bottom)
  if top.direction ~= direction then
    top.direction = direction
    link_belts(other, top, bottom)
  end
  links()[top.unit_number] = {kind = other.key, top = top, bottom = bottom, direction = top.direction}
  bottoms()[bottom.unit_number] = top.unit_number
  return true, top
end

-- A belt end's ghost turned round: the other way's ghost instead, facing back
-- to the look it had, its planned bottom end below.
local function turn_ghost_round(ghost, kind, player, previous_direction)
  local other = transfer_config.other_way(kind)
  if not (other and other.key) then
    return
  end
  local entry = plans()[ghost.unit_number]
  if entry and entry.plan.valid then
    entry.plan.destroy()
  end
  plans()[ghost.unit_number] = nil
  local surface, position, force = ghost.surface, ghost.position, ghost.force
  local quality = ghost.quality and ghost.quality.name
  ghost.destroy()
  local turned = surface.create_entity({name = "entity-ghost", inner_name = other.top, position = position,
    direction = opposite(previous_direction), force = force, quality = quality})
  if turned then
    transfer.on_ghost_built(turned, player)
  end
end

-- `player`: who turned it, if a player did (R); `previous_direction`: its
-- direction before. Ends turned by script turn their other end with them.
function transfer.on_rotated(entity, player, previous_direction)
  if entity.type == "entity-ghost" then
    local kind = top_kinds[entity.ghost_name]
    if kind and kind.belt and player then
      turn_ghost_round(entity, kind, player, previous_direction)
    end
    return
  end
  local link, top_number = link_of(entity)
  local kind = link and transfer_config.kinds[link.kind]
  if kind and kind.belt and link.top.valid and link.bottom.valid then
    if not (player and turn_round(link, top_number, player)) then
      sync_direction(link, kind)
    end
  end
end

-- As if a player turned a belt end (the engine test has no players): its
-- link now goes the other way. Returns the new top end.
function transfer.turn_round(entity)
  local link, top_number = link_of(entity)
  local kind = link and transfer_config.kinds[link.kind]
  if kind and kind.belt then
    local _, top = turn_round(link, top_number, nil)
    return top
  end
end

-- Removes a link's end, its items going into buffer if given, else on the
-- ground.
local function remove_end(other, buffer)
  for _, item in ipairs(contents(other)) do
    local moved = buffer and buffer.insert(item) or 0
    if moved < item.count then
      other.surface.spill_item_stack({
        position = other.position,
        stack = {name = item.name, count = item.count - moved, quality = item.quality},
        allow_belts = false
      })
    end
  end
  other.destroy()
end

-- Removes the other end of a removed top or bottom end. Its items go to the
-- mining player's buffer when there is one. `replaced`: the end is being
-- built over (transfer.is_replaced), so the other end stays for the new one.
function transfer.on_removed(entity, buffer, replaced)
  local link, top_number = link_of(entity)
  if not link then
    return
  end
  if replaced then
    link.replaced = true
    return
  end
  links()[top_number] = nil
  if link.bottom.valid then
    bottoms()[link.bottom.unit_number] = nil
  end

  local other = entity == link.top and link.bottom or link.top
  if other.valid then
    remove_end(other, buffer)
  end
end

function transfer.tick()
  tend_plans()
  for top_number, link in pairs(links()) do
    local kind = transfer_config.kinds[link.kind]
    if not (kind and link.top and link.top.valid and link.bottom and link.bottom.valid) then
      -- An end built over by nothing after all: the other end goes too.
      if link.replaced then
        for _, other in ipairs({link.top, link.bottom}) do
          if other.valid then
            bottoms()[other.unit_number] = nil
            remove_end(other)
          end
        end
      end
      -- Also drops links from saves with the old chutes and lifts.
      links()[top_number] = nil
    elseif kind.belt then
      -- Script turns raise no event.
      sync_direction(link, kind)
    end
  end
end

return transfer
