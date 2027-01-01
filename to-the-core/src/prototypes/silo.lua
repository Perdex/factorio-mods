-- The silo survey stake (runtime/silo.lua): marks where the rocket silo goes
-- through the floors. Unlocked partway through floor 4 (silo survey,
-- prototypes/technologies.lua), long before the silo itself.
local silo = require("shared.silo")

local icon = {{icon = "__base__/graphics/icons/rocket-silo.png", icon_size = 64, tint = {r = 1, g = 0.85, b = 0.55}}}

data:extend({
  {
    type = "simple-entity-with-owner",
    name = silo.stake,
    icons = icon,
    flags = {"placeable-neutral", "placeable-player", "player-creation", "not-rotatable"},
    minable = {mining_time = 0.5, result = silo.stake},
    max_health = 100,
    -- On the shaft's middle tile, which is broken through too: nothing
    -- collides with it.
    collision_box = {{-0.3, -0.3}, {0.3, 0.3}},
    collision_mask = {layers = {}},
    selection_box = {{-0.5, -0.5}, {0.5, 0.5}},
    render_layer = "object",
    picture = {
      filename = "__base__/graphics/icons/rocket-silo.png",
      width = 64,
      height = 64,
      scale = 0.4,
      tint = {r = 1, g = 0.85, b = 0.55}
    }
  },
  {
    type = "item",
    name = silo.stake,
    icons = icon,
    -- Beside the rocket silo, in the space row.
    subgroup = "space-related",
    order = "a[rocket-silo]-b[ttc-stake]",
    place_result = silo.stake,
    stack_size = 1
  },
  {
    type = "recipe",
    name = silo.stake,
    categories = {"crafting"},
    enabled = false,
    energy_required = 2,
    ingredients = {
      {type = "item", name = "steel-plate", amount = 5},
      {type = "item", name = "iron-stick", amount = 10}
    },
    results = {{type = "item", name = silo.stake, amount = 1}}
  }
})

-- The sections: for each story and stage a machine with one fixed recipe
-- (runtime/silo.lua swaps them as stages finish). It stands over the round
-- shaft's holes (nothing but `player` in its mask: it keeps characters and
-- biters out of the hole, and buildings off it): a square 7x7, and the
-- hidden rims round it (shared/silo.lua) the rest of the round 9. One look
-- for every section, the same on every story (tools/silo_gfx.py): a round
-- steel wall round the shaft's opening, or on the bottom story round its
-- floor.
local graphics = "__to-the-core__/graphics/"
local section_icon = {{icon = graphics .. "icons/silo-section.png", icon_size = 64}}

-- While its walls go in, a story's section is only supports laid round the
-- open hole (the hole's own tiles show through); after, the finished wall.
local function section_picture(story, stage)
  local name = story == silo.bottom_floor and "silo-section-bottom" or "silo-section"
  local shadow = "silo-section-shadow"
  if stage == "walls" then
    name, shadow = "silo-section-building", "silo-section-building-shadow"
  end
  return {
    layers = {
      {filename = graphics .. "entities/" .. name .. ".png", width = 704, height = 704, scale = 0.5},
      {filename = graphics .. "entities/" .. shadow .. ".png", width = 704, height = 704, scale = 0.5,
        draw_as_shadow = true}
    }
  }
end

local half = silo.section_half

for _, rim in ipairs({{name = "ttc-silo-rim-ns", box = {{-2.4, -0.4}, {2.4, 0.4}}},
  {name = "ttc-silo-rim-we", box = {{-0.4, -2.4}, {0.4, 2.4}}}}) do
  data:extend({
    {
      type = "simple-entity",
      name = rim.name,
      localised_name = {"entity-name.ttc-silo-rim"},
      icons = section_icon,
      hidden = true,
      flags = {"placeable-neutral", "not-on-map", "not-blueprintable", "not-deconstructable", "not-flammable"},
      selectable_in_game = false,
      collision_box = rim.box,
      collision_mask = {layers = {player = true}},
      picture = {filename = "__core__/graphics/empty.png", width = 1, height = 1}
    }
  })
end

data:extend({
  {type = "recipe-category", name = "ttc-silo"}
})

for story, config in pairs(silo.stories) do
  local role = {"ttc-silo-role." .. config.role}
  if story > 0 then data:extend({
    {
      type = "item",
      name = silo.segment_item(story),
      localised_name = {"item-name.ttc-rocket-segment", role},
      localised_description = {"item-description.ttc-rocket-segment"},
      icons = {{icon = "__base__/graphics/icons/rocket-part.png", icon_size = 64,
        tint = {r = 1 - story * 0.06, g = 0.9, b = 0.7 + story * 0.04}}},
      subgroup = "ttc-boring",
      order = "f[silo]-b[segment]-" .. story,
      stack_size = 1
    }
  }) end
  for _, stage in ipairs(silo.stages) do
    if stage == "segment" and story == 0 then
      goto next_stage
    end
    local name = silo.section_name(stage, story)
    local ingredients = {}
    for _, entry in ipairs(config[stage == "fit-out" and "fit_out" or stage]) do
      assert(data.raw.item[entry[1]], "silo ingredient " .. entry[1] .. " doesn't exist")
      ingredients[#ingredients + 1] = {type = "item", name = entry[1], amount = entry[2]}
    end
    -- A fluid the segment takes (floor 5's coolant), through a pipe at two
    -- corners of the section: the corner rows' outer tiles are apron, not
    -- the shaft's rims.
    local fluid = stage == "segment" and config.segment_fluid
    local fluid_boxes
    if fluid then
      ingredients[#ingredients + 1] = {type = "fluid", name = fluid[1], amount = fluid[2]}
      fluid_boxes = {{
        production_type = "input",
        volume = 2 * fluid[2],
        pipe_covers = pipecoverspictures(),
        pipe_connections = {
          {flow_direction = "input-output", direction = defines.direction.east, position = {half - 0.5, half - 0.5}},
          {flow_direction = "input-output", direction = defines.direction.west, position = {0.5 - half, 0.5 - half}}
        }
      }}
    end
    -- Walls and fit-out make nothing: finished once, the script swaps the
    -- section for the next stage's (runtime/silo.lua, by products_finished).
    -- The section has no recipe of its own: the script sets it, locked, once
    -- its technology is researched, so a section waiting for that takes
    -- nothing in.
    local results = stage == "segment" and {{type = "item", name = silo.segment_item(story), amount = 1}} or {}
    data:extend({
      {
        type = "recipe",
        name = name,
        -- "Walls: guidance (Floor 1)": which story it's for, too.
        localised_name = {"ttc.silo-stage-recipe", {"ttc-silo-stage." .. stage}, role,
          story == 0 and {"ttc.silo-story-surface"} or {"ttc.silo-story-floor", tostring(story)}},
        icons = section_icon,
        subgroup = "ttc-boring",
        order = "f[silo]-c[" .. story .. "]-" .. stage,
        categories = {"ttc-silo"},
        enabled = false,
        -- Unlocked by its technology (shared/silo.lua), which shows what it takes.
        hide_from_player_crafting = true,
        allow_decomposition = false,
        allow_productivity = false,
        energy_required = silo.stage_time[stage],
        ingredients = ingredients,
        results = results
      },
      {
        type = "assembling-machine",
        name = name,
        localised_name = {"entity-name.ttc-silo-section", {"ttc-silo-stage." .. stage}, role},
        icons = section_icon,
        hidden = true,
        flags = {"placeable-neutral", "player-creation", "not-blueprintable", "not-deconstructable", "not-rotatable"},
        max_health = 5000,
        collision_box = {{-half + 0.1, -half + 0.1}, {half - 0.1, half - 0.1}},
        collision_mask = {layers = {player = true}},
        selection_box = {{-half, -half}, {half, half}},
        crafting_categories = {"ttc-silo"},
        fluid_boxes = fluid_boxes,
        crafting_speed = 1,
        energy_usage = stage == "segment" and "2MW" or "1kW",
        energy_source = stage == "segment" and {type = "electric", usage_priority = "secondary-input"}
          or {type = "void"},
        graphics_set = {animation = section_picture(story, stage)},
        module_slots = 0,
        allowed_effects = {},
        impact_category = "metal"
      }
    })
    ::next_stage::
  end
end

-- A section waiting for its stage's technology holds a placeholder recipe
-- naming it (shared/silo.lua): nothing in, nothing out, never researched,
-- so the section doesn't run (disabled_when_recipe_not_researched) but can
-- still be opened.
local waiting_for = {}
for story = 0, silo.bottom_floor do
  -- (The walls only go in once they're unlocked.)
  for _, stage in ipairs({"fit-out", "segment"}) do
    waiting_for[silo.stage_technology(stage, story)] = true
  end
end
for technology in pairs(waiting_for) do
  data:extend({
    {
      type = "recipe",
      name = silo.placeholder_recipe(technology),
      localised_name = {"ttc.silo-needs-research", {"technology-name." .. technology}},
      localised_description = {"ttc.silo-needs-research-description"},
      icons = {section_icon[1], {icon = "__core__/graphics/icons/alerts/warning-icon.png", icon_size = 64, scale = 0.25,
        shift = {8, 8}}},
      categories = {"ttc-silo", "ttc-rocket"},
      enabled = false,
      hidden = true,
      hide_from_player_crafting = true,
      allow_decomposition = false,
      allow_productivity = false,
      energy_required = 1000000,
      ingredients = {},
      results = {}
    }
  })
end

-- The rocket silo, the surface story's last stage: the base game's, over the
-- shaft's holes, building one rocket from the six floors' segments and the
-- surface's own.
local rocket_ingredients = {}
for story = 1, silo.bottom_floor do
  rocket_ingredients[#rocket_ingredients + 1] = {type = "item", name = silo.segment_item(story), amount = 1}
end
for _, entry in ipairs(silo.stories[0].segment) do
  rocket_ingredients[#rocket_ingredients + 1] = {type = "item", name = entry[1], amount = entry[2]}
end
local rocket_silo = table.deepcopy(data.raw["rocket-silo"]["rocket-silo"])
rocket_silo.name = silo.rocket_silo
rocket_silo.localised_name = {"entity-name.rocket-silo"}
rocket_silo.localised_description = {"entity-description.ttc-rocket-silo"}
rocket_silo.hidden = true
rocket_silo.minable = nil
rocket_silo.flags = {"placeable-neutral", "player-creation", "not-blueprintable", "not-deconstructable"}
rocket_silo.fast_replaceable_group = nil
rocket_silo.next_upgrade = nil
rocket_silo.collision_mask = {layers = {player = true}}
-- The round shaft's middle 7x7, as the sections.
rocket_silo.collision_box = {{-half + 0.1, -half + 0.1}, {half - 0.1, half - 0.1}}
rocket_silo.selection_box = {{-half, -half}, {half, half}}
rocket_silo.crafting_categories = {"ttc-rocket"}
-- Its recipe set by script, as the sections' are.
rocket_silo.fixed_recipe = nil
rocket_silo.rocket_parts_required = 1
data:extend({
  {type = "recipe-category", name = "ttc-rocket"},
  rocket_silo,
  {
    type = "recipe",
    name = silo.rocket_recipe,
    localised_name = {"recipe-name.ttc-rocket"},
    icon = "__base__/graphics/icons/rocket-part.png",
    icon_size = 64,
    categories = {"ttc-rocket"},
    -- With the rocket silo technology, as the surface's fit-out.
    enabled = false,
    hide_from_player_crafting = true,
    allow_decomposition = false,
    allow_productivity = false,
    energy_required = 30,
    ingredients = rocket_ingredients,
    results = {{type = "item", name = "rocket-part", amount = 1}}
  }
})

-- The only way to space is the silo built down through the floors: the base
-- game's silo can't be crafted. Its technology is the silo's last stage
-- (shared/progression.lua): every floor's rocket segment, and the rocket.
local rocket_technology = data.raw.technology[silo.rocket_technology]
for _, recipe in ipairs(silo.technology_recipes(silo.rocket_technology)) do
  table.insert(rocket_technology.effects, {type = "unlock-recipe", recipe = recipe})
end
local plain = data.raw.recipe["rocket-silo"]
if plain then
  plain.hidden = true
  plain.enabled = false
end
for _, technology in pairs(data.raw.technology) do
  for index = #(technology.effects or {}), 1, -1 do
    local effect = technology.effects[index]
    if effect.type == "unlock-recipe" and effect.recipe == "rocket-silo" then
      table.remove(technology.effects, index)
    end
  end
end
