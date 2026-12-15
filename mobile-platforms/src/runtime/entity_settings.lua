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

-- A building built from a ghost or blueprint takes on its tags' settings.
function entity_settings.on_built(entity, tags)
  local kind = kind_of(entity)
  if kind and tags and tags[kind.tag_key] and not is_ghost(entity) then
    local values = checked(kind, tags[kind.tag_key])
    kind.set(entity, kind.from_tags and kind.from_tags(entity, values) or values)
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
-- one the player is making.
local function blueprint_of(event, player)
  for _, candidate in ipairs({event.stack, event.record, player.blueprint_to_setup}) do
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

return entity_settings
