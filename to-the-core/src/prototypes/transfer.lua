-- Links to the floor below (shared/transfer.lua): underground belts that go
-- down or come up, the pipe between floors, and power connectors. Belts and
-- the floor pipe's top end use the base game's art; the floor pipe's bottom
-- end is rendered by tools/blender/floor_pipe.py, the power connector by
-- tools/transfer_gfx.py.
local transfer = require("shared.transfer")
local floor_arrows = require("prototypes.floor_arrows")

local graphics = "__to-the-core__/graphics/"
local flags = {"placeable-neutral", "placeable-player", "player-creation"}
-- The base game's pipe: the floor pipe's bottom end uses its fluid art.
local base_pipe = data.raw.pipe["pipe"]

-- A base game icon with an arrow in its corner: down, or up for `up` kinds;
-- the pipe, and with `both` a belt tier's item, which go both ways, get both.
local function arrow_icons(icon, kind, both)
  local way = (kind.fluid or both) and "both" or (kind.up and "up" or "down")
  return floor_arrows.icons(icon, way)
end

-- The connection the script links to the pipe's other end, on the other
-- floor (runtime/transfer.lua): the same id on both ends.
local floor_link = {connection_type = "linked", linked_connection_id = 1}

-- Storage tanks only take two-way connections; the floor link joins them to
-- the top end.
local function pipe_connections()
  local connections = {}
  for _, direction in ipairs({defines.direction.north, defines.direction.east, defines.direction.south, defines.direction.west}) do
    connections[#connections + 1] = {direction = direction, position = {0, 0}}
  end
  connections[#connections + 1] = floor_link
  return connections
end

-- Pipe stubs from the tile's middle out to a connected neighbour: halves of
-- the base game's straight pipes, so they meet the neighbour's flange. Drawn
-- under the bottom end's junction (lower-object), which hides the cut. Each is
-- placed relative to the neighbour's tile, where the engine draws it.
local function pipe_stubs()
  local base = "__base__/graphics/entity/pipe/pipe-straight-"
  local function stub(file, x, y, width, height, shift)
    return {
      filename = base .. file .. ".png",
      priority = "extra-high",
      x = x, y = y, width = width, height = height,
      scale = 0.5,
      shift = shift
    }
  end
  return {
    north = stub("vertical", 0, 0, 128, 64, {0, 0.5}),
    east = stub("horizontal", 64, 0, 64, 128, {-0.5, 0}),
    south = stub("vertical", 0, 64, 128, 64, {0, -0.5}),
    west = stub("horizontal", 0, 0, 64, 128, {0.5, 0})
  }
end

-- The floor pipe's bottom end, on the floor below. Its pipes to the sides are
-- halves of base pipes (pipe_stubs); they run into a junction on the floor,
-- and from it a pipe rises to the ceiling, its window showing what's in it,
-- filled to its level as a storage tank's. The junction and riser are
-- rendered in Blender (tools/blender/floor_pipe.py) in the base pipe's look.
-- The window: where the riser's glass is on the screen, printed by the
-- render. The engine draws the window background centred on it, then the
-- fluid, then the picture, whose glass lets the fluid show through.
local window = {{-0.2561, -1.0889}, {0.0404, -0.4100}}

local function bottom_sprite(file, width, height, shift, extra)
  local sprite = {
    filename = graphics .. "entities/" .. file,
    priority = "extra-high",
    width = width, height = height,
    scale = 0.5,
    shift = shift
  }
  for key, value in pairs(extra or {}) do
    sprite[key] = value
  end
  return sprite
end

local bottom_picture = {
  layers = {
    -- 2 x 3.5 tiles, the tile's middle 2.75 down; the shadow 5 x 2, 1 down.
    bottom_sprite("floor-pipe-bottom.png", 128, 224, {0, -1}),
    bottom_sprite("floor-pipe-bottom-shadow.png", 320, 128, {0, 0}, {draw_as_shadow = true})
  }
}

-- The fluid in the window. The engine takes its width from the sprite (only
-- its height from the window), and nothing but the riser covers it, so it
-- must be no wider than the window (0.3 tiles): 0.28. The base pipe's are a
-- tile wide. The flow shows a 32 px wide slice of its sprite, so its scale
-- is its width in tiles. A gas is drawn with gas_flow alone, at its own
-- size: the base steam cut to the window, on an opaque fill
-- (tools/gas_window_gfx.py), else the ground shows through the glass.
local fluid_width = 0.28

local bottom_gas = {
  filename = graphics .. "entities/floor-pipe-bottom-gas.png",
  priority = "extra-high",
  width = 18, height = 44,
  line_length = 10,
  frame_count = 60,
  scale = 0.5
}

local bottom_fluid = {
  filename = base_pipe.pictures.fluid_background.filename,
  priority = "extra-high",
  width = math.floor(fluid_width * 64 + 0.5),
  height = 40,
  scale = 0.5
}

local bottom_flow = table.deepcopy(base_pipe.pictures.low_temperature_flow)
bottom_flow.scale = fluid_width

local function storage_tank(name, item, icons)
  return {
    type = "storage-tank",
    name = name,
    icons = icons,
    flags = flags,
    minable = {mining_time = 0.3, result = item},
    placeable_by = {item = item, count = 1},
    max_health = 100,
    collision_box = {{-0.3, -0.3}, {0.3, 0.3}},
    selection_box = {{-0.5, -0.5}, {0.5, 0.5}},
    fluid_box = {
      volume = 400,
      pipe_connections = pipe_connections(),
      hide_connection_info = false,
      pipe_picture = pipe_stubs(),
      draw_only_when_connected = true,
      -- Under the junction, which stands in the object layer.
      render_layer = "lower-object"
    },
    two_direction_only = false,
    window_bounding_box = window,
    flow_length_in_ticks = 360,
    pictures = {
      picture = bottom_picture,
      window_background = bottom_sprite("floor-pipe-bottom-window.png", 32, 56),
      fluid_background = bottom_fluid,
      flow_sprite = bottom_flow,
      gas_flow = bottom_gas
    },
    impact_category = "metal"
  }
end

-- The floor pipe's top end: the base game's pipe-to-ground, in looks and
-- in use (one side connects, it turns), but with no underground connection
-- of its own: the script links it to its bottom end on the floor below. Holds
-- as much as the bottom end.
local function pipe_top(name, item, icons, volume)
  local pipe = table.deepcopy(data.raw["pipe-to-ground"]["pipe-to-ground"])
  pipe.name = name
  pipe.icon = nil
  pipe.icons = icons
  pipe.hidden = nil
  pipe.minable = {mining_time = pipe.minable and pipe.minable.mining_time or 0.1, result = item}
  pipe.placeable_by = {item = item, count = 1}
  pipe.next_upgrade = nil
  pipe.fast_replaceable_group = nil
  local connections = {}
  for _, connection in ipairs(pipe.fluid_box.pipe_connections) do
    if connection.connection_type ~= "underground" then
      connections[#connections + 1] = connection
    end
  end
  connections[#connections + 1] = table.deepcopy(floor_link)
  pipe.fluid_box.pipe_connections = connections
  pipe.fluid_box.volume = volume
  return pipe
end

-- A linked belt with an underground belt's speed and looks. `group`: the
-- ends of one way and floor, built over by each other's tiers;
-- `next_upgrade`: the next tier's end, if any.
local function linked_belt(underground, name, item, icons, group, next_upgrade)
  local belt = table.deepcopy(underground)
  belt.type = "linked-belt"
  belt.name = name
  belt.icon = nil
  belt.icons = icons
  belt.hidden = nil
  belt.minable = {mining_time = underground.minable and underground.minable.mining_time or 0.1, result = item}
  belt.placeable_by = {item = item, count = 1}
  belt.next_upgrade = next_upgrade
  belt.fast_replaceable_group = group
  belt.max_distance = nil
  belt.underground_sprite = nil
  belt.underground_remove_belts_sprite = nil
  belt.max_distance_underground_remove_belts_sprite = nil
  belt.max_distance_tint = nil
  belt.underground_collision_mask = nil
  belt.allow_side_loading = false
  return belt
end

-- A bottom end's look (tools/blender/floor_belt.py): one wide tube up
-- toward the ceiling over both lanes, from a boot on the far half of the
-- tile, painted as the base underground belts are: the tier's colour (the
-- tinted layer) with grey chevrons pointing the way the items go, rusty
-- riveted rings. The belt meets a slot under a hood in the boot. The same in
-- every loading mode; none of the base underground's patches.
local tier_colours = {
  ["underground-belt"] = {r = 1, g = 0.8, b = 0.2},
  ["fast-underground-belt"] = {r = 0.9, g = 0.25, b = 0.2},
  ["express-underground-belt"] = {r = 0.3, g = 0.65, b = 1},
  ["turbo-underground-belt"] = {r = 0.6, g = 0.9, b = 0.25}
}
local function bottom_structure(kind)
  local file = graphics .. "entities/floor-belt-" .. (kind.up and "up" or "down") .. "-bottom"
  local look = {
    sheets = {
      {filename = file .. ".png", width = 192, height = 224, scale = 0.5, shift = {0, -0.25}},
      {filename = file .. "-band.png", width = 192, height = 224, scale = 0.5, shift = {0, -0.25},
        tint = tier_colours[kind.belt] or {r = 1, g = 1, b = 1}},
      {filename = file .. "-shadow.png", width = 384, height = 192, scale = 0.5, shift = {1.5, 0},
        draw_as_shadow = true}
    }
  }
  return {
    direction_in = look,
    direction_out = look,
    direction_in_side_loading = look,
    direction_out_side_loading = look
  }
end

local function link_item(kind, icons, subgroup, order)
  return {
    type = "item",
    name = kind.item,
    icons = icons,
    subgroup = subgroup,
    order = order,
    place_result = kind.top,
    stack_size = 50
  }
end

local prototypes = {}
local function add(prototype)
  prototypes[#prototypes + 1] = prototype
end

-- A belt kind's next tier, of the same way, if the game has it.
local function next_tier(kind)
  local passed = false
  for _, underground in ipairs(transfer.undergrounds) do
    if passed and data.raw["underground-belt"][underground] then
      return transfer.kinds[underground .. (kind.up and "-up" or "-down")]
    end
    passed = passed or underground == kind.belt
  end
end

-- Underground belts and pipes-to-ground: the base game's are hidden, and
-- data-final-fixes.lua swaps them out of every recipe. A belt tier's one
-- item, the down kind's, builds both ways.
for key, kind in pairs(transfer.kinds) do
  local base_name = kind.belt or (kind.fluid and "pipe-to-ground")
  local base_item = base_name and data.raw.item[base_name]
  if base_item then
    local icons = arrow_icons(base_item.icon, kind)
    if not kind.up then
      add(link_item(kind, arrow_icons(base_item.icon, kind, kind.belt ~= nil), base_item.subgroup,
        base_item.order .. "-a"))
    end
    if kind.belt then
      -- A faster end built over a slower one upgrades the link, its other
      -- end too (runtime/transfer.lua), from either floor.
      local underground = data.raw["underground-belt"][kind.belt]
      local group = "ttc-floor-belt-" .. (kind.up and "up" or "down")
      local next_kind = next_tier(kind)
      add(linked_belt(underground, kind.top, kind.item, icons, group, next_kind and next_kind.top))
      local bottom = linked_belt(underground, kind.bottom, kind.item, icons, group .. "-bottom",
        next_kind and next_kind.bottom)
      bottom.structure = bottom_structure(kind)
      -- The tubes reach up well above the tile.
      bottom.drawing_box_vertical_extension = 1.5
      add(bottom)
    else
      local bottom = storage_tank(kind.bottom, kind.item, icons)
      add(pipe_top(kind.top, kind.item, icons, bottom.fluid_box.volume))
      add(bottom)
    end
  end
end
for base_name in pairs(transfer.replaced) do
  local item = data.raw.item[base_name]
  if item then
    item.hidden = true
    local entity = data.raw["underground-belt"][base_name] or data.raw["pipe-to-ground"][base_name]
    if entity then
      entity.hidden = true
      -- An upgrade target needs an item that isn't hidden.
      entity.next_upgrade = nil
    end
  end
end

local power = transfer.kinds.power
-- Links the floors both ways.
local power_icons = floor_arrows.icons(graphics .. "icons/power-connector.png", "both")

-- `picture`: the top or bottom pole's sprite (and its shadow's), its
-- indicator's arrow pointing to the other floor; `wires`: its connection
-- points, printed by the tool.
local function power_pole(name, picture, wires)
  local pole = table.deepcopy(data.raw["electric-pole"]["medium-electric-pole"])
  pole.name = name
  pole.icon = nil
  pole.icons = power_icons
  pole.minable = {mining_time = 0.3, result = power.item}
  pole.placeable_by = {item = power.item, count = 1}
  pole.next_upgrade = nil
  pole.fast_replaceable_group = nil
  -- Covers only its own tile: it links floors, it isn't for powering things.
  pole.supply_area_distance = 0.5
  -- A mast of its own (tools/transfer_gfx.py), the wires on its
  -- insulators.
  pole.pictures = {
    layers = {
      {
        filename = graphics .. "entities/" .. picture .. ".png",
        width = 128,
        height = 384,
        direction_count = 1,
        shift = {0, -2.5},
        scale = 0.5
      },
      {
        filename = graphics .. "entities/" .. picture .. "-shadow.png",
        width = 512,
        height = 256,
        direction_count = 1,
        shift = {0, 1},
        draw_as_shadow = true,
        scale = 0.5
      }
    }
  }
  pole.connection_points = {wires}
  return pole
end

-- The top pole: a short mast standing on its floor.
add(power_pole(power.top, "power-connector-top", {
  wire = {copper = {0.2, -1.785}, red = {0.55, -1.4}, green = {-0.35, -1.4}},
  shadow = {copper = {1.856, 0}, red = {1.849, 0}, green = {0.949, 0}}
}))
-- The bottom pole hangs from the ceiling, its wires as high as a tall
-- pole's: nothing on the ground, so buildings, players and a top pole
-- (down to the next floor) can share its tile. Only rock keeps it out.
local outlet = power_pole(power.bottom, "power-connector-bottom", {
  wire = {copper = {0.2, -3.185}, red = {0.55, -2.8}, green = {-0.35, -2.8}},
  shadow = {copper = {3.155, 0}, red = {3.147, 0}, green = {2.247, 0}}
})
outlet.collision_mask = {layers = {out_of_map = true}}
-- Picked where it hangs: the junction box and crossarm.
outlet.selection_box = {{-0.5, -3.3}, {0.5, -1.7}}
-- The mast reaches the top of the screen above it.
outlet.drawing_box_vertical_extension = 5.5
add(outlet)
add({
  type = "item",
  name = power.item,
  icons = power_icons,
  -- With the electric poles, after the substation.
  subgroup = "energy-pipe-distribution",
  order = "a[energy]-e[ttc-power-connector]",
  place_result = power.top,
  stack_size = 20
})
add({
  type = "recipe",
  name = power.item,
  categories = {"crafting"},
  enabled = false,
  energy_required = 2,
  ingredients = {
    {type = "item", name = "medium-electric-pole", amount = 2},
    {type = "item", name = "copper-cable", amount = 20},
    {type = "item", name = "stone-brick", amount = 10}
  },
  results = {{type = "item", name = power.item, amount = 1}}
})

-- Planned bottom ends, for top ends' ghosts (shared/transfer.lua): the
-- bottom end's look and footprint, placed by the hidden plan item.
local function planned(bottom)
  for _, of_type in pairs(data.raw) do
    local prototype = of_type[bottom]
    if prototype then
      local plan = table.deepcopy(prototype)
      plan.name = transfer.plan_name(bottom)
      plan.localised_name = {"entity-name." .. bottom}
      plan.hidden = true
      plan.placeable_by = {item = transfer.plan_item, count = 1}
      plan.minable = nil
      plan.next_upgrade = nil
      plan.fast_replaceable_group = nil
      plan.flags = {"placeable-neutral", "player-creation", "not-upgradable"}
      return plan
    end
  end
end

data:extend(prototypes)
local plans = {{
  type = "item",
  name = transfer.plan_item,
  icon = graphics .. "icons/power-connector.png",
  icon_size = 64,
  hidden = true,
  stack_size = 1
}}
for _, kind in pairs(transfer.kinds) do
  local plan = data.raw.item[kind.item] and planned(kind.bottom)
  if plan then
    plans[#plans + 1] = plan
  end
end
data:extend(plans)

-- Each piece's twin for building from below (shared/transfer.lua): an item
-- placing a copy of the bottom end. A down belt's bottom end is an output,
-- but a belt end in hand is drawn as an input: its copy has the two looks
-- swapped, so it shows as the output it will be.
local function from_below(kind)
  -- A belt tier's twin places its down end's.
  local item = not kind.up and data.raw.item[kind.item]
  if not item then
    return
  end
  local name = transfer.from_below_name(kind.item)
  for _, of_type in pairs(data.raw) do
    local prototype = of_type[kind.bottom]
    if prototype and prototype.type ~= "item" then
      local copy = table.deepcopy(prototype)
      copy.name = name
      copy.localised_name = {"entity-name." .. kind.bottom}
      copy.localised_description = nil
      copy.hidden = true
      copy.placeable_by = {item = name, count = 1}
      copy.minable = {mining_time = 0.1, result = kind.item}
      copy.next_upgrade = nil
      copy.fast_replaceable_group = nil
      if kind.belt and not kind.up and copy.structure then
        local structure = copy.structure
        structure.direction_in, structure.direction_out = structure.direction_out, structure.direction_in
        structure.direction_in_side_loading, structure.direction_out_side_loading =
          structure.direction_out_side_loading, structure.direction_in_side_loading
      end
      return {copy, {
        type = "item",
        name = name,
        localised_name = {"item-name." .. kind.item},
        icons = item.icons or {{icon = item.icon, icon_size = item.icon_size or 64}},
        hidden = true,
        subgroup = item.subgroup,
        order = (item.order or "") .. "-z",
        stack_size = item.stack_size,
        place_result = name
      }}
    end
  end
end

for _, kind in pairs(transfer.kinds) do
  local made = from_below(kind)
  if made then
    data:extend(made)
  end
end

-- Building from below (runtime/transfer.lua): a hotkey and a shortcut, each
-- switching it on and off for the player. Every piece it works for says so.
for _, kind in pairs(transfer.kinds) do
  local item = data.raw.item[kind.item]
  if item then
    item.localised_description = {"", {"item-description." .. kind.item}, "\n", {"ttc.build-from-below-hint"}}
  end
end
local up_arrow = "__base__/graphics/icons/arrows/up-arrow.png"
data:extend({
  {
    type = "custom-input",
    name = transfer.build_from_below,
    key_sequence = "ALT + K",
    action = "lua",
    consuming = "none"
  },
  {
    type = "shortcut",
    name = transfer.build_from_below,
    action = "lua",
    toggleable = true,
    associated_control_input = transfer.build_from_below,
    icon = up_arrow,
    icon_size = 64,
    small_icon = up_arrow,
    small_icon_size = 64
  }
})
