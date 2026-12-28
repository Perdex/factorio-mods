-- Tunnel bore constants shared by the data and control stages.
local bore = {
  -- In game: the burner tunnel bore (Mk1: wood and clay bricks, burns fuel),
  -- the electric tunnel bore (Mk2) and the large tunnel bore (Mk3), much
  -- faster but needing bore coolant (`coolant_fluid`), `coolant` units a
  -- second while it digs. `hot_coolant`: needs coolant only on hot floors
  -- (shared/layers.lua: needs_coolant), that many a second, and digs dry
  -- elsewhere. `inlet`: where its coolant inlet sits along its back, in
  -- tiles right of the middle; the same inlet turned a quarter each way sits
  -- on its left and right sides, so it takes fluid from three sides. `dry_speed`: digs without coolant on cool
  -- floors too, at that share of its speed. `electric`: runs on electricity instead of fuel.
  -- `width` across the digging direction and `length` along it, in tiles (2
  -- each by default). `modules`: module slots (`module_effects`).
  tiers = {
    ["ttc-mk1-bore"] = {sprite = "mk1", speed = 1, energy = "150kW"},
    -- Its inlets on the left-hand slot of each side, seen from outside (the
    -- rear left, the left side's front, the right side's rear), the others
    -- free for unloaders; 40 a second is the large bore's coolant for each
    -- unit of speed.
    ["ttc-mk2-bore"] = {sprite = "mk2", speed = 2, energy = "300kW", electric = true, modules = 2,
      hot_coolant = 40, inlet = -0.5},
    -- 3x3, so it can turn in place: its coolant inlets sit in the middle of
    -- its back and sides.
    ["ttc-mk3-bore"] = {sprite = "mk3", speed = 5, energy = "750kW", coolant = 100, dry_speed = 0.4,
      width = 3, length = 3, electric = true, modules = 3}
  },
  recipe_category = "ttc-dig",
  -- What modules (and beacons) may do in a bore or the core drill: hits
  -- follow the crafting progress (runtime/wear.lua), so speed works. No
  -- productivity: the drops come per hit, by script.
  module_effects = {"speed", "consumption", "pollution"},
  -- Blinks over a bore with no drill head left (runtime/bore.lua).
  no_head_sprite = "ttc-no-drill-head",
  -- The bore unloader (prototypes/loader.lua): a 1x1 loader built against a
  -- bore, always an output, idle against anything else
  -- (runtime/unloader.lua). A fast belt's speed, so it keeps up with the
  -- large bore.
  unloader_entity = "ttc-bore-unloader",
  -- The core drill's hidden loaders (runtime/shaft.lua), as fast.
  fast_loader_entity = "ttc-fast-loader",
  -- Mostly water, with a little petroleum gas or lubricant and dust
  -- (prototypes/bore.lua).
  coolant_fluid = "ttc-coolant",
  -- Drilling mud cools too, but a bore digs at 60% speed on it, and at
  -- 25% on hot floors (shared/layers.lua: needs_coolant).
  mud_fluid = "ttc-drilling-mud",
  mud_speed = 0.6,
  hot_mud_speed = 0.25,
  -- A hidden constant combinator (runtime/signals.lua) puts machines' own
  -- signals on their circuit network: a bore's hits remaining; contents,
  -- ingredients and fuel are the furnace's own circuit settings.
  signal_entity = "ttc-bore-signals",
  hits_signal = {type = "virtual", name = "signal-H"},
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
