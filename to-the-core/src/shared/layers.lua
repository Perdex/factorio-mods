-- Underground floors, in descending order. Shared by the data and control
-- stages. FLOORS.md has the plan behind the numbers.
--
-- shaft: the core drill's dig from the floor above (the starting surface for
--   floor 1) down into this one: `hits` drill head hits deep, each bringing up
--   `drops` like a tunnel bore's. Any drill head works; better ones dig faster.
--   The rates below are with the heads meant for each shaft (the core drill
--   hits 20 times a second with clay heads, 60 with iron, 180 with reinforced).
--   `unlocks`: technologies researched once a shaft is `progress` (0..1) of the
--   way down, with an optional `message` to the force.
--   `fluid`: what the core drill needs piped in to dig it, `per_hit` a hit
--   (runtime/shaft.lua); without it the drill stops. None for the first
--   shafts: nothing can be piped underground before floor 3's floor pipe.
-- reached_unlocks: technologies researched when a shaft first reaches the layer.
-- hits_per_tile: wall hardness, the hits it takes to break one tile, whatever
--   the bore (a vein's tile takes `hardness` times as many). Meant to grow
--   steeply with depth. Plain rock is quick to dig and gives little; veins
--   are where the digging pays.
-- drops: wall material per tunnel bore hit, as chance (0..1) and inclusive
--   amounts. Rolled once per hit, for the tile the hit lands on; a bore's
--   hits take turns over the tiles in front of it (runtime/bore.lua). So a
--   tile always takes the same hits and gives the same drops; the "per step"
--   totals below are for a 2-wide bore's step (two tiles), and a Mk3's step
--   (three tiles) takes and gives 1.5 times as much.
-- unlocks: technologies researched when a bore on this layer first outputs an item.
-- veins: patches of harder rock hidden in the walls, each `hardness` times the
--   floor's hits per tile, yielding `drops` per hit instead of the floor's.
--   Placed from the map seed: the floor is split into `cell`-tile squares,
--   each holding a vein with probability `chance`, `radius` tiles across.
--   `name` names the vein; `sprite` is the base resource whose ore sprite
--   marks it in the wall (default `name`), with an optional `tint`.
--   `resource`: breaking into the vein leaves that resource entity (once per
--   vein), e.g. a gas fissure for gas extractors.
--   `icon`: the sprite shown for the vein (on its rock, in a bore's wall
--   panel, by the radar), when it isn't the item named `name`.
--   Special veins, opened all at once by the first tile broken into them
--   (runtime/deep.lua): a `cavern` is hollow, and full of biter nests; a
--   `magma` pocket fills with magma, which nothing can cross, and heats a
--   magma tap built on it.
-- tunnel_tile: the ground a tunnel opens onto: a copy of the base game's
--   `tunnel_look` that absorbs no pollution (prototypes/underground.lua):
--   underground, nothing does. Named as `tunnel_look`, or `tunnel_name`.
-- needs_coolant: too hot for tunnel bores without coolant (Mk3).
-- evolution: the enemies' evolution on the floor when it's first reached,
--   which decides what its caverns' nests send out (and from 0.9, what
--   grows there: behemoths).
--
-- Coal: a bore burns the same per hit whatever its tier, by head: 450 kJ
-- (wooden), 150 kJ (clay), 50 kJ (iron); coal holds 4 MJ. Floors 1 and 2 are
-- dug with clay heads (0.0375 coal a hit). With the burner pusher (0.004 a
-- hit) and firing the heads (0.003) a plain floor 1 step costs 0.0445 a hit.
-- Plain rock holds no coal: floor 1's gives biomass (1 MJ, a quarter of
-- coal) at 0.22 a hit, 0.055 coal's worth, the spare paying for digging its
-- veins, which give none (about one vein hit for every four plain ones).
-- Floor 2's gives nothing to burn: floor 1's biomass feeds it until coal
-- veins turn up.
-- Caverns on floors 5 and 6: hollow, nests and all, found as darker rock.
local function cavern(cell, chance, radius)
  return {name = "ttc-cavern", sprite = "stone", tint = {r = 0.42, g = 0.36, b = 0.36}, icon = "entity/biter-spawner",
    cavern = true, cell = cell, chance = chance, radius = radius, hardness = 1,
    drops = {{name = "stone", chance = 0.03, minimum = 1, maximum = 1}}}
end

local layers = {
  {
    name = "floor_1",
    surface_name = "ttc-floor-1",
    tunnel_tile = "ttc-floor-1-ground",
    tunnel_look = "dirt-7",
    -- 10 wooden heads, ~240 clay to start with and ~90 sand (two bores' glass
    -- and some to spare), in small drops on most hits so the start doesn't hang
    -- on luck.
    shaft = {
      hits = 100,
      drops = {
        {name = "ttc-sand", chance = 0.9, minimum = 1, maximum = 1},
        {name = "ttc-clay", chance = 0.8, minimum = 3, maximum = 3}
      }
    },
    reached_unlocks = {"ttc-reach-floor-1"},
    -- Clay: 10 hits a tile, so a 2-wide step takes 0.8 clay heads and 20 s in
    -- a Mk1, or two wooden heads.
    hits_per_tile = 10,
    -- Per step: ~6 clay, ~3 stone (rubble to get rid of), ~4.4 biomass (the
    -- clay heads' fuel, the pusher's and some over for the veins) and the odd
    -- bit of sand.
    drops = {
      -- Clay heads use 0.2 clay a hit, so a third of the heads made from
      -- plain clay walls can be sent off; clay veins (1.5 a hit) give 87%.
      {name = "ttc-clay", chance = 0.3, minimum = 1, maximum = 1},
      {name = "stone", chance = 0.15, minimum = 1, maximum = 1},
      {name = "ttc-biomass", chance = 0.22, minimum = 1, maximum = 1},
      {name = "ttc-sand", chance = 0.05, minimum = 1, maximum = 1}
    },
    -- Solid stone: nothing to gain, just rock to dig around (or through).
    -- Clay: soft pockets of pure clay, quicker to dig than solid stone.
    veins = {
      {name = "stone", cell = 20, chance = 0.4, radius = {2, 5}, hardness = 40,
        drops = {{name = "stone", chance = 1, minimum = 1, maximum = 2}}},
      {name = "ttc-clay", sprite = "stone", tint = {r = 0.85, g = 0.55, b = 0.4}, cell = 24, chance = 0.385,
        radius = {3.5, 7}, hardness = 20, drops = {{name = "ttc-clay", chance = 1, minimum = 1, maximum = 2}}}
    }
  },
  {
    name = "floor_2",
    surface_name = "ttc-floor-2",
    tunnel_tile = "ttc-floor-2-ground",
    tunnel_look = "dirt-4",
    -- 80 clay heads. 2 stone and 0.75 of floor 2's iron-rich rock a second
    -- (~200 and ~75 in all, a head start on the first grinder's iron). The
    -- first of that rock is the iron discovery, still on floor 1.
    shaft = {
      hits = 2000,
      drops = {
        {name = "stone", chance = 0.1, minimum = 1, maximum = 1},
        {name = "ttc-iron-rich-rock", chance = 0.0375, minimum = 1, maximum = 1}
      }
    },
    reached_unlocks = {"ttc-reach-floor-2"},
    -- Stone, four times harder than clay, soft enough to go looking for the
    -- coal veins. Iron is found here.
    hits_per_tile = 40,
    -- Per step: 45 iron-rich rock and 10 stone, nothing to burn. No
    -- copper. Sorted by hand, the rock gives ~9 iron ore; ground,
    -- ~36 iron granules (4 make a plate):
    -- 9 iron plates, under what iron-tipped heads take (12.8 a step), so
    -- iron digging doesn't quite pay for itself. Clay heads from floor 1 dig
    -- here.
    drops = {
      {name = "ttc-iron-rich-rock", chance = 0.5625, minimum = 1, maximum = 1},
      -- Under a fifth of what floor 2's walls give is plain stone; from
      -- floor 4 down, half.
      {name = "stone", chance = 0.125, minimum = 1, maximum = 1}
    },
    veins = {
      {name = "stone", cell = 24, chance = 0.3, radius = {2.12, 4.24}, hardness = 40,
        drops = {{name = "stone", chance = 1, minimum = 1, maximum = 2}}},
      -- Fuel for the bores, little needed until power grows: small but
      -- common, found within ~63 tiles of tunnel, ~37 000 coal a vein.
      -- Rare: the crashed ship's floor 2 radar helps find the first.
      {name = "coal", cell = 24, chance = 0.267, radius = {3, 4.5}, hardness = 40,
        drops = {{name = "coal", chance = 0.5, minimum = 1, maximum = 1}}}
    },
    unlocks = {
      {item = "ttc-iron-rich-rock", technology = "ttc-iron-discovery"}
    }
  },
  -- Copper, coal and more iron.
  {
    name = "floor_3",
    surface_name = "ttc-floor-3",
    tunnel_tile = "ttc-floor-3-ground",
    tunnel_look = "red-desert-2",
    -- The deep shafts are projects: 1200 clay heads, and the drill stops
    -- whenever its output isn't cleared. 8 stone a second (~12 000 in all)
    -- and a touch of floor 2's iron-rich rock and coal.
    shaft = {
      hits = 30000,
      drops = {
        {name = "stone", chance = 0.2, minimum = 2, maximum = 2},
        {name = "ttc-iron-rich-rock", chance = 0.01, minimum = 1, maximum = 1}
      },
      -- Water, piped down from the surface (water pipes, floor 2): 6 000 in
      -- all.
      fluid = {name = "water", per_hit = 0.2}
    },
    reached_unlocks = {"ttc-reach-floor-3"},
    hits_per_tile = 160,
    -- Per step: ~72 iron-rich and ~21 copper-rich rock (~14 iron and ~4
    -- copper plates when ground) and ~64 stone. Copper is scarce in the
    -- walls: enough to get going, the rest from the veins. Plain ore and coal
    -- only in the veins.
    drops = {
      {name = "ttc-iron-rich-rock", chance = 0.225, minimum = 1, maximum = 1},
      {name = "ttc-copper-rich-rock", chance = 0.0667, minimum = 1, maximum = 1},
      {name = "stone", chance = 0.2, minimum = 1, maximum = 1},
      -- Now and then a biter egg (one every ~10 tiles), which hatches if
      -- it isn't dealt with in time.
      {name = "ttc-biter-egg", chance = 0.0006, minimum = 1, maximum = 1}
    },
    veins = {
      {name = "copper-ore", cell = 30, chance = 0.6, radius = {1.98, 3.54}, hardness = 40,
        drops = {{name = "copper-ore", chance = 0.5, minimum = 1, maximum = 1}}},
      {name = "coal", cell = 30, chance = 0.6, radius = {1.41, 3.54}, hardness = 40,
        drops = {{name = "coal", chance = 0.5, minimum = 1, maximum = 1}}},
      {name = "iron-ore", cell = 30, chance = 0.6, radius = {1.98, 3.54}, hardness = 40,
        drops = {{name = "iron-ore", chance = 0.5, minimum = 1, maximum = 1}}}
    }
  },
  -- No veins: everything is in the walls, so this is the floor for digging
  -- out on a large scale. A little sulfur, oily rock (ground and separated
  -- for crude oil) and biter eggs. Coal comes down from floor 3.
  {
    name = "floor_4",
    surface_name = "ttc-floor-4",
    tunnel_tile = "ttc-floor-4-ground",
    tunnel_look = "dry-dirt",
    -- 834 steel heads; hardened stone that doesn't stack and can't be sorted
    -- by hand, 5 a second (~8 300 in all).
    shaft = {
      hits = 100000,
      drops = {
        {name = "ttc-hardened-stone", chance = 1 / 12, minimum = 1, maximum = 1}
      },
      -- Drilling mud (water and rock dust): 50 000 in all, 5 000 dust.
      fluid = {name = "ttc-drilling-mud", per_hit = 0.5},
      unlocks = {
        {progress = 0.5, technology = "ttc-manhole"}
      }
    },
    reached_unlocks = {"ttc-reach-floor-4"},
    hits_per_tile = 640,
    -- Per step: ~26 iron-rich, ~26 copper-rich and ~26 oily rock, ~10
    -- sulfur, ~87 stone, ~1 small biter egg and now and then a medium one.
    drops = {
      {name = "ttc-iron-rich-rock", chance = 0.02, minimum = 1, maximum = 1},
      {name = "ttc-copper-rich-rock", chance = 0.02, minimum = 1, maximum = 1},
      {name = "ttc-oily-rock", chance = 0.02, minimum = 1, maximum = 1},
      {name = "sulfur", chance = 0.008, minimum = 1, maximum = 1},
      {name = "stone", chance = 0.068, minimum = 1, maximum = 1},
      -- Small ones about every other tile; medium ones every ~10 tiles, as
      -- often as floor 3's small ones.
      {name = "ttc-biter-egg", chance = 0.0008, minimum = 1, maximum = 1},
      {name = "ttc-medium-biter-egg", chance = 0.00015, minimum = 1, maximum = 1}
    },
    veins = {}
  },
  -- Hot rock: only coolant-cooled bores can work here. Uranium.
  {
    name = "floor_5",
    surface_name = "ttc-floor-5",
    tunnel_tile = "ttc-floor-5-ground",
    tunnel_look = "red-desert-0",
    needs_coolant = true,
    -- Medium biters and spitters, a big one now and then.
    evolution = 0.55,
    -- 889 reinforced heads; hardened stone at three times the rate, 15 a
    -- second (~33 300 in all).
    shaft = {
      hits = 400000,
      drops = {
        {name = "ttc-hardened-stone", chance = 1 / 12, minimum = 1, maximum = 1}
      },
      -- Into hot rock: bore coolant, 80 000 in all (16 000 petroleum gas).
      fluid = {name = "ttc-coolant", per_hit = 0.2}
    },
    reached_unlocks = {"ttc-reach-floor-5"},
    hits_per_tile = 2560,
    -- Per step: ~77 iron-rich and ~77 copper-rich rock (~15 plates of
    -- each), ~10 sulfur, ~164 stone. Uranium only in its veins.
    drops = {
      {name = "ttc-iron-rich-rock", chance = 0.015, minimum = 1, maximum = 1},
      {name = "ttc-copper-rich-rock", chance = 0.015, minimum = 1, maximum = 1},
      {name = "sulfur", chance = 0.002, minimum = 1, maximum = 1},
      {name = "stone", chance = 0.032, minimum = 1, maximum = 1}
    },
    veins = {
      -- Nests in the hollows: open one only when ready to fight.
      cavern(64, 0.3, {6, 11}),
      {name = "uranium-ore", cell = 29, chance = 0.6, radius = {0.89, 2.24}, hardness = 40,
        drops = {{name = "uranium-ore", chance = 0.0625, minimum = 1, maximum = 1}}},
      -- Rare earths, only here: refined to neodymium for magnets, and an
      -- oxide for processing units (prototypes/rare_earths.lua).
      {name = "ttc-rare-earth-rock", sprite = "stone", tint = {r = 0.95, g = 0.8, b = 0.4}, cell = 33, chance = 0.5,
        radius = {0.89, 2.24}, hardness = 40,
        drops = {{name = "ttc-rare-earth-rock", chance = 0.125, minimum = 1, maximum = 1}}},
      {name = "iron-ore", cell = 31, chance = 0.6, radius = {1.34, 2.68}, hardness = 40,
        drops = {{name = "iron-ore", chance = 0.25, minimum = 1, maximum = 1}}},
      {name = "copper-ore", cell = 31, chance = 0.6, radius = {1.34, 2.68}, hardness = 40,
        drops = {{name = "copper-ore", chance = 0.25, minimum = 1, maximum = 1}}}
    }
  },
  -- The deepest floor, for now: hotter still. Gas seeping from fissures,
  -- magma pockets to draw heat from, and caverns of fully grown biters.
  {
    name = "floor_6",
    surface_name = "ttc-floor-6",
    tunnel_tile = "ttc-floor-6-ground",
    tunnel_look = "nuclear-ground",
    -- Named for what it is down here, not after a blast.
    tunnel_name = "ttc-scorched-rock",
    needs_coolant = true,
    -- Big biters and spitters; behemoths once evolution reaches 0.9.
    evolution = 0.85,
    -- 500 depleted uranium heads. Hardened stone at floor 5's shaft rate,
    -- 15 a second (~41 700 in all).
    shaft = {
      hits = 1500000,
      drops = {
        {name = "ttc-hardened-stone", chance = 1 / 36, minimum = 1, maximum = 1}
      },
      -- Lubricant: 37 500 in all.
      fluid = {name = "lubricant", per_hit = 0.025}
    },
    reached_unlocks = {"ttc-reach-floor-6"},
    hits_per_tile = 10240,
    -- Per step: ~102 iron-rich and ~102 copper-rich rock (~20 plates of
    -- each), ~20 sulfur, ~225 stone.
    drops = {
      {name = "ttc-iron-rich-rock", chance = 0.005, minimum = 1, maximum = 1},
      {name = "ttc-copper-rich-rock", chance = 0.005, minimum = 1, maximum = 1},
      {name = "sulfur", chance = 0.001, minimum = 1, maximum = 1},
      {name = "stone", chance = 0.011, minimum = 1, maximum = 1}
    },
    veins = {
      cavern(64, 0.35, {8, 14}),
      -- Magma pockets: break into one and it floods with magma.
      {name = "ttc-magma", sprite = "stone", tint = {r = 1, g = 0.45, b = 0.2}, icon = "tile/ttc-magma", magma = true,
        cell = 40, chance = 0.5, radius = {2.5, 5}, hardness = 1,
        drops = {{name = "stone", chance = 0.02, minimum = 1, maximum = 1}}},
      -- Gas fissures: breaking in leaves a fissure seeping petroleum gas
      -- (and pollution) until a gas extractor caps it.
      {name = "ttc-gas", sprite = "stone", tint = {r = 0.85, g = 0.85, b = 0.55}, icon = "fluid/petroleum-gas",
        resource = {name = "ttc-gas-fissure", amount = 900000}, cell = 36, chance = 0.5, radius = {0.8, 1.6},
        hardness = 1, drops = {{name = "sulfur", chance = 0.004, minimum = 1, maximum = 1},
          {name = "stone", chance = 0.016, minimum = 1, maximum = 1}}},
      {name = "iron-ore", cell = 36, chance = 0.6, radius = {1.34, 2.68}, hardness = 40,
        drops = {{name = "iron-ore", chance = 0.25, minimum = 1, maximum = 1}}},
      {name = "copper-ore", cell = 36, chance = 0.6, radius = {1.34, 2.68}, hardness = 40,
        drops = {{name = "copper-ore", chance = 0.25, minimum = 1, maximum = 1}}}
    }
  }
}

-- Developer mode (shared/developer.lua): stone and hardened stone drop this
-- many times less often, from every wall, vein and shaft. A drop has a
-- `minimum`; a vein's own `chance` is how often it shows up, left alone.
layers.developer_stone_divisor = 5
local developer_stone = {["stone"] = true, ["ttc-hardened-stone"] = true}
local function thin_stone(value)
  if type(value) ~= "table" then
    return
  end
  if value.minimum and value.chance and developer_stone[value.name] then
    value.chance = value.chance / layers.developer_stone_divisor
  end
  for _, child in pairs(value) do
    thin_stone(child)
  end
end
if require("shared.developer") then
  thin_stone(layers)
end

return layers
