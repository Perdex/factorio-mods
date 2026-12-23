-- The manhole, from before holes (runtime/holes.lua): kept only so saves
-- that have some can find them and turn each into a 2x2 hole. Nothing makes
-- one any more; its item becomes scaffolding (migrations/).
local graphics = "__to-the-core__/graphics/"

data:extend({
  {
    type = "simple-entity-with-owner",
    name = "ttc-manhole",
    icon = graphics .. "icons/manhole.png",
    icon_size = 64,
    hidden = true,
    flags = {"placeable-neutral", "not-blueprintable", "not-deconstructable"},
    max_health = 200,
    collision_box = {{-0.9, -0.9}, {0.9, 0.9}},
    collision_mask = {layers = {}},
    selection_box = {{-1, -1}, {1, 1}},
    render_layer = "floor",
    picture = {
      filename = graphics .. "entities/manhole.png",
      width = 192,
      height = 192,
      scale = 0.5
    }
  }
})
