-- Settings set in the mod's panels (builder inserters, pushers, bores) that
-- also live on ghosts and in blueprints, as tags, and copy-paste between
-- buildings of a kind. Each kind registers what its settings are:
--   entity_settings.register(tag_key, {
--     names = {entity names},
--     keys = {setting = check(value) -> bool},
--     get = function(entity) -> settings table or nil,
--     set = function(entity, settings)  -- only checked keys, some may be absent
--     from_tags = function(entity, settings) -> settings  -- optional, see below
--     to_tags = function(entity, settings) -> settings    -- optional
--   })
-- get and set only see real entities; for ghosts the tags are used. Tags may
-- hold settings in their own terms: e.g. relative to the entity's direction,
-- so they turn with a turned blueprint. from_tags and to_tags translate.
local entity_settings = {}

local kind_of_name = {}

function entity_settings.register(tag_key, kind)
  kind.tag_key = tag_key
  for _, name in ipairs(kind.names) do
    kind_of_name[name] = kind
  end
end

-- Checks for keys.
function entity_settings.boolean(value)
  return type(value) == "boolean"
end

function entity_settings.one_of(...)
  local allowed = {}
  for _, value in ipairs({...}) do
    allowed[value] = true
  end
  return function(value)
    return allowed[value] == true
  end
end

local signal_prototypes = {
  item = "item", fluid = "fluid", virtual = "virtual_signal", entity = "entity", recipe = "recipe", quality = "quality"
}

function entity_settings.signal(value)
  if type(value) ~= "table" or type(value.name) ~= "string" then
    return false
  end
  local group = signal_prototypes[value.type or "item"]
  return group ~= nil and prototypes[group][value.name] ~= nil
end

local function is_ghost(entity)
  return entity.type == "entity-ghost"
end

local function kind_of(entity)
  if entity and entity.valid then
    return kind_of_name[is_ghost(entity) and entity.ghost_name or entity.name]
  end
end

-- Whether entity (or its ghost) has settings of this tag key.
function entity_settings.is(entity, tag_key)
  local kind = kind_of(entity)
  return kind ~= nil and kind.tag_key == tag_key
end

function entity_settings.is_ghost(entity)
  return is_ghost(entity)
end

local function same_position(a, b)
  return math.abs(a.x - b.x) < 0.01 and math.abs(a.y - b.y) < 0.01
end

-- Only the known keys, with values that pass their check: tags come from
-- blueprints anyone can edit.
local function checked(kind, values)
  local result = {}
  if type(values) == "table" then
    for key, check in pairs(kind.keys) do
      if values[key] ~= nil and check(values[key]) then
        result[key] = values[key]
      end
    end
  end
  return result
end

-- An entity's or ghost's settings; nil if it has none (e.g. a building the
-- mod doesn't track).
function entity_settings.get(entity)
  local kind = kind_of(entity)
  if not kind then
    return nil
  end
  if is_ghost(entity) then
    local tags = entity.tags
    local values = checked(kind, tags and tags[kind.tag_key])
    return kind.from_tags and kind.from_tags(entity, values) or values
  end
  local values = kind.get(entity)
  return values and checked(kind, values)
end

-- An entity's settings as tags keep them.
local function as_tags(kind, entity, values)
  return kind.to_tags and kind.to_tags(entity, values) or values
end

-- Sets some settings of an entity or ghost; others are kept.
function entity_settings.set(entity, values)
  local kind = kind_of(entity)
  if not kind then
    return
  end
  values = checked(kind, values)
  if is_ghost(entity) then
    local saved = entity_settings.get(entity)
    for key, value in pairs(values) do
      saved[key] = value
    end
    local tags = entity.tags or {}
    tags[kind.tag_key] = as_tags(kind, entity, saved)
    entity.tags = tags
  else
    kind.set(entity, values)
  end
end

-- Built over -----------------------------------------------------------------
-- A building built over by another of its kind (a pusher by a faster one, by
-- hand or by robots) keeps its settings. The engine mines the old one first:
-- its settings wait for whatever is built in its place that same tick.

-- on_player_mined_entity, on_robot_mined_entity; before the mod forgets it.
function entity_settings.on_mined(entity)
  local kind = kind_of(entity)
  local values = kind and not is_ghost(entity) and entity_settings.get(entity)
  if values and next(values) then
    storage.entity_settings_mined = {tick = game.tick, surface_index = entity.surface_index,
      position = entity.position, tag_key = kind.tag_key, values = values}
  end
end

-- The settings of a building of entity's kind mined where it stands this
-- tick, if any.
local function built_over(entity, kind)
  local mined = storage.entity_settings_mined
  storage.entity_settings_mined = nil
  if mined and mined.tick == game.tick and mined.surface_index == entity.surface_index
    and mined.tag_key == kind.tag_key and same_position(mined.position, entity.position) then
    return mined.values
  end
end

-- A building built from a ghost or blueprint takes on its tags' settings; one
-- built over another of its kind, that one's.
function entity_settings.on_built(entity, tags)
  local kind = kind_of(entity)
  if not kind or is_ghost(entity) then
    return
  end
  local over = built_over(entity, kind)
  if tags and tags[kind.tag_key] then
    local values = checked(kind, tags[kind.tag_key])
    kind.set(entity, kind.from_tags and kind.from_tags(entity, values) or values)
  elseif over then
    kind.set(entity, checked(kind, over))
  end
end

-- Shift-right-click, shift-left-click; ghosts too.
function entity_settings.on_settings_pasted(event)
  local source, destination = event.source, event.destination
  local kind = kind_of(source)
  if kind and kind == kind_of(destination) then
    local values = entity_settings.get(source)
    if values then
      entity_settings.set(destination, values)
    end
  end
end

-- Writes the settings of the entities in mapping (blueprint entity index ->
-- entity, as on_player_setup_blueprint's mapping or create_blueprint give
-- it) into the blueprint's tags.
function entity_settings.tag_blueprint(blueprint, mapping)
  local count = blueprint.get_blueprint_entity_count()
  for index, entity in pairs(mapping) do
    local kind = index <= count and kind_of(entity)
    if kind then
      local values = entity_settings.get(entity)
      if values and next(values) then
        blueprint.set_blueprint_entity_tag(index, kind.tag_key, as_tags(kind, entity, values))
      end
    end
  end
end

-- The blueprint being set up: the event's item or library record, else the
-- one the player is making, else the one in the cursor (a Ctrl+C copy, which
-- is neither).
local function blueprint_of(event, player)
  for _, candidate in ipairs({event.stack, event.record, player.blueprint_to_setup, player.cursor_stack}) do
    if candidate and candidate.valid and (candidate.object_name == "LuaRecord" or candidate.valid_for_read)
      and candidate.type == "blueprint" then
      return candidate
    end
  end
end

function entity_settings.on_player_setup_blueprint(event)
  local player = game.get_player(event.player_index)
  local blueprint = player and blueprint_of(event, player)
  if blueprint then
    entity_settings.tag_blueprint(blueprint, event.mapping.get())
  end
end

-- The building or ghost a player has open, if it has settings of tag_key.
function entity_settings.opened(player, tag_key)
  local opened = player.opened
  if player.opened_gui_type == defines.gui_type.entity and entity_settings.is(opened, tag_key) then
    return opened
  end
end

-- Undo ---------------------------------------------------------------------
-- A building a player mines or marks for deconstruction goes on their undo
-- stack, and undo brings back its ghost; but the game keeps no script
-- settings there. So they are written as a tag on the undo action, once the
-- game has pushed it (the tick after), and put on the ghost when it is undone.

-- on_pre_player_mined_item and on_marked_for_deconstruction.
function entity_settings.on_removed_by_player(event)
  local entity = event.entity
  local kind = event.player_index and kind_of(entity)
  if not kind or is_ghost(entity) then
    return
  end
  local values = entity_settings.get(entity)
  if values and next(values) then
    storage.entity_settings_undo = storage.entity_settings_undo or {}
    table.insert(storage.entity_settings_undo, {
      player_index = event.player_index, surface_index = entity.surface.index, name = entity.name,
      position = entity.position, tag_key = kind.tag_key, tags = as_tags(kind, entity, values)
    })
  end
end

-- Puts a removed building's settings on its action among the player's latest
-- undo items.
local function tag_undo_action(removed)
  local player = game.get_player(removed.player_index)
  local stack = player and player.valid and player.undo_redo_stack
  if not stack then
    return
  end
  for item_index = 1, math.min(stack.get_undo_item_count(), 5) do
    for action_index, action in ipairs(stack.get_undo_item(item_index)) do
      local target = action.target
      if action.type == "removed-entity" and target and target.name == removed.name
        and action.surface_index == removed.surface_index and same_position(target.position, removed.position)
        and not (action.tags and action.tags[removed.tag_key]) then
        stack.set_undo_tag(item_index, action_index, removed.tag_key, removed.tags)
        return
      end
    end
  end
end

-- on_tick: tags the undo actions of the buildings removed last tick.
function entity_settings.tag_undo()
  local pending = storage.entity_settings_undo
  if pending then
    storage.entity_settings_undo = nil
    for _, removed in ipairs(pending) do
      tag_undo_action(removed)
    end
  end
end

-- The ghost (or building) an undone removal brought back takes its settings.
function entity_settings.on_undo_applied(event)
  for _, action in ipairs(event.actions) do
    local target = action.target
    local kind = action.type == "removed-entity" and target and kind_of_name[target.name]
    local tags = kind and action.tags and action.tags[kind.tag_key]
    local surface = tags and action.surface_index and game.get_surface(action.surface_index)
    if surface then
      local p = target.position
      local area = {{p.x - 0.1, p.y - 0.1}, {p.x + 0.1, p.y + 0.1}}
      for _, found in pairs(surface.find_entities_filtered({area = area, ghost_name = target.name})) do
        local ghost_tags = found.tags or {}
        ghost_tags[kind.tag_key] = tags
        found.tags = ghost_tags
      end
      for _, found in pairs(surface.find_entities_filtered({area = area, name = target.name})) do
        entity_settings.on_built(found, {[kind.tag_key] = tags})
      end
    end
  end
end

return entity_settings
