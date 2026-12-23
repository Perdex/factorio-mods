-- The red "can't build here" for buildings that reach another floor. The
-- game's own placement preview only knows this floor, so while a player holds
-- one (a through-floor piece, an air vent) the tiles around them
-- that the other floor would refuse are shaded red, for that player only:
-- where it would be refused once placed (runtime/transfer.lua,
-- pollution.lua). Only tiles that could be built on here are shaded.
local layers = require("runtime.layers")
local silo = require("runtime.silo")
local silo_config = require("shared.silo")
local tunnel = require("runtime.tunnel")
local transfer = require("runtime.transfer")

local preview = {}

-- How far around the player, in tiles, and how often it's redrawn anyway
-- (digging opens ground, buildings come and go).
preview.radius_x, preview.radius_y = 28, 18
-- (Not 30: on_nth_tick takes one handler an interval, and 30 is the
-- core drill's.)
preview.interval = 29
local redraw_every = 120
-- Moving this far redraws it around the new spot.
local moved_enough = 4
local color = {r = 0.45, g = 0.02, b = 0.02, a = 0.45}

-- Need the floor below dug out under every tile, and nothing more.
local needs_dug_below = {["ttc-air-vent"] = true}

local function states()
  storage.ttc.build_preview = storage.ttc.build_preview or {}
  return storage.ttc.build_preview
end

local function cursor_item(player)
  local stack = player.cursor_stack
  if stack and stack.valid_for_read then
    return stack.name
  end
  local ghost = player.cursor_ghost
  local name = ghost and ghost.name
  if type(name) == "table" then
    name = name.name
  end
  return name
end

-- A test of whether one held item fits the other floor at a position, or
-- nil if the item reaches no other floor. `player` may be nil (as if not
-- building from below).
local function fit_test(player, item, surface, force)
  local kind = transfer.kind_of_item(item)
  if kind then
    return function(position)
      return transfer.fits_other_floor(player, kind, surface, position, force)
    end
  end
  -- The silo's stake: red over magma on the floors below (its 13x13 must
  -- have none).
  if item == silo_config.stake and not layers.of_surface(surface) then
    return function(position)
      return not silo.magma_at(position)
    end
  end
  if needs_dug_below[item] then
    local below = layers.below(surface)
    local target = below and game.surfaces[below.surface_name]
    return function(position)
      return target ~= nil and tunnel.is_open(target, position)
    end
  end
end

-- Whether a tile could be built on here at all: on a floor, dug out.
local function buildable_here(surface, position)
  return not layers.of_surface(surface) or tunnel.is_open(surface, position)
end

-- Whether the other floor refuses `item` at a tile (nil: it reaches no
-- other floor). For the engine test, which has no players.
function preview.refused(player, item, surface, position, force)
  local fits = fit_test(player, item, surface, force or "player")
  if not fits then
    return nil
  end
  return buildable_here(surface, position) and not fits(position)
end

local function clear(state)
  for _, object in pairs(state and state.objects or {}) do
    if object.valid then
      object.destroy()
    end
  end
  if state then
    state.objects = {}
  end
end

local function draw(player, state, fits)
  local surface = player.surface
  local cx, cy = math.floor(player.position.x), math.floor(player.position.y)
  for y = cy - preview.radius_y, cy + preview.radius_y do
    local run
    for x = cx - preview.radius_x, cx + preview.radius_x + 1 do
      local position = {x = x + 0.5, y = y + 0.5}
      local refused = x <= cx + preview.radius_x and buildable_here(surface, position) and not fits(position)
      if refused and not run then
        run = x
      elseif not refused and run then
        state.objects[#state.objects + 1] = rendering.draw_rectangle({
          color = color, filled = true, surface = surface, players = {player},
          left_top = {x = run, y = y}, right_bottom = {x = x, y = y + 1}, draw_on_ground = true
        })
        run = nil
      end
    end
  end
  state.center = {x = cx, y = cy}
end

-- Shows, moves or takes away a player's preview. `force_redraw`: draw anew
-- even if nothing about the player changed.
function preview.update(player, force_redraw)
  local all = states()
  local state = all[player.index]
  local item = player.connected and cursor_item(player)
  local fits = item and fit_test(player, item, player.surface, player.force)
  if not fits then
    if state then
      clear(state)
      all[player.index] = nil
    end
    return
  end
  local from_below = transfer.builds_from_below(player)
  local position = player.position
  if state and not force_redraw and state.item == item and state.surface == player.surface.index
    and state.from_below == from_below and state.center
    and math.abs(position.x - state.center.x) < moved_enough and math.abs(position.y - state.center.y) < moved_enough then
    return
  end
  state = state or {objects = {}}
  clear(state)
  state.item, state.surface, state.from_below = item, player.surface.index, from_below
  draw(player, state, fits)
  all[player.index] = state
end

function preview.tick(event)
  local redraw = event.tick % redraw_every < preview.interval
  for _, player in pairs(game.connected_players) do
    preview.update(player, redraw)
  end
  -- Players gone: their shading goes too.
  for index, state in pairs(states()) do
    local player = game.get_player(index)
    if not (player and player.connected) then
      clear(state)
      states()[index] = nil
    end
  end
end

function preview.on_player_event(event)
  local player = game.get_player(event.player_index)
  if player then
    preview.update(player, true)
  end
end

return preview
