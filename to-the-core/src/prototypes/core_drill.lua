local layers = require("shared.layers")
local shaft = require("shared.shaft")

local graphics = "__to-the-core__/graphics/"
local icon = graphics .. "icons/core-drill.png"

-- Shaft pictures are 7x7.
-- Both are rendered by tools/core_drill_gfx.py.
local burner_drill = data.raw["mining-drill"]["burner-mining-drill"]

-- Frames are 7x9 tiles with the 5x3 footprint low in them, so the rig and
-- its auger can rise above the ground; the shadow slants east. One sheet
-- facing north-south, one east-west.
local function drill_animation(facing)
  return {
    layers = {
      {
        filename = graphics .. "entities/core-drill-" .. facing .. ".png",
        width = 448,
        height = 576,
        frame_count = 8,
        line_length = 8,
        animation_speed = 0.3,
        scale = 0.5,
        shift = {0, -1}
      },
      {
        filename = graphics .. "entities/core-drill-" .. facing .. "-shadow.png",
        width = 640,
        height = 576,
        frame_count = 1,
        repeat_count = 8,
        scale = 0.5,
        -- 10x9 tiles, the footprint centred across, as render3d.py lays it out.
        shift = {0, -1},
        draw_as_shadow = true
      }
    }
  }
end


local half = shaft.size / 2

data:extend({
  {
    type = "recipe-category",
    name = shaft.recipe_category
  },
  {
    -- A furnace, like the tunnel bore: inserting any drill head picks its
    -- shaft dig recipe.
    type = "furnace",
    name = shaft.drill_name,
    icon = icon,
    icon_size = 64,
    flags = {"placeable-neutral", "placeable-player", "player-creation"},
    -- Once placed it stays: the one from the crashed ship is the only one, so
    -- it can't be picked up to start shafts all over the surface.
    max_health = 1000,
    corpse = "big-remnants",
    dying_explosion = "big-explosion",
    -- 5x3, its long side along the shaft it digs (runtime/shaft.lua turns
    -- it): the stairs up from the floor above stand beside it.
    collision_box = {{-1.4, -2.4}, {1.4, 2.4}},
    selection_box = {{-1.5, -2.5}, {1.5, 2.5}},
    -- The rig rises about 1.5 tiles above its footprint.
    drawing_box_vertical_extension = 1.5,
    crafting_categories = {shaft.recipe_category},
    source_inventory_size = 1,
    -- Set to the number of possible shaft drops below.
    result_inventory_size = 1,
    cant_insert_at_source_message_key = "ttc.core-drill-needs-drill-head",
    -- Hits 20 times as fast as a Mk1 with the same head: a shaft is thousands
    -- of hits deep, and the core drill is the factory's main sink for heads.
    crafting_speed = 20,
    energy_usage = "300kW",
    energy_source = {
      type = "burner",
      fuel_categories = {"chemical"},
      effectivity = 1,
      fuel_inventory_size = 2,
      emissions_per_minute = {pollution = 10}
    },
    graphics_set = {
      animation = {north = drill_animation("north"), east = drill_animation("east"),
        south = drill_animation("north"), west = drill_animation("east")}
    },
    return_ingredients_on_change = true,
    -- Circuit connection near the south-west corner: the depth panel picks
    -- what it reads (runtime/shaft.lua), besides the furnace's own settings.
    circuit_wire_max_distance = default_circuit_wire_max_distance,
    circuit_connector = circuit_connector_definitions.create_vector(universal_connector_template, {
      {variation = 18, main_offset = util.by_pixel(-34, 58), shadow_offset = util.by_pixel(-30, 60), show_shadow = true},
      {variation = 18, main_offset = util.by_pixel(-62, 26), shadow_offset = util.by_pixel(-58, 28), show_shadow = true},
      {variation = 18, main_offset = util.by_pixel(-34, 58), shadow_offset = util.by_pixel(-30, 60), show_shadow = true},
      {variation = 18, main_offset = util.by_pixel(-62, 26), shadow_offset = util.by_pixel(-58, 28), show_shadow = true}
    }),
    -- The fluid a shaft needs (`fluid` in shared/layers.lua), drawn by the
    -- script per hit. A pipe connection on each short end, at opposite
    -- corners (the middles are the loaders').
    fluid_boxes = {
      {
        production_type = "input",
        volume = 1000,
        pipe_picture = data.raw["assembling-machine"]["assembling-machine-2"].fluid_boxes[1].pipe_picture,
        pipe_covers = data.raw["assembling-machine"]["assembling-machine-2"].fluid_boxes[1].pipe_covers,
        pipe_connections = {
          {flow_direction = "input", direction = defines.direction.north, position = {-1, -2}},
          {flow_direction = "input", direction = defines.direction.south, position = {1, 2}}
        },
        secondary_draw_orders = {north = -1}
      }
    },
    module_slots = shaft.module_slots,
    allowed_effects = require("shared.bore").module_effects,
    working_sound = burner_drill and burner_drill.working_sound,
    impact_category = "metal"
  },
  {
    type = "item",
    name = shaft.drill_name,
    icon = icon,
    icon_size = 64,
    subgroup = "ttc-boring",
    order = "a[core-drill]",
    place_result = shaft.drill_name,
    stack_size = 1
  },
  {
    -- Should the crashed ship's drill be lost, its plans recovered from the
    -- wreckage make another (the core drill plans technology, floor 2).
    type = "recipe",
    name = shaft.drill_name,
    categories = {"crafting"},
    enabled = false,
    energy_required = 30,
    ingredients = {
      {type = "item", name = "iron-gear-wheel", amount = 100},
      {type = "item", name = "iron-plate", amount = 200},
      {type = "item", name = "stone-brick", amount = 100},
      {type = "item", name = "ttc-glass", amount = 100}
    },
    results = {{type = "item", name = shaft.drill_name, amount = 1}}
  }
})

-- On the deepest floor the drill becomes this twin (runtime/shaft.lua):
-- the same machine, but Mobile Platforms may push it (prototypes/
-- platforms.lua lists only the digging one as fixed).
local idle = table.deepcopy(data.raw.furnace[shaft.drill_name])
idle.name = shaft.idle_drill_name
idle.localised_name = {"entity-name." .. shaft.drill_name}
idle.localised_description = {"entity-description." .. shaft.drill_name}
idle.hidden = true
idle.flags = {"placeable-neutral", "player-creation", "not-blueprintable"}
idle.placeable_by = {item = shaft.drill_name, count = 1}
data:extend({idle})

for _, axis in ipairs(shaft.axes) do
  data:extend({
    {
      type = "simple-entity",
      name = shaft.top_name(axis),
      localised_name = {"entity-name.ttc-shaft-top"},
      icon = icon,
      icon_size = 64,
      flags = {"placeable-neutral", "not-blueprintable", "not-deconstructable", "not-flammable"},
      hidden = true,
      -- The pit's 5x5 is holes (runtime/holes.lua), which keep buildings
      -- off; anyone may jump in from the sides without stairs.
      collision_box = {{-2.4, -2.4}, {2.4, 2.4}},
      collision_mask = {layers = {}},
      -- Hovered as the 5x5 pit, not the 7x7 the shaft takes up.
      selection_box = {{-2.5, -2.5}, {2.5, 2.5}},
      selection_priority = 1,
      render_layer = "floor-mechanics-under-corpse",
      -- The pit is its holes, drawn as holes are (prototypes/holes.lua).
      picture = {filename = "__core__/graphics/empty.png", width = 1, height = 1},
      map_color = {r = 0.08, g = 0.07, b = 0.06}
    },
    {
      type = "simple-entity",
      name = shaft.bottom_name(axis),
      localised_name = {"entity-name.ttc-shaft-bottom"},
      icon = icon,
      icon_size = 64,
      flags = {"placeable-neutral", "not-blueprintable", "not-deconstructable", "not-flammable"},
      hidden = true,
      collision_box = {{-half + 0.1, -half + 0.1}, {half - 0.1, half - 0.1}},
      collision_mask = {layers = {}},
      selectable_in_game = false,
      render_layer = "floor",
      -- Nothing drawn: the landing is its tiles, and once the floor's own
      -- pit opens, its holes.
      picture = {filename = "__core__/graphics/empty.png", width = 1, height = 1},
      map_color = {r = 0.45, g = 0.4, b = 0.33}
    }
  })
end

-- Fences round the pit's open hole (runtime/shaft.lua): they stop
-- characters and units (both collide on `player`). The long ones (5), on
-- the surface, run along the stairs' inner side and the corners: posts and
-- rails like the stairs' handrail (tools/core_drill_gfx.py), drawn only at
-- the corners; they can be taken down (nothing to keep). The short ones (3)
-- fence a floor's 3x3 all round, unseen behind the handrails. Each goes with
-- the stairs it stands behind (runtime/stairs.lua).
for _, fence in ipairs({{name = shaft.fence_name, long = 2.5, file = "shaft-fence-"},
  {name = shaft.short_fence_name, long = 1.5}}) do
for _, axis in ipairs(shaft.axes) do
  local long, short = fence.long, 0.1
  local seen = fence.file ~= nil
  -- Picked out a little either side of the rail; the stairs come first.
  local reach = 0.25
  data:extend({
    {
      type = "simple-entity",
      name = fence.name(axis),
      localised_name = {"entity-name.ttc-shaft-fence"},
      icon = icon,
      icon_size = 64,
      hidden = true,
      flags = seen and {"placeable-neutral", "placeable-off-grid", "not-on-map", "not-blueprintable", "not-flammable"}
        or {"placeable-neutral", "placeable-off-grid", "not-on-map", "not-blueprintable", "not-deconstructable",
          "not-flammable"},
      selectable_in_game = seen,
      minable = seen and {mining_time = 0.5} or nil,
      selection_box = seen and (axis == "ns" and {{-long, -reach}, {long, reach}} or {{-reach, -long}, {reach, long}})
        or nil,
      selection_priority = seen and 30 or nil,
      collision_box = axis == "ns" and {{-long, -short}, {long, short}} or {{-short, -long}, {short, long}},
      collision_mask = {layers = {player = true}},
      render_layer = "object",
      -- The short ones stand behind stairs' handrails, which show instead.
      picture = fence.file and {filename = graphics .. "entities/" .. fence.file .. axis .. ".png",
        width = axis == "ns" and 384 or 192, height = axis == "ns" and 192 or 384, scale = 0.5}
        or {filename = "__core__/graphics/empty.png", width = 1, height = 1}
    }
  })
end
end

-- Shaft dig recipes, one per drill head, as for the tunnel bore: one craft is
-- one head's life, and the shaft's drops come out per hit (runtime/wear.lua).
-- Every possible shaft drop is listed as a product the game never makes itself
-- (amount 0) only so that the furnace's output slots accept it.
local drop_names, seen = {}, {}
for _, layer in ipairs(layers) do
  for _, drop in ipairs(layer.shaft.drops) do
    if not seen[drop.name] then
      seen[drop.name] = true
      drop_names[#drop_names + 1] = drop.name
    end
  end
end
-- A furnace keeps one output slot per product (and the script can't put more
-- than a stack in one), so each drop is listed as many times as it needs
-- slots: a second's worth at the deepest shaft's pace for hardened stone,
-- which doesn't stack and comes 15 a second; a few for stone, which stacks
-- only to 20; a stack each for the rest.
local function slots_for(name)
  if name == "ttc-hardened-stone" then
    return 16
  elseif name == "stone" then
    return 4
  end
  return 1
end
local output_slots = {}
for _, name in ipairs(drop_names) do
  for _ = 1, slots_for(name) do
    output_slots[#output_slots + 1] = {type = "item", name = name, amount = 0}
  end
end
data.raw.furnace[shaft.drill_name].result_inventory_size = #output_slots
data.raw.furnace[shaft.idle_drill_name].result_inventory_size = #output_slots

for head_name in pairs(require("shared.bore").heads) do
  local head = shaft.recipe_heads[shaft.recipe_name(head_name)]
  local item = data.raw.item[head.item]
  data:extend({
    {
      type = "recipe",
      name = shaft.recipe_name(head_name),
      localised_name = {"ttc.shaft-recipe-name", {"item-name." .. head.item}},
      localised_description = {"ttc.shaft-recipe-description", tostring(head.durability)},
      icons = item.icons or {{icon = item.icon, icon_size = item.icon_size or 64}},
      subgroup = "ttc-boring",
      order = "d[shaft]-" .. head.durability,
      categories = {shaft.recipe_category},
      enabled = true,
      hide_from_player_crafting = true,
      allow_decomposition = false,
      allow_productivity = false,
      energy_required = head.durability * head.hit_time,
      ingredients = {{type = "item", name = head.item, amount = 1}},
      results = output_slots
    }
  })
end

-- Drilling mud for the shaft to floor 4 (and the large bore, at half speed):
-- water thickened with rock dust, mixed in an assembling machine 2 (electric
-- machinery).
local water = data.raw.fluid["water"]
local dust = data.raw.item["ttc-dust"]
data:extend({
  {
    type = "fluid",
    name = "ttc-drilling-mud",
    icons = {{icon = water.icon, icon_size = water.icon_size or 64, tint = {r = 0.55, g = 0.4, b = 0.28}}},
    base_color = {r = 0.42, g = 0.3, b = 0.2},
    flow_color = {r = 0.65, g = 0.5, b = 0.35},
    default_temperature = 15,
    subgroup = "fluid",
    order = "z[ttc-drilling-mud]"
  },
  {
    type = "recipe",
    name = "ttc-drilling-mud",
    categories = {"crafting-with-fluid"},
    enabled = false,
    energy_required = 1,
    ingredients = {
      {type = "fluid", name = "water", amount = 100},
      {type = "item", name = "ttc-dust", amount = 10}
    },
    results = {{type = "fluid", name = "ttc-drilling-mud", amount = 100}},
    icons = {
      {icon = water.icon, icon_size = water.icon_size or 64, tint = {r = 0.55, g = 0.4, b = 0.28}},
      {icon = dust.icon, icon_size = dust.icon_size or 64, scale = 0.25, shift = {-8, -8}}
    },
    subgroup = "fluid-recipes",
    order = "z[ttc-drilling-mud]"
  }
})
