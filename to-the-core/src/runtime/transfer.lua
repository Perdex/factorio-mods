-- Links to the floor below (shared/transfer.lua): underground belts going
-- down or coming up, the pipe between floors, and power connectors. Placing
-- a top end creates its bottom end directly below, which needs open ground
-- there; if it can't, the top end goes back into the player's hand. A top
-- end's ghost is refused there too, else its bottom end shows planned below. Removing
-- either end removes both. Belt ends are linked belts, so items cross at belt
-- speed on their own lane; every transfer tick fluid moves whichever way
-- evens out the pipe's two ends; power connectors' poles share a hidden wire.
local transfer_config = require("shared.transfer")
local layers = require("runtime.layers")
local tunnel = require("runtime.tunnel")

local top_kinds, bottom_kinds, plan_names = {}, {}, {}
for key, kind in pairs(transfer_config.kinds) do
  if prototypes.entity[kind.top] then
    kind.key = key
    top_kinds[kind.top] = kind
    bottom_kinds[kind.bottom] = kind
    plan_names[transfer_config.plan_name(kind.bottom)] = kind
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

-- Saves from when there was a pipe down and a pipe up: their links become
-- the pipe's, and pipes whose link the prototype migration lost (pipes up
-- became pipes down) are linked again to the end below them. Power
-- connectors from before their wire moved power through hidden buffers
-- (gone with their prototypes): their poles are wired instead.
function transfer.migrate()
  for _, link in pairs(links()) do
    if link.kind == "pipe_down" or link.kind == "pipe_up" then
      link.kind = "pipe"
    end
    link.sink, link.source, link.top_buffer, link.bottom_buffer = nil, nil, nil, nil
    local kind = transfer_config.kinds[link.kind]
    if kind and kind.wired and link.top and link.top.valid and link.bottom and link.bottom.valid then
      wire_poles(link.top, link.bottom)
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
          end
        end
      end
    end
  end
end

function transfer.handles(entity)
  return top_kinds[entity.name] ~= nil or bottom_kinds[entity.name] ~= nil
end

-- Puts the item back in the player's hand (or inventory), else on the ground.
function transfer.give_back(player, stack, surface, position)
  if player then
    local cursor = player.cursor_stack
    if cursor and cursor.valid_for_read and cursor.name == stack.name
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

function transfer.toggle_build_from_below(player)
  storage.ttc.build_from_below = storage.ttc.build_from_below or {}
  local on = not builds_from_below(player)
  storage.ttc.build_from_below[player.index] = on or nil
  player.set_shortcut_toggled(transfer_config.build_from_below, on)
  player.create_local_flying_text({text = {on and "ttc.build-from-below-on" or "ttc.build-from-below-off"},
    create_at_cursor = true})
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
  return top_kinds[item]
end

function transfer.fits_other_floor(player, kind, surface, position, force)
  local spot = builds_from_below(player) and spot_above or spot_below
  return spot(surface, position, kind, defines.direction.north, force) ~= nil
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
  local kind = top_kinds[ghost and entity.ghost_name or entity.name]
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

function transfer.on_built(entity, player)
  local kind = top_kinds[entity.name]
  if not kind then
    -- A bottom end only comes from its top end (e.g. not from a blueprint).
    if not bottoms()[entity.unit_number] then
      refund(entity, bottom_kinds[entity.name], player, "transfer-bottom-alone")
    end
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
  end
  links()[entity.unit_number] = link
  bottoms()[bottom.unit_number] = entity.unit_number
end

local function link_of(entity)
  local top_number = top_kinds[entity.name] and entity.unit_number or bottoms()[entity.unit_number]
  return top_number and links()[top_number], top_number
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

function transfer.on_rotated(entity)
  local link = link_of(entity)
  local kind = link and transfer_config.kinds[link.kind]
  if kind and kind.belt and link.top.valid and link.bottom.valid then
    sync_direction(link, kind)
  end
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

-- Removes the other end of a removed top or bottom end. Its items go to the
-- mining player's buffer when there is one.
function transfer.on_removed(entity, buffer)
  local link, top_number = link_of(entity)
  if not link then
    return
  end
  links()[top_number] = nil
  if link.bottom.valid then
    bottoms()[link.bottom.unit_number] = nil
  end

  local other = entity == link.top and link.bottom or link.top
  if not other.valid then
    return
  end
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

-- Moves fluid from the fuller pipe end to the emptier one, until both are as
-- full as each other, at most kind.flow at a time. Different fluids don't mix.
local function even_fluid(link, kind)
  local top, bottom = link.top, link.bottom
  local above, below = top.get_fluid(1), bottom.get_fluid(1)
  if above and below and above.name ~= below.name then
    return
  end
  local top_capacity, bottom_capacity = top.get_fluid_capacity(1), bottom.get_fluid_capacity(1)
  local top_amount, bottom_amount = above and above.amount or 0, below and below.amount or 0
  -- What the top end has over its share.
  local excess = (top_amount * bottom_capacity - bottom_amount * top_capacity) / (top_capacity + bottom_capacity)
  if excess > 0.01 then
    bottom.add_fluid(1, top.remove_fluid(1, math.min(excess, kind.flow)))
  elseif excess < -0.01 then
    top.add_fluid(1, bottom.remove_fluid(1, math.min(-excess, kind.flow)))
  end
end

function transfer.tick()
  tend_plans()
  for top_number, link in pairs(links()) do
    local kind = transfer_config.kinds[link.kind]
    if not (kind and link.top and link.top.valid and link.bottom and link.bottom.valid) then
      -- Also drops links from saves with the old chutes and lifts.
      links()[top_number] = nil
    elseif kind.belt then
      -- Script turns raise no event.
      sync_direction(link, kind)
    elseif kind.flow then
      even_fluid(link, kind)
    end
  end
end

return transfer
