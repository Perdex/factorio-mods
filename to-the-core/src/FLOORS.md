# Floor plan: surface to floor 5

Status: the surface and floors 1–5 are implemented (floors 3–5 still need
playtesting and balance). All numbers live in `shared/layers.lua`,
`shared/bore.lua`, `shared/progression.lua` and `prototypes/items.lua`.

Floors 1–5 cover about **half the tech tree**, up to roughly the chemical
(blue) science tier. Floors 6+ are for the rest.

**Pacing target:** 20–40 hours for the whole game; 5–10 hours to reach
floor 5 (1–2 hours for a speedrunner). The game should demand careful
infrastructure planning — rock disposal, one-way logistics between floors,
veins as long projects — rather than a straight-line run.

The loop on every floor:

1. **Arrive** by the core drill's shaft onto a small landing. The arrival
   unlocks the floor's basic tools.
2. **Dig out room** with tunnel bores. Wall hardness (hits per tile) grows
   about 4x per floor, so opening space is always a major project; in return
   every tile is rich in the floor's materials. A bore's hits land on the
   tiles in front of it in turn, skipping open ones, and every tile takes
   the floor's hits per tile and gives the same drops, whatever the bore: a
   faster bore only gets there sooner. So a face that is half open takes
   half the hits and gives half the drops, rock beside a vein gives the
   average of the two, and a 3-wide large bore's step takes and gives 1.5 times a
   2-wide bore's. The amounts below are per 2-wide step (two tiles).
3. **Find** the floor's resources in the walls. The first find of a key
   resource unlocks the next tier (a "discovery").
4. **Supply the shaft down**: the core drill on each floor needs a steady
   flow of something made from what the floors above produce.

## Going under something means going down a floor

- **Underground belts and pipes-to-ground** really go underground: the base
  game's belts are replaced by a *down* and an *up* end, each its own recipe
  from half the old pair's ingredients, unlocking together. A belt going
  down drops to an outlet directly below on the next floor, facing the same
  way; one coming up rises from an inlet directly below. Pipes-to-ground are
  replaced by one *floor pipe* (half the old pair's ingredients, with the
  pipe in steam power), whose lower end opens directly below; fluid flows
  either way through it, evening out its two ends, up to 1200/s. Its top end
  is a pipe-to-ground to look at and use: it connects on one side and turns;
  the bottom end connects all round.
- **Low pipes** (floor 3: an iron and a copper plate each): flat pipes on a
  copper grating, to walk over and build on, since pipes otherwise block
  the way. They only connect to each other and to a **low pipe riser**,
  which takes them up to a normal pipe (its low side behind it, its normal
  side the way it faces). Two can't share a tile or cross, so they're no
  underground pipe; whether building on them stays is up to playtesting.
  They're drawn on the floor, under what stands on them (the script draws
  their shape), so their window shows no fluid. Both ends
  are placed from the upper floor, or with *Build from below* (Alt+K or its
  shortcut) from the lower one, the top end going directly above. To cross something, route the belt or pipe
  through the floor below and bring it back up.
  Belt ends are linked belts: items keep their lane, at the tier's speed.
  On the deepest floor there is nothing to go under.
- Water is piped down from the surface's lakes; there is no water
  underground.
- **Power connector** (with electric energy distribution 1, 10 steel
  plates crafted): a top and a bottom pole, directly above each other,
  joined by a hidden wire, so both floors are one power network.
- All need the spot below to be dug out and free: otherwise the piece goes
  back into your hand. Removing either end removes both. Their ghosts (from
  blueprints, or placed by hand) obey the same rule, and show their other
  end planned on the floor below until they're built.
- **Holes** (halfway down the shaft to floor 4; SILO.md): a **hole drill**
  (1x2, electric) breaks through the floor under the tile in front of it,
  where the floor below is dug out: a twenty-fifth of the shaft from that
  floor (hits, rock and fluid) a tile. Anything stepping on a hole falls to
  the floor below, 40 damage a floor (through holes below too); items fall
  as well. Only **scaffolding** goes over a hole (mined, it's open again),
  and platforms never move onto a bare one. A shaft's pit is a 5x5 hole once
  the core drill is through, fenced along its stairs. Back up is by the
  stairs.

## Pollution underground

Underground absorbs no pollution (`runtime/pollution.lua`,
`prototypes/underground.lua`): not the rock, not the tunnels' ground (each
floor's own copy of a base tile), not mobile floor. And it stays in the
chunks that have been dug out: the game spreads it into the rock like
anywhere else, so every second whatever got into a rock chunk next to dug
ground is put back into the dug chunks beside it. So it builds up where the
digging is, and only leaves through air vents.

- **Air vent** (2x2, with automation: 10 iron plates, 20 bricks, 5 gears): a
  hole in the ceiling that blocks radiation but lets air pass. Every second
  each side passes 0.8% of its chunk's
  pollution to the other, so pollution works its way up floor by floor to
  the surface, which absorbs it. It needs a floor below with dug-out ground
  under it; it can be built on the surface. Holes (SILO.md) pass 0.1% a
  tile: a shaft's pit, a 5x5 hole onto the landing below once the core
  drill is through, passes 2.5%.
- **Air handling** (ventilation: after electric machinery, 4 floor pipes
  crafted), for floors too deep for vents to keep up. It all runs on
  **compressed air**, whose temperature is how polluted the air was where it
  was drawn (75 °C from a chunk at 75; up to 500 °C). A chunk holds 10 000
  units of it, so a unit at T carries T / 10 000 pollution, and that moves
  with the air; pipes and tanks mix it by amount, which keeps the total
  exact (`shared/air.lua`, `runtime/pollution.lua`).
  - **Electric air pump** (2x2, surface only: it needs open sky): draws 200 a
    second from its chunk, as hot as the chunk is polluted (30-50 near a
    busy base: take the intake further out for cleaner air), and takes that
    pollution with it.
  - **Air exchanger** (2x2, electric): swaps 200 a second of the air piped
    in for its chunk's air, 2% of it: out comes air as hot as the chunk is
    polluted, and the chunk loses 2% of the difference, 1 a second from a
    chunk at 100 with 50 °C air in. Cleaner air in takes more out; one at the
    haze level fed 40 °C air does about as much as an air vent. A few, in
    different chunks, rather than many in one.
  - **Air discharge point** (1x1): lets the air out where it stands, and the
    pollution it carries with it; best on the surface.
  - No barrels.
- **Danger:** over 100 pollution hurts, from nothing at 100 rising by 2
  health a second for every 100 more (4 at 300), dealt every ~9 s in one hit
  (often enough that health never regenerates); any underground chunk over 100 raises a
  "Pollution levels dangerous, build more vents or air exchangers!" alert. Over 75, a faint brownish haze drifts
  over the ground near players; from 100 it's thick, thicker the more
  pollution.
- **Pollution monitor** (floor 2: 5 iron plates, 2 glass, 2 bricks; no circuits,
  so it comes before copper): a tinted constant combinator that shows its
  chunk's pollution above it and outputs it as the Pollution signal, every
  second, and nothing else (no window, no signals of its own to set). Wires come with the circuit network on floor 3. It can stand on the
  surface.
- **Uses:** poison capsules take 1 000 compressed air and slowdown
  capsules 500, at 100 °C or more (military 3, floor 4): air from foul
  chunks.
- **How much:** `tests/pollution_estimate.sh` works out a rough figure from
  the machines' emissions and a playthrough (its `SCENARIO`). With the
  current numbers: ~300 on floor 1, ~9 000 while on floor 2 (75 a minute;
  ~2 vents to keep it under the haze), ~19 000 on floor 3 (~110 a minute,
  ~3 vents), ~118 000 on floor 4 (~650 a minute: ~18 vents, or ~15 air
  exchangers at the haze level fed 40 °C air, fewer where it's fouler). Smelting (steel for drill heads) and grinding waste rock make
  most of it; digging itself little. Floor 4's walls only pay back their oil
  dug with steel heads: reinforced heads' plastic and sulfur, or the large
  bore's coolant, cost more petroleum than a tile's oily rock gives.

## Getting rid of rock

Every floor yields far more stone than anything needs, and it's hard to get
rid of. From floor 2 (they need iron and gears), a **grinder** (burner, 2x2)
crushes stone to gravel, gravel to sand and sand to dust; each step turns 3
items into 2 and takes three times as long (1, 3 and 9 s), so one stone
grinder needs 2 gravel grinders, 4 sand grinders and 8 winnowers behind it.
With steam power, the **electric grinder** grinds twice as fast (electric
machinery: the first steam engine crafted).
Stone only stacks to 20 (gravel 40, sand and dust 50), so it can't simply be stockpiled. The deep shafts
bring up **hardened stone**, which doesn't stack at all and can't be sorted
by hand; for now a grinder takes 5 s to turn one into gravel. The **winnower**
(3x3, wind-driven, no fuel; like labs, inserters can hand its dust on to the
next winnower) lets the dust blow away — but only under open
sky, so the dust has to get back to the surface: carried up the stairs at
first, then on belts coming up from below. On floor 1 the stone simply has to be
stored. The sand on the way is welcome: it makes glass.

## Fuel

A tunnel bore burns the same per hit whatever its tier, by drill head:
450 kJ with wooden heads, 150 kJ with clay and 50 kJ with iron or
iron-tipped clay (coal holds 4 MJ). Floors 1 and 2 are dug with clay heads
(0.0375 coal a hit). With the burner pusher (one 5 s push a step, 0.004 a
hit) and firing the heads in a stone furnace (0.003 a hit), a plain floor 1
step costs 0.0445 coal a hit.

Plain rock holds no coal anywhere. Floor 1's clay holds **biomass** (old
roots and peat, 1 MJ, a quarter of coal) at 0.22 a hit: 0.055 coal's
worth, a quarter more than its digging burns, so floor 1 keeps itself
going: its clay and stone veins give nothing to burn (0.04 coal a hit to
dig), and the spare pays for about one vein hit for every four plain ones
(a whole clay vein, ~18 000 hits, takes ~70 000 plain hits' spare). Wooden
heads get only about 50% back. Floor 2's rock gives nothing to burn, so
floor 1's biomass (and the surface's huge rocks, 24–50 coal each) has to
feed it until coal veins turn up on floor 2; from then on coal comes from
coal veins. Not counted: the core drill (shafts give nothing to burn) and
grinders (about 0.011 coal a hit's worth of rock).

## Walls and ore veins

Each floor hides veins in its rock (`veins` in `shared/layers.lua`): patches
forty times harder to dig than the plain rock around them (clay twenty), which yield their resource
instead of the floor's usual drops. They show as ore on the rock face once a
tunnel exposes them, so they can be dug around — or into, when the resource
is worth it. Once 100 copper plates have been crafted (vein crushing), a bore can also
be set to **crush veins** (its wall panel): each hit
on a vein counts ten, still bringing out one hit's drops, so a wide platform
that runs into one isn't held up for long, at the cost of most of the vein. The walls themselves give no plain ore from floor 2 on, only
iron- and copper-rich rock, which is ground (a gravel and 80% granules, 4 to
a plate); iron-rich rock can also be sorted by hand (a stone and 80%
granules, 1 s), copper-rich rock can't. Plain ore is in the veins.

Per tile (a 2-wide step is two tiles, a large bore's three):

| Floor | Hits a tile | Wall drops a tile | Veins: hits a tile, drops a tile |
|---|---|---|---|
| 1 | 10 | 3 clay, 1.5 stone, 2.2 biomass, 0.5 sand | stone 400, 600 stone (an obstacle); clay 200, 300 clay |
| 2 | 40 | 22.5 iron-rich rock, 5 stone | stone 1600, 2400 stone; coal 1600, 800 coal |
| 3 | 160 | 36 iron-rich rock, 10.7 copper-rich rock (scarce: copper is mostly in the veins), 32 stone | copper, iron and coal 6400, 3200 ore or coal |
| 4 | 640 | 12.8 iron-rich rock, 12.8 copper-rich rock, 12.8 oily rock, 5 sulfur, 44 stone, 0.5 biter eggs | none: everything is in the walls |
| 5 | 2560 | 38 iron-rich rock, 38 copper-rich rock, 5 sulfur, 82 stone | uranium, iron and copper 102 400, 51 200 ore |

How often veins turn up and how much they hold. "Found within" is the
average straight 2-wide tunnel before one shows on its walls, and the time
that takes one bore with the floor's heads; the aim is no more than ~4 h on
average (so ~8 h even when unlucky), and much less for the veins progress
leans on:

| Floor | Vein | Found within | Size | A whole vein |
|---|---|---|---|---|
| 1 | clay | ~100 tiles (~0.55 h) | ~90 tiles | ~27 000 clay (2.4 h) |
| 1 | stone | ~90 tiles (~0.5 h) | ~41 tiles | ~25 000 stone |
| 2 | coal | ~190 tiles (~2.1 h; the ship's floor 2 radar finds the first) | ~46 tiles | ~37 000 coal (10 h) |
| 2 | stone | ~185 tiles (~2.1 h) | ~33 tiles | ~79 000 stone |
| 3 | iron, copper | ~158 tiles (~2.4 h) | ~25 tiles | ~79 000 ore each (7.3 h) |
| 3 | coal | ~168 tiles (~2.5 h) | ~20 tiles | ~65 000 coal |
| 5 | uranium | ~197 tiles (~3.1 h) | ~8 tiles | ~420 000 ore |
| 5 | iron, copper | ~200 tiles (~3.3 h) | ~13 tiles | ~670 000 ore each |

## Drill heads

They wear out like repair packs. Each kind hits three times as fast as the
one before and lasts longer, so better heads keep up with harder rock.

| Head | Lasts | Hits/s | Made from | Unlocked |
|---|---|---|---|---|
| Wooden | 10 hits | 0.33 | 2 wood, 1 stone | start |
| Unfired clay | 1 | 1 | 5 clay, shaped | first burner bore crafted (floor 1) |
| Clay | 25 | 1 | 5 clay, shaped, then fired | first burner bore crafted (floor 1) |
| Iron-tipped clay | 25 | 3 | 1 clay head, 2 gears (4 iron plates, 0.16 a hit) | first iron plate (floor 2) |
| Steel | 120 | 3 | 2 steel, 4 iron sticks, 2 electronic circuits (14 iron plates, 3 copper: 0.12 and 0.025 a hit) | electronics (floor 3) |
| Reinforced | 300 | 9 | 6 steel, 4 plastic, 4 sulfur, 2 electronic circuits | floor 4 |
| Hardened | 3000 | 27 | 5 steel, 2 plastic | not for now |
| Carbide | 15 000 | 81 | 5 steel, 5 sulfur, 1 advanced circuit | floor 6 (not yet) |

Each floor is mostly dug with the heads of the floor above: clay heads from
floor 1 dig floor 2, where automation has to start, so they keep coming down
from floor 1. With floor 2's iron they can get iron teeth: three times the
pace (and a third of the fuel a hit), for 2 gears a head (0.16 plates a
hit), more than floor 2's walls give (0.11 a hit: 12.8 plates a step
against 9). Steel heads take steel and circuits, so they come with
electronics on floor 3: dearer still (14 iron plates and 3 copper a head),
but they last 120 hits, so 0.12 plates a hit, the better use of iron. Plain
rock doesn't pay for them (floor 3's walls give 0.045 plates a hit): iron
veins do, at 0.5 iron ore a hit, 4.3 times what steel heads cost (iron teeth
3.1 times).

Soft heads wear out on harder rock: wooden heads from floor 2 down, clay
(and unfired clay) heads from floor 3 down, hit 75% slower and last 75%
fewer hits there. A head still lasts as long, but deals a quarter of its hits,
for four times the fuel a hit. This holds for tunnel bores and for the core
drill standing on that floor (so the core drill on floor 2 still digs the
shaft to floor 3 with clay heads at full rate).

## Tunnel bores

| Bore | Speed | Power | At its rear | Made from | Unlocked |
|---|---|---|---|---|---|
| Burner tunnel bore (Mk1) | 1 | fuel, 150 kW | nothing | wood, clay bricks, glass | floor 1 |
| Electric tunnel bore (Mk2) | 2 | electricity, 300 kW | loaders (can be switched off) | 20 iron, 10 gears, bricks, glass, 5 circuits | electric machinery (first steam engine, floor 3) |
| Large tunnel bore (Mk3) | 5 | electricity, 750 kW | loaders, coolant inlet (100 a second); 3x3 | electric bore, 50 steel, gears, circuits, pipes | oil processing |

Splitters unlock on floor 2 (200 belts crafted), but take circuits: one
more thing to want once copper turns up; so do fast splitters, with red belts
after 200 yellow belts. Copper is scarce in floor 3's
walls (under a third of the iron), so the first copper has to be spent with care
until a copper vein is found.

Floors 1 and 2 have no electricity (no copper for poles), so they are dug
with burner bores; the electric ones come with steam power on floor 3, and
power connectors bring their electricity down to the floors below.

Bores only dig. Once nothing solid is left in front, a bore waits, burning no
heads, for something to move it:

- **Burner pusher** (first burner bore crafted; wood, bricks): one push every 5 s, burns
  fuel. **Electric pusher** (electronics): one push a second.
- **Rotator** (electric machinery): on mobile floor, turns the whole
  platform a quarter turn about its own tile. Like a pusher it charges all
  the time (a second) and then waits with a full bar until asked: a button
  in its window, or a clockwise or anticlockwise arrow signal, even for a
  single tick; so at most once a second. Buildings turn with it (builder inserters build turned the
  same way); nothing moves unless all of it can turn onto clear ground,
  and nobody stands on the platform or where it turns to.
- A pusher moves itself, pushing any building directly in front of it. On
  **mobile floor** it moves the whole connected platform instead: tiles,
  buildings, ghosts, players, vehicles and items on the ground. All or nothing: anything
  that can't move, like a bore that hasn't cleared its face, stops the push, so
  bores on one platform stay side by side. Buildings must stand wholly on the
  tiles; transfer ends and rails can't be on a platform that moves.
- **Mobile floor** (with automation, floor 2): 4 clay bricks + 2 iron plates a tile.
- **Builder inserter** (10 mobile floor crafted): picks up only what it can build in front of it,
  and builds it, at a set rotation and, for wide buildings, reaching to a set
  side. Facing backward from a platform, it lays belts, pipes and poles behind.
  Tiles too, over natural ground only. A pole it builds takes on the red and green wires
  of the nearest pole it connects to that has them.
- **Wires** stay connected when pushed, however far they stretch, so a platform
  keeps power and signals; poles laid behind it are only for show or for tapping
  the line along the way.
- **Signals:** pushers have a circuit enable condition and can pulse when they
  really move something; bores can read hits remaining and "cannot move".

Corner bores, for platforms moving in several directions, are next.

Veins are meant to be long projects, like base-game ore patches (a few
hundred thousand ore at first, millions later): a coal vein step on floor 2
is 3200 hits (~27 min for an electric bore with clay heads), a floor 3 vein step
12 800 hits (~36 min for an electric bore with steel heads), and a vein is tens to a
hundred tiles, best dug from all sides at once.

## Core drill stages

**Circuit network:** wired, the core drill can read (its depth panel, as
well as the furnace's own settings) its inputs (drill heads and fuel), its
outputs (what the shaft brought up), the hits dug so far (D) and the hits
left to the floor below (H). The choices go with copy-paste, blueprints and
the drill when it breaks through.

What each shaft takes and gives in all, with the heads meant for it (a head
lasts its stated hits, so heads are hits over those, and the core drill hits
20 times as fast as a burner bore with the same head). Fuel is the drill's own (300 kW;
coal at 4 MJ). Worked out from `shared/layers.lua`, `shared/bore.lua` and
`shared/shaft.lua`; rerun the numbers when those change.

From floor 2 on (water pipes bring the floor pipe there, so water can be
piped underground) the core drill also needs a fluid piped in, different for
each shaft, drawn per hit:
it stops without it ("Needs …"). It has a pipe connection near a corner of
each side; two always face the stairs, two can be reached.

| Shaft | Fluid | A hit | In all |
|---|---|---|---|
| 2 → 3 | water, piped down from the surface | 0.2 | 6 000 |
| 3 → 4 | drilling mud (100 water + 10 dust → 100, assembling machine 2, electric machinery; a large bore can run on it too, at half speed) | 0.5 | 50 000 (5 000 dust) |
| 4 → 5 | bore coolant (the large bore's) | 0.2 | 100 000 (20 000 petroleum gas) |

| Shaft | Hits | Heads | Head materials | Fuel | Time | Brings up |
|---|---|---|---|---|---|---|
| Surface → 1 | 100 | 10 wooden | 20 wood, 10 stone | ~1 coal | 15 s | ~240 clay, ~90 sand |
| 1 → 2 | 2 000 | 80 clay | 400 clay (+ ~6 coal to fire them) | ~8 coal | 1.7 min | ~200 stone, ~75 iron-rich rock |
| 2 → 3 | 30 000 | 1 200 clay | 6 000 clay (+ ~85 coal to fire them) | ~115 coal | 25 min | ~12 000 stone, ~300 iron-rich rock |
| 3 → 4 | 100 000 | 834 steel | 1 668 steel, 3 336 iron sticks, 1 668 electronic circuits (11 700 iron plates, 2 500 copper) | ~125 coal | 28 min | ~8 300 hardened stone |
| 4 → 5 | 500 000 | 1 667 reinforced | 10 000 steel, 6 667 plastic, 6 667 sulfur, 3 333 electronic circuits (53 300 iron plates, 5 000 copper) | ~210 coal | 46 min | ~41 700 hardened stone |

What that means upstream and downstream:

- **Clay:** the 2 → 3 shaft's 6 000 clay is about a quarter of a clay
  vein's worth of floor 1's spare clay (a vein gives ~27 000 clay and its
  own digging takes ~3 600 of it back as heads); plain floor 1 walls leave
  only 0.1 clay a hit spare, ~60 000 hits of bore digging.
- **Iron:** the 3 → 4 shaft's 10 000 plates is ~40 000 iron granules, i.e.
  ~50 000 iron-rich rock ground (floor 3 walls give 0.1 a hit), or
  10 000 iron ore from veins.
- **Steel:** the 4 → 5 shaft's 10 000 steel is 50 000 iron plates on top.
- **Rock to get rid of:** the 2 → 3 shaft's 8 stone a second needs ~3
  stone grinders (3 stone a second each, plus 6 gravel and 12 sand
  grinders and 24 winnowers to finish it off); hardened stone (5 s a piece
  to gravel, for now) needs 25 grinders on the 3 → 4 shaft and 75 on the
  4 → 5 one, to keep up.
- **The drill's fuel:** no shaft brings up anything to burn; the drill's
  fuel comes from the floor it stands on.

## Surface (no ore, radioactive)

- **Radiation:** a character on the surface loses 2 health a second (of
  250). Armor
  keeps some of it off: the radiation shielding every player starts in 80%,
  light armor 40%, heavy and modular armor 60%, power armor 80%, Mk2 90%;
  each falls apart after 360 s worn on the surface (its health bar shows
  the wear). Nothing on respawn: fish from the lake heal, and the stairs are
  near. Below ground there is none.
- **Building:** what the surface is needed for stands it: belts (and belt
  ends), inserters, chests, pipes, pumps and offshore pumps, power poles (and
  power connectors), lamps, winnowers, floor pipes, the core drill, turrets,
  walls and gates, and the rocket silo (only up here: it needs open sky, as
  winnowers do; space may yet be a way out). Anything else can be built
  there too, with a notice, but loses 1 health a second until it breaks
  (`runtime/radiation.lua`).
- **Has:** trees (wood), rocks (stone), the crash site: the core drill in
  the ship along with 5 wooden drill heads and resource radars for floors 1
  and 2, and 2 coal
  (to start it with), 15 iron plates and a floor 3 resource radar in the
  wreckage; the player carries a pistol and 10
  rounds. The floor 1 radar, used once on floor 1,
  reveals one tile of the nearest vein not yet found (not stone) and says
  which way it lies. Each floor has its own radar, working only there and
  made, dearly, of what that floor brings: floor 1's of 50 bricks, 25 glass
  and 10 wood; floor 2's of 80 iron plates, 20 gears and 20 glass; floor 3's
  of 12 electronic circuits, 25 copper cable and 20 steel (each with
  reaching its floor); floor 4 has no veins and no radar; floor 5's is 10
  processing units, 20 advanced circuits and 50 steel (once 10 of them are
  crafted there).
  Lakes for water.
- **Make:** wooden drill heads, stone furnaces.
- **Shaft to floor 1:** 100 hits (10 wooden heads), 4 hits in 5 bringing up
  3 clay and 9 in 10 a sand (~240 clay, ~90 sand to start with, small drops so it doesn't hang on luck). The core drill takes any
  drill head and hits 20 times as fast as a burner bore with it. The
  core drill is the factory's main sink for drill heads. With "Use
  loaders" ticked in its panel (off by default), a yellow loader on each
  side without stairs carries its drops out (up to 30 a second), once that
  side is dug out, like a bore's.

## Floor 1 — clay (hardness 10) ✔

- **Arrival unlocks:** the burner tunnel bore (wood, clay bricks, glass), glass (smelted from sand). Bricks are fired from clay. Clay drill
  heads and the burner pusher only come with the first bore crafted, so the
  first shaft's clay can't all go into heads and leave none for the bore's
  bricks.
- **Landing:** only the drill's spot, the stairs and one row beyond them are
  open, as wide as the drill; each side is reached by its own stairs, the
  rest has to be dug out.
- **Walls give per step:** ~6 clay, ~3 stone (rubble to get rid of — a
  central theme), ~4.4 biomass (fuel), ~1 sand. 0.8 clay heads and 20 s per step in a
  burner bore.
- **Clay balance:** a clay head (5 clay) lasts 25 hits, 0.2 clay a hit. Plain
  walls give 0.3 a hit, so only a third of the heads made can be sent to the
  core drill or floor 2; a clay vein (200 hits a tile) gives 1–2 a hit, so 87% can, 13 times
  as many spare heads per hit. The clay veins are floor 1's real head
  factories. Stone veins give no clay at all.
- **No iron here:** supplies are carried down the stairs.
- **Shaft to floor 2:** 2 000 hits (80 clay heads, 400 clay): 2 stone and
  0.75 of floor 2's iron-rich rock a second (~200 and ~75; the rock is
  sortable from the first that comes up, and sorted gives ~15 iron, a
  head start on the first grinder), so floor 1 has no iron of its own.
- **Base tech tier:** none yet (stone furnaces, hand crafting).

## Floor 2 — iron, no copper (hardness 40) ✔

- **Arrival unlocks:** grinders (2 crafted unlock winnowers) and smelting
  granules. The first grinder crafted unlocks automation (the burner
  assembling machine) and mobile floor (10 crafted unlock builder
  inserters).
  Sorting iron-rich rock by hand comes earlier, on floor 1, with the first
  the shaft to floor 2 brings up (iron discovery). The first iron plate unlocks
  belts and mechanical inserters, 20 plates military 0: firearm magazines,
  light armour and stone walls. The burner mining drill never unlocks: there's no ore to mine.
- **Walls give per step:** 45 iron-rich rock and 10 stone (under a fifth of what
  walls give; from floor 4 down, half), nothing to burn; no iron veins and
  **no copper at all**:
  - **Sorted by hand** (1 s each): a stone, plus iron granules 80% of the
    time: as much iron as grinding gets out (~36 granules, ~9 plates a
    step), with no machines, but by hand.
  - **Ground** in a grinder (1 s each): one gravel, plus iron granules 80% of
    the time: ~36 granules a step. Four smelt into a plate, so ~9 iron
    plates a step, but iron-tipped heads (12.8 plates a step) would eat more,
    belts and all. So floor 2 is dug with clay heads sent down from floor 1,
    which forces floor 2's automation. Steel heads only come with floor 3's
    steel and electronics.
- **No electricity:** without copper there are no power poles, so the first
  assembling machine burns fuel (and needs no circuits), and steam power
  waits for floor 3's copper, and with it pipes, the pipe down and the
  offshore pump. The splitter and long-handed inserter, which
  take circuits, come with electronics.
- **Discovery — iron-rich rock:** sorting it by hand. Red tier (automation, logistics); military (submachine gun,
  shotgun) on arrival: pollution draws biters.
- **Shaft to floor 3:** 30 000 hits through floor 2's own rock — 1 200 clay
  heads (6 000 clay, about a quarter of a clay vein), about 25 minutes of
  digging: 8 stone a second (~12 000) and a touch of iron-rich rock, a real
  load for floor 2's grinders. The drill stops whenever its
  output isn't cleared away.
- **Problem it poses:** glass for pipes comes from floor 1 sand, water from
  the surface — the first cross-floor supply chains, all flowing down.

## Floor 3 — copper and coal (hardness 160)

- **Walls give per step:** ~72 iron-rich and ~21 copper-rich rock (~14 and
  ~4 plates, ground), ~64 stone, no coal; copper, iron and coal veins. A step
  takes 2.7 steel heads (37 iron and 8 copper plates' worth, ~2.6 times the
  iron its walls give: plain rock is dug for room, iron veins pay for the
  heads); clay heads only hit a quarter
  as fast and last a quarter of the hits here.
- **Small biter eggs:** one in the walls every ~10 tiles. An egg hatches
  after 3 minutes wherever it is (a bore's output, a belt, a chest, a pocket)
  into a small biter that attacks whatever is near; eggs don't burn. Send
  them off to a kill zone, or guard the bores. Gun turrets come
  with the first 20 copper plates, their damage and shooting speed 1 with 5
  turrets crafted: one more reason to want copper.
- **Discovery — copper-rich rock:** steam power (boilers, steam engines);
  crafting copper plates brings electronics, power poles and the green
  tier. The first steam engine crafted brings electric machinery: the
  electric grinder and the assembling machine 2.
- **Arrival unlocks:** sorting copper-rich rock and smelting its granules;
  the pipe up, so fluids can come back up; steel. 10 steel plates crafted
  unlock electric energy distribution 1 with the power connector.
- **Shaft to floor 4:** 100 000 hits — 834 steel heads (11 700 iron plates' and 2 500 copper plates' worth, about a seventh of an iron vein), about 28 minutes of
  digging: hardened stone, 5 a second (~8 300). Halfway down: holes
  (the hole drill and scaffolding).

## Floor 4 — sulfur and oil in the walls (hardness 640)

- **No veins:** everything is in the walls, so this is the floor for
  digging out on a large scale. Coal comes down from floor 3.
- **Walls give per step:** ~26 iron-rich, ~26 copper-rich and ~26 oily rock
  (~5 plates of each), ~10 sulfur, ~87 stone and about one biter egg, five
  times as often as on floor 3.
- **Oil:** oily rock grinds to gravel and oil sand (80%); the **oil
  separator** (electric, 3x3, oil gathering) splits each oil sand into a sand
  and 25 crude oil in 2 s, ~500 crude oil a step. No wells and no pumpjacks;
  the first 100 crude oil separated brings oil processing.
- **Arrival unlocks:** reinforced drill heads, oil gathering (the oil
  separator), plastics, sulfur processing, military 3 (poison and slowdown
  capsules, made with foul compressed air) and the rest of the military tier.
- **Large bore:** oil processing brings the large tunnel bore and
  its coolant: 100 water, 20 petroleum gas and 2 dust make 100 bore coolant
  in a chemical plant; with lubricant, 4 lubricant replace the petroleum. A
  large bore uses 100 a second while digging, so the oil industry and the rock
  disposal both feed it.
- **Shaft to floor 5:** 500 000 hits — 1 667 reinforced heads (10 000 steel, 6 667 plastic and sulfur, 3 333 circuits: a head factory to run in parallel), about 46
  minutes: hardened stone at three times the rate, 15 a second (~41 700).

## Floor 5 — hot rock (hardness 2560)

- **Hazard — heat:** only the coolant-cooled large tunnel bore can dig here; others
  stop with "too hot".
- **Walls give per step:** ~77 iron-rich and ~77 copper-rich rock (~15
  plates of each), ~10 sulfur, ~164 stone; uranium, iron and copper veins. Uranium is
  only in its veins.
- **Arrival unlocks:** the blue tier (with blue crafting milestones along
  the way). Hardened drill heads don't unlock for now: floor 5 is dug with
  reinforced ones.
- **Shaft to floor 6:** not yet — floor 5 is the deepest. Floor 6 is to
  bring carbide drill heads.

## Tech tree

There is no science and no lab. Red, green, military and blue technologies
unlock by progression instead (`shared/progression.lua`): each has a goal,
such as reaching a floor, a discovery, or producing or building so many of
something. Science pack technologies are removed, and what needed the
military, blue or later packs needs what those packs needed. The tree's
trunk is reaching each floor, so only reaching floor 1 shows at the start,
and a technology only shows once it can actually be worked on.

**Technologies are chosen** (`prototypes/milestones.lua`,
`runtime/progression.lua`), so the player always knows what's being
unlocked. Each costs one "milestone", which no lab makes: the player selects
it in the research screen (or queues it), its description states the goal,
and the script moves its bar as the goal is reached:

- **Counted goals** (produce or build so many) count only what's made while
  the technology is the current research; switching away keeps what it had.
- **First of a kind** (a count of 1: the first bore, grinder, iron plate,
  steam engine) counts everything made so far, as do **conditions** (a floor
  reached, something dug up), and they are researched by themselves once met
  and their prerequisites are done, chosen or not. Choosing one only shows
  the way. (Otherwise the moment can pass: the iron-rich rock the shaft to
  floor 2 brings up stops once the core drill moves on, and everything after
  iron would stay locked.)
- **Floor arrivals** and holes halfway down to floor 4 stay
  automatic: they come with an event of their own.

Production is read from the force's statistics on every surface, so
machines, hand crafting and what bores dig all count. Examples:

| Trigger | Unlocks |
|---|---|
| Craft the first grinder (floor 2) | automation (burner assembling machine), mobile floor |
| Dig up copper-rich rock (floor 3) | steam power, pipes, floor pipe, offshore pump |
| Craft 1 / 20 iron plates (floor 2) | belts and mechanical inserters / military 0: magazines, light armour, stone walls |
| Craft 10 belts | logistics |
| Craft 500 belts | logistics 2: red belts (the fast splitter waits for circuits) |
| Craft 10 copper plates (floor 3) | electronics, steel drill heads, iron sticks |
| Craft the first steam engine (floor 3) | electric machinery: electric grinder, assembling machine 2 |
| Craft 4 floor pipes (after electric machinery) | ventilation: air pump, air exchanger, air discharge point |
| Reach floor 3 | radar, toolbelt, steel |
| Craft circuits (20/25/50/100) | circuit network, lamps, repair packs, fast inserters |
| Craft 10 steel plates (floor 3) | electric energy distribution 1, power connector |
| Craft steel / engines / plastic | engines, railways, advanced circuits |
| Reach floor 4 | oil gathering (oil separator), plastics, sulfur, fluid handling (once 10 engines are crafted) |
| Craft 20 copper plates (floor 3) | gun turrets |
| Kill 50 enemies (while researching) | damage and shooting speed 1 |
| Reach floor 2 | military: submachine gun, shotgun |
| Reach floor 4 | military 3 (capsules take foul compressed air), flamethrower, energy shields |
| Separate 100 crude oil (floor 4) | oil processing |
| Kill 250 enemies (while researching) | damage and shooting speed 2 |
| Craft piercing rounds / grenades / explosives | defender, damage upgrades, rocketry, land mines |
| Craft plastic, heavy oil, lubricant, robot frames | advanced oil, lubricant, electric engines, robotics |
| Craft processing units / batteries | level-2 modules, lasers |
| Reach floor 5 | batteries, modules, power armour, laser weapons, tank |
| Dig up uranium ore (floor 5) | uranium processing |
| Reach floor 9 (none yet) | landfill |

Production, utility and space science technologies keep their costs and wait
behind reaching floor 6, until deeper floors exist.

## Open questions

- **Enemies:** biter eggs in the walls from floor 3 (more on floor 4) are
  the only enemies so far. Bigger eggs deeper down? Anything on the
  surface?
