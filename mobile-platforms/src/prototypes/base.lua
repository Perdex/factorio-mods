-- What the rest of the mod builds on: its item row, the hidden combinator for
-- pushers' signals, and the mod-data other mods fill in to tell platforms
-- about their own entities (read by runtime/platform.lua and runtime/hooks.lua):
--   fixed_names    entities that never move: a platform with one on it can't
--   passive_names  entities that neither move with a platform nor block it
--                  (e.g. what a mod puts back itself after a move)
--   ranger_seen_names passive entities a laser ranger sees all the same
--                  (e.g. a rock wall drawn where there's no ground); it sees
--                  anything else on the ground that isn't passive
--   companion_names entities that don't move with a platform (their owner
--                  puts them back) but block it unless their owner moves too,
--                  as listed by mobile_platforms_carried
--   ground_tiles   surface name -> the tile left where mobile floor moves
--                  off, when the floor has no hidden tile under it
--   blocked_tiles  tiles a platform never moves onto, though players can
--                  walk on them (e.g. a hole)
--   hook_interfaces remote interfaces called round every move, each with any
--                  of: mobile_platforms_before_move(entity),
--                  mobile_platforms_after_move(entity),
--                  mobile_platforms_carried(entities) -> entities that come
--                  along without being on the platform
local config = require("shared.pusher")

local signals = table.deepcopy(data.raw["constant-combinator"]["constant-combinator"])
signals.name = config.signal_entity
signals.hidden = true
signals.flags = {"placeable-off-grid", "not-on-map", "not-blueprintable", "not-deconstructable", "hide-alt-info"}
signals.selectable_in_game = false
signals.minable = nil
signals.fast_replaceable_group = nil
signals.next_upgrade = nil
signals.corpse = nil
signals.dying_explosion = nil
signals.collision_box = {{-0.1, -0.1}, {0.1, 0.1}}
signals.collision_mask = {layers = {}}
signals.selection_box = nil
signals.sprites = util.empty_sprite()
signals.activity_led_sprites = util.empty_sprite()
signals.draw_circuit_wires = false

data:extend({
  {type = "item-subgroup", name = config.subgroup, group = "logistics", order = "z[mobile-platforms]"},
  signals,
  {
    type = "mod-data",
    name = config.mod_data,
    data = {fixed_names = {}, passive_names = {}, ranger_seen_names = {}, companion_names = {}, ground_tiles = {},
      blocked_tiles = {}, hook_interfaces = {}}
  }
})
