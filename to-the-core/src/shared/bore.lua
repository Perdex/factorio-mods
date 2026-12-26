-- Tunnel bore constants shared by the data and control stages.
local bore = {
  -- In game: the burner tunnel bore (Mk1: wood and clay bricks, burns fuel)
  -- only digs; the electric tunnel bore (Mk2) also has loaders at its rear;
  -- the large tunnel bore (Mk3) is much faster but needs bore coolant
  -- (`coolant_fluid`), `coolant` units a second while it digs. Loaders start
  -- switched off unless `loaders_on`. `electric`:
  -- runs on electricity instead of fuel. `width` across the digging direction and
  -- `length` along it, in tiles (2 each by default). `hidden`: no recipe, not
  -- shown anywhere. `modules`: module slots (`module_effects`).
  tiers = {
    ["ttc-mk1-bore"] = {sprite = "mk1", speed = 1, energy = "150kW"},
    ["ttc-mk2-bore"] = {sprite = "mk2", speed = 2, energy = "300kW", has_loaders = true, electric = true, modules = 2},
    -- 3x3, so it can turn in place: its coolant inlet sits in the middle of
    -- its back, between the loaders.
    ["ttc-mk3-bore"] = {sprite = "mk3", speed = 5, energy = "750kW", has_loaders = true, loader = "ttc-fast-loader", coolant = 100,
      width = 3, length = 3, electric = true, modules = 3},
    -- The Mk2 as it was before pushers, kept for possible reuse: it moves
    -- itself and lays its own supply and output belt lanes, which its loaders
    -- feed.
    ["ttc-lane-bore"] = {sprite = "mk2", speed = 2, energy = "300kW", has_loaders = true, loaders_on = true, lays_belts = true,
      hidden = true, electric = true}
  },
  recipe_category = "ttc-dig",
  -- What modules (and beacons) may do in a bore or the core drill: hits
  -- follow the crafting progress (runtime/wear.lua), so speed works. No
  -- productivity: the drops come per hit, by script.
  module_effects = {"speed", "consumption", "pollution"},
  -- Blinks over a bore with no drill head left (runtime/bore.lua).
  no_head_sprite = "ttc-no-drill-head",
  -- The hidden 1x1 loaders (prototypes/loader.lua): yellow for the Mk2, red
  -- for the Mk3 and the core drill, so they keep up.
  loader_entity = "ttc-loader",
  fast_loader_entity = "ttc-fast-loader",
  -- Mostly water, with a little petroleum gas or lubricant and dust
  -- (prototypes/bore.lua).
  coolant_fluid = "ttc-coolant",
  -- Drilling mud cools too, but a large bore runs at half speed on it.
  mud_fluid = "ttc-drilling-mud",
  -- Belts a lane bore lays behind it per tile. Taken from the supply lane into
  -- its belt stock, not via the dig recipe.
  paving_item = "transport-belt",
  paving_count = 2,
  -- Most belts the stock holds; feed them on one lane of the supply belt.
  belt_stock_limit = 10,
  -- A hidden constant combinator (runtime/signals.lua) puts machines' own
  -- signals on their circuit network: a bore's hits remaining and "cannot
  -- move" (rock ahead); contents, ingredients and fuel are the furnace's own
  -- circuit settings.
  signal_entity = "ttc-bore-signals",
  hits_signal = {type = "virtual", name = "signal-H"},
  blocked_signal = {type = "virtual", name = "signal-X"},
  -- A lane bore's pulse when it moves, and the signals that turn it as it does.
  moved_signal = {type = "virtual", name = "signal-check"},
  clockwise_signal = {type = "virtual", name = "signal-clockwise-circle-arrow"},
  anticlockwise_signal = {type = "virtual", name = "signal-anticlockwise-circle-arrow"},
  -- Drill heads wear out like repair packs: a head lasts `durability` hits,
  -- each taking `hit_time` seconds at crafting speed 1. A dig recipe craft is
  -- one head's whole life, so its progress bar shows the head wearing down.
  -- Dig recipes are always enabled, so a bore takes any head the player has;
  -- crafting the heads is what unlocks over time (prototypes/items.lua).
  -- `own_description`: the item keeps its own description after the stats.
  -- `weak_from`: from this floor down, the rock is too hard for the head: it
  -- hits `weak_factor` times as fast and lasts `weak_factor` times the hits
  -- (so as long, for that fraction of the hits), in tunnel bores and in the
  -- core drill standing on that floor.
  heads = {
    -- Each kind hits three times as fast as the one before, up to reinforced;
    -- depleted uranium is mostly the longer life.
    wooden = {item = "ttc-wooden-drill-head", durability = 10, hit_time = 3, weak_from = 2},
    -- Unfired clay crumbles after a single hit; firing it is worth the wait.
    -- `soft`: too soft for any rock, so a bore warns about it everywhere.
    unfired_clay = {item = "ttc-unfired-clay-drill-head", durability = 1, hit_time = 1, own_description = true,
      weak_from = 3, soft = true},
    clay = {item = "ttc-clay-drill-head", durability = 25, hit_time = 1, weak_from = 3},
    -- A clay head with iron teeth: an iron head's pace, a clay head's life;
    -- the iron does the cutting, so hard rock doesn't wear it down faster.
    iron_tipped_clay = {item = "ttc-iron-tipped-clay-drill-head", durability = 25, hit_time = 1 / 3},
    -- The steel drill head, named iron inside, as it was.
    -- Dearer to make than iron teeth, but more hits for the iron: 0.12 plates
    -- a hit against 0.16.
    iron = {item = "ttc-iron-drill-head", durability = 120, hit_time = 1 / 3},
    -- Short-lived for their pace: deep digging needs head factories running
    -- in parallel.
    reinforced = {item = "ttc-reinforced-drill-head", durability = 450, hit_time = 1 / 9},
    -- Tipped with floor 5's uranium-238, the leftover of uranium
    -- processing: dense and hard, it digs floor 6 and the shaft to it. A
    -- third faster than reinforced, ten times the life: a large bore on it
    -- fills one of its two red belts (30 ore a second from a vein), leaving
    -- the other for supplies.
    depleted_uranium = {item = "ttc-depleted-uranium-drill-head", durability = 3000, hit_time = 1 / 12}
  }
}

-- Developer mode (shared/developer.lua): every head lasts this many times
-- the hits and hits this many times as fast, in every drill.
bore.developer_factor = 10
if require("shared.developer") then
  for _, head in pairs(bore.heads) do
    head.durability = head.durability * bore.developer_factor
    head.hit_time = head.hit_time / bore.developer_factor
  end
end

bore.weak_factor = 0.25

-- A bore set to crush veins (its wall panel) counts each hit on a vein as
-- this many: through it ten times as fast, with a tenth of what it holds.
bore.crush_damage = 10

-- However fast its head, a bore hits no more than this many of its floor's
-- wall tiles' worth a second (runtime/bore.lua), whatever it digs: through
-- the walls it goes as fast as an electric pusher pushes, no faster, and a
-- vein, tens of times harder, takes that much longer.
bore.max_tiles_per_second = 2
-- The setting only shows, and works, once this is researched.
bore.crush_technology = "ttc-vein-crushing"

-- The share of a head's hits it deals on a floor (0 for the surface).
function bore.head_factor(head, floor)
  if head.weak_from and floor and floor >= head.weak_from then
    return bore.weak_factor
  end
  return 1
end

-- Whether a head is too soft for a floor's rock: weak there, or soft
-- anywhere. Bores warn about it.
function bore.too_soft(head, floor)
  return head.soft == true or bore.head_factor(head, floor) < 1
end

-- The bore is a furnace: inserting a head picks its dig recipe, like ammo in a
-- turret. One recipe per head, whatever the floor; the floor's drops come out
-- per hit (runtime/wear.lua).
function bore.recipe_name(head_name)
  return "ttc-dig-" .. head_name
end

bore.recipe_heads = {}
for head_name, head in pairs(bore.heads) do
  bore.recipe_heads[bore.recipe_name(head_name)] = head
end

return bore
