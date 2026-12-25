-- Mobile Platforms (a dependency) moves and turns platforms; it's told here
-- about To the Core's own entities, through its mod-data:
-- - never moving: shaft pits, stairs and the ends of the links to the
--   floor below (the core drill moves, its loaders with it, as a bore's);
-- - neither moving nor in the way: rock walls and vein ore, shaft landings
--   (only their stairs and the drill are in the way) and the bores' signal
--   combinators; laser rangers see the rock walls all the same;
-- - companions: the bores' loaders, which their bores take along themselves
--   (runtime/init.lua answers the hooks);
-- - each floor's ground, left where mobile floor moves off;
-- - holes, which platforms never move onto.
-- Its builder inserter is a burner inserter's copy: mechanical here, as the
-- burner inserter is (prototypes/items.lua). Its buildings sort into this
-- mod's row, and its science technologies give way to the floors' unlocks
-- (shared/progression.lua).
local bore = require("shared.bore")
local layers = require("shared.layers")
local shaft = require("shared.shaft")
local transfer = require("shared.transfer")
local tunnel = require("shared.tunnel")

local registry = data.raw["mod-data"]["mobile-platforms"].data
local function add(list, name)
  registry[list][#registry[list] + 1] = name
end

for _, kind in pairs(transfer.kinds) do
  add("fixed_names", kind.top)
  add("fixed_names", kind.bottom)
end
for _, axis in ipairs(shaft.axes) do
  add("fixed_names", shaft.top_name(axis))
  add("passive_names", shaft.bottom_name(axis))
end
add("fixed_names", shaft.stairs_name)
add("fixed_names", shaft.stairs_up_name)
for _, art in pairs(shaft.stairs_art_names) do
  add("passive_names", art)
end
for _, rail in pairs(shaft.rail_names) do
  add("passive_names", rail)
end
add("passive_names", tunnel.wall_name)
add("ranger_seen_names", tunnel.wall_name)
for _, vein_name in ipairs(tunnel.vein_names) do
  add("passive_names", tunnel.vein_name(vein_name))
end
add("passive_names", bore.signal_entity)
add("passive_names", require("shared.silo").stake)
add("companion_names", bore.loader_entity)
add("companion_names", bore.fast_loader_entity)
for _, layer in ipairs(layers) do
  registry.ground_tiles[layer.surface_name] = layer.tunnel_tile
end
add("hook_interfaces", "to-the-core")
-- Holes: walkable, but no platform goes over one (scaffolding first).
registry.blocked_tiles = registry.blocked_tiles or {}
add("blocked_tiles", require("shared.holes").tile)
add("blocked_tiles", require("shared.holes").stairwell)
-- Mobile Platforms' buildings keep their own row, at the end of the
-- Logistics tab.
