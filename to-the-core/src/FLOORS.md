# Floor plan: surface to floor 6

Status: the surface and floors 1–6 are implemented (floors 3–6 still need
playtesting and balance). Floor 6 is the deepest, for now. All numbers live
in `shared/layers.lua`, `shared/bore.lua`, `shared/progression.lua` and
`prototypes/items.lua`.

Floors 1–5 cover about **half the tech tree**, up to the chemical (blue)
science tier, and the start of the production (purple) and utility (yellow)
tiers; floor 6 the rest. The rocket silo is built down through every floor
from floor 4 on (SILO.md); a launch wins the game.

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
  digging that tile out below if it's rock: a 21st of the shaft
  from that floor (hits, rock and fluid) a tile: the core drill digs the 21
  tiles of its pit's plus one at a time from the middle out, each a hole once
  through, and either drill carries on the other's tile, so a core drill
  built over a shaft hole drills have mostly dug only finishes it. Anything stepping on a
  hole falls to the floor below, 80 damage a floor (through holes below
  too; biters at most half their health); items fall
  as well. A player who lands with no stairs up to walk to is stranded:
  after 10 s they take 10 damage a second (no armour helps) until they die
  and respawn (on the surface, as after any death below); bodies below stay as long as they hold anything. Only **scaffolding** goes over a hole (mined, it's open again),
  and platforms never move onto a bare one. A shaft's pit is a plus (the
  5x5 but its corners) once the core drill is through, its stairs over the
  ends of two arms; on a floor the stairs up from the floor above take the
  other two, so the open hole is 3x3, railed along the stairs; on the surface
  those two arms are open to jump in. Back up is by the stairs. **Stairs**
  (3x1; 10 rock, 5 iron) are built over three holes in a row: the holes
  under them turn to stairwell, solid to walk on, the hole's stone face
  showing in front; their way back up appears at the same spot on the
  floor below, on stairwell too. The core drill's are the same stairs, but can't be picked
  up.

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
  tile, stairwell too: a shaft's pit, a plus of 21 onto the landing below
  once the core drill is through, passes 2.1%.
- **Air handling** (ventilation: after electric machinery, 4 floor pipes
  crafted), for floors too deep for vents to keep up. It all runs on
  **compressed air**, whose temperature is how polluted the air was where it
  was drawn (75 °C from a chunk at 75; up to 500 °C). A chunk holds 10 000
  units of it, so a unit at T carries T / 10 000 pollution, and that moves
  with the air; pipes and tanks mix it by amount, which keeps the total
  exact (`shared/air.lua`, `runtime/pollution.lua`).
  - **Air intake** (2x2, surface only: it needs open sky): draws 200 a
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
  ~3 vents), ~63 000 on floor 4 (~350 a minute: ~8 vents, or ~7 air
  exchangers at the haze level fed 40 °C air, fewer where it's fouler). Smelting (steel for drill heads) and grinding waste rock make
  most of it; digging itself little. Floor 4's walls pay back their oil
  even with reinforced heads (~0.7 petroleum a hit, their plastic ~0.2), and
  a large bore digging them about covers its own coolant. Floor 6's gas
  fissures add 2 a second each until capped.

## Getting rid of rock

Every floor yields far more stone than anything needs, and it's hard to get
rid of. From floor 2 (they need iron and gears), a **grinder** (burner, 2x2)
crushes stone to gravel, gravel to sand and sand to dust; each step turns 3
items into 2 (1.5, 3 and 6 s), so 3 stone grinders need 4 gravel grinders,
about 5 sand grinders and 8 winnowers behind them (13.5 s for 3 dust); the **electric duster** (electric engines) is a
winnower with an electric fan, ten times as fast.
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
that runs into one isn't held up for long, at the cost of most of the vein.
**Mining productivity** (floor 5 on) adds to everything a vein gives, as to
base game ore; the walls' drops stay as they are. Its levels are researched
by digging uranium ore: 40 000 for the first (~10 min of floor 5's
reference operation, ~4 300 a minute), 80 000 and 160 000 (floor 6) for
the next. Set by hand, to retune from playtests. The walls themselves give no plain ore from floor 2 on, only
iron- and copper-rich rock, which is ground (a gravel and 80% granules, 4 to
a plate); iron-rich rock can also be sorted by hand (a stone and 80%
granules, 1 s), copper-rich rock can't. Plain ore is in the veins.

Per tile (a 2-wide step is two tiles, a large bore's three):

| Floor | Hits a tile | Wall drops a tile | Veins: hits a tile, drops a tile |
|---|---|---|---|
| 1 | 10 | 3 clay, 1.5 stone, 2.2 biomass, 0.5 sand | stone 400, 600 stone (an obstacle); clay 200, 300 clay |
| 2 | 40 | 22.5 iron-rich rock, 5 stone | stone 1600, 2400 stone; coal 1600, 800 coal |
| 3 | 160 | 36 iron-rich rock, 10.7 copper-rich rock (scarce: copper is mostly in the veins), 32 stone | copper, iron and coal 6400, 3200 ore or coal |
| 4 | 640 | 12.8 iron-rich rock, 12.8 copper-rich rock, 12.8 oily rock, 5 sulfur, 44 stone, 0.5 small and 0.1 medium biter eggs | none: everything is in the walls |
| 5 | 2560 | 38 iron-rich rock, 38 copper-rich rock, 5 sulfur, 82 stone | uranium, rare earths, iron and copper 102 400: 6 400 uranium ore, 12 800 rare-earth rock, 25 600 iron or copper; caverns |
| 6 | 10 240 | 51 iron-rich rock, 51 copper-rich rock, 10 sulfur, 113 stone | iron and copper 409 600, 102 400 ore; caverns, magma pockets and gas fissures (plain rock's hardness) |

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
| 5 | uranium | ~197 tiles (~3.1 h) | ~8 tiles | ~52 000 ore |
| 5 | iron, copper | ~200 tiles (~3.3 h) | ~13 tiles | ~335 000 ore each |
| 5 | cavern | one in every ~13 600 tiles of rock | ~250 tiles | nests |
| 6 | cavern | one in every ~11 700 tiles of rock | ~400 tiles | nests |
| 6 | magma pocket | one in every ~3 200 tiles | ~45 tiles | heat |
| 6 | gas fissure | one in every ~2 600 tiles | ~5 tiles | one fissure |
| 6 | iron, copper | one in every ~2 200 tiles each | ~13 tiles | ~1.35 million ore each |

## Drill heads

They wear out like repair packs. Up to reinforced, each kind hits three times as fast as the
one before and lasts longer, so better heads keep up with harder rock;
depleted uranium is a third faster than reinforced and lasts almost seven
times as long. However fast the head, a bore hits no more than two of its
floor's wall tiles' worth a second, veins included (an electric pusher's
pace through walls; it rests in between, "soft rock"): 20 hits a second on
floor 1, 80 on floor 2, 320 on floor 3, so it binds only near the surface.

| Head | Lasts | Hits/s | Made from | Unlocked |
|---|---|---|---|---|
| Wooden | 10 hits | 0.33 | 2 wood, 1 stone | start |
| Unfired clay | 1 | 1 | 5 clay, shaped | first burner bore crafted (floor 1) |
| Clay | 25 | 1 | 5 clay, shaped, then fired | first burner bore crafted (floor 1) |
| Iron-tipped clay | 25 | 3 | 1 clay head, 2 gears (4 iron plates, 0.16 a hit) | first iron plate (floor 2) |
| Steel | 120 | 3 | 2 steel, 4 iron sticks, 2 electronic circuits (14 iron plates, 3 copper: 0.12 and 0.025 a hit) | electronics (floor 3) |
| Reinforced | 450 | 9 | 6 steel, 1 sulfur, 3 advanced circuits | floor 4 |
| Depleted uranium | 3000 | 12 | 6 steel, 2 uranium-238, 3 advanced circuits | uranium processing (floor 5) |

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
| Electric tunnel bore (Mk2) | 2 | electricity, 300 kW | coolant inlets on the back and sides (40 a second, floors 5 and 6 only) | 20 iron, 10 gears, bricks, glass, 5 circuits | electric machinery (first steam engine, floor 3) |
| Large tunnel bore (Mk3) | 5 | electricity, 750 kW | coolant inlets on the back and sides (100 a second; without it 40% speed, and none on floors 5 and 6); 3x3 | electric bore, 50 steel, gears, circuits, pipes | oil processing |

**Bore unloader** (belt, 5 iron, 5 gears, 2 circuits; unlocked by crafting 4
electric bores): a red 1x1 loader built against any bore, taking its drops
out onto a belt. Always unloads (built or turned to load, it turns back);
against anything but a bore it stands still. On the bore's platform it rides
along when pushed.

**Modules** (floor 4): the electric bore takes 2, the large bore 3 and the
core drill 4; speed, efficiency and pollution, not productivity (the drops
come per hit, by script). Speed modules make a bore hit faster; a large
bore's coolant is drawn a second, so it goes further a hit.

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
  really move something; bores can read hits remaining.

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
| 3 → 4 | drilling mud (100 water + 10 dust → 100, assembling machine 2, electric machinery; an electric or large bore can run on it too, at 60% speed, 25% on floors 5 and 6) | 0.5 | 50 000 (5 000 dust) |
| 4 → 5 | bore coolant (the large bore's) | 0.2 | 80 000 (16 000 petroleum gas) |
| 5 → 6 | lubricant | 0.025 | 37 500 |

| Shaft | Hits | Heads | Head materials | Fuel | Time | Brings up |
|---|---|---|---|---|---|---|
| Surface → 1 | 100 | 10 wooden | 20 wood, 10 stone | ~1 coal | 15 s | ~240 clay, ~90 sand |
| 1 → 2 | 2 000 | 80 clay | 400 clay (+ ~6 coal to fire them) | ~8 coal | 1.7 min | ~200 stone, ~75 iron-rich rock |
| 2 → 3 | 30 000 | 1 200 clay | 6 000 clay (+ ~85 coal to fire them) | ~115 coal | 25 min | ~12 000 stone, ~300 iron-rich rock |
| 3 → 4 | 100 000 | 834 steel | 1 668 steel, 3 336 iron sticks, 1 668 electronic circuits (11 700 iron plates, 2 500 copper) | ~125 coal | 28 min | ~8 300 hardened stone |
| 4 → 5 | 400 000 | 889 reinforced | 5 334 steel, 889 sulfur, 2 667 advanced circuits | ~170 coal | 37 min | ~33 300 hardened stone |
| 5 → 6 | 1 500 000 | 500 depleted uranium | 3 000 steel, 1 000 uranium-238 (~10 100 uranium ore), 1 500 advanced circuits | ~470 coal | 1.7 h | ~41 700 hardened stone |

What that means upstream and downstream:

- **Clay:** the 2 → 3 shaft's 6 000 clay is about a quarter of a clay
  vein's worth of floor 1's spare clay (a vein gives ~27 000 clay and its
  own digging takes ~3 600 of it back as heads); plain floor 1 walls leave
  only 0.1 clay a hit spare, ~60 000 hits of bore digging.
- **Iron:** the 3 → 4 shaft's 10 000 plates is ~40 000 iron granules, i.e.
  ~50 000 iron-rich rock ground (floor 3 walls give 0.1 a hit), or
  10 000 iron ore from veins.
- **Steel:** the 4 → 5 shaft's 8 000 steel is 40 000 iron plates on top.
- **Rock to get rid of:** the 2 → 3 shaft's 8 stone a second needs ~3
  stone grinders (3 stone a second each, plus 6 gravel and 12 sand
  grinders and 12 winnowers to finish it off); hardened stone (5 s a piece
  to gravel, for now) needs 25 grinders on the 3 → 4 shaft and 75 on the
  4 → 5 one, to keep up.
- **The drill's fuel:** no shaft brings up anything to burn; the drill's
  fuel comes from the floor it stands on.

## Reference operation and pacing

`tests/drilling_time.sh` works out how long each floor takes with a
reference mining operation: one stage a floor, from arriving until the
shaft down is through (floor 6: until the silo stands and its rocket is
made). Every stage keeps the bores of the stages before it and adds its own
(floors 1 and 2's wall bores stop after floor 2), and all of them, the
floors above too, dig with the stage's heads (the best by then; the core
drill uses them for the shaft). What a stage has left over at its end (but
rock, ground and winnowed away) carries over to the next:

| Floor | Adds | Heads |
|---|---|---|
| 1 | 3 burner bores on floor 1's walls (clay) | clay |
| 2 | 3 burner bores on floor 2's walls | clay |
| 3 | 3 electric bores: 2 on iron veins, 1 copper | steel |
| 4 | 4 electric bores on floor 4's walls | reinforced |
| 5 | 2 large bores on uranium veins | depleted uranium |
| 6 | 2 large bores on floor 6's walls; 9 hole drills | depleted uranium |

Where a stage's bores are all on veins (floors 3 and 5), it also has 2
bores of its tier digging room on the new floor's walls while it's the
lowest floor; they stop at the next.

Bores on floors 5 and 6 carry speed modules (3 in a large bore), and mining
productivity is at level 1 on floor 5, 2 on floor 6 (+10% a level). Iron and
copper come from floor 3's veins in the script: a vein hit gives 0.5 ore
there, 0.25 on floors 5 and 6 (whose veins hold far more a tile), and floor
3's take no coolant. In play floor 3's veins (~79 000 ore) run out fast, and
moving deeper costs little: what a bore uses up as it goes, for 100 iron
ore,

| Vein bore | Ore a minute | Iron | Copper | Oily rock | Uranium ore |
|---|---|---|---|---|---|
| Floor 3, electric, steel heads | 180 | 23 | 5 | 0 | 0 |
| Floor 3, electric, reinforced | 540 | 16 | 6.7 | 0.9 | 0 |
| Floor 3, electric, depleted uranium | 720 | 2.4 | 1 | 0.1 | 1.3 |
| Floor 5 or 6, large, reinforced, speed modules | 1 080 | 32 | 13 | 5 | 0 |
| Floor 5 or 6, large, depleted uranium, speed modules | 1 440 | 4.8 | 2 | 2.5 | 2.7 |

(plus, for a large bore, ~28 stone ground to dust for its coolant). Every
vein pays for itself; reinforced heads on deep veins least (a third of the
iron back). Depleted uranium heads last almost seven times as long, so they
cost a seventh as much a hit; the iron and copper support is sized on floor
4, when every bore wears reinforced heads, which is why their 450 hits (300
before: 62 bores at the most instead of 48) matter more than their recipe.
Moving the iron and copper support to floor 5 from there costs only a few
more bores.

The walls give less with depth: 9 hits an iron plate on floor 2, 22 on
floor 3, 250 on floor 4, 333 on floor 5, 1 000 on floor 6.

**Support bores** are sized by the script: the clay drills (floor 1's
clay veins) as many as keep clay from holding a stage up, sized afresh each
stage and digging only while clay is needed (4 on floor 2, one after that,
~0.6 clay veins in all, mostly floor 2's shaft heads and the silo); stone
bores (floor 3's walls) the same way, since every wall gives stone: none
until the large bores' coolant (2 430 stone a minute on floor 5, ground to
dust) outruns it, 4 on floors 5 and 6; the rest (coal, iron, copper, floor
4's walls for oil, uranium) as many as dig what the whole operation uses up
as it goes (heads, fuel, power, coolant), so the reference bores' digging
all goes to the stage's needs. Spare stone carries over to the next stage
(what it doesn't use is ground away), and on floor 6 the silo's holes and
round shafts bring up their rock too: there stone is a matter of getting rid of it
(41 of floor 6's processing buildings). Sulfur is made from
petroleum; what floor 4's walls give saves that oil.

A stage's time is the longest of the core drill's dig and, for each
material, what the stage needs once (the shaft's heads, fluid and fuel, the
stage's own new bores and pushers, on floor 6 the silo with its holes and the
round shaft dug out on every floor) over what's spare of it a minute. As of 0.1.2:

| Floor | Bores (support) | Bore share | Buildings (new) | Time | Held up by | So far | In play | So far |
|---|---|---|---|---|---|---|---|---|
| 1 | 3 | 21% | 1 (1) | 19 min | clay (400 for the shaft's heads, bricks for its 3 bores) | 19 min | 1.3 h | 1.3 h |
| 2 | 11 (5) | 36% | 3 (2) | 25 min | the core drill (4 clay drills) | 44 min | 2.5 h | 3.7 h |
| 3 | 12 (7) | 37% | 16 (16) | 28 min | iron ore (the room bores' steel heads) | 1.2 h | 4.0 h | 7.7 h |
| 4 | 19 (12) | 42% | 49 (33) | 37 min | the core drill | 1.8 h | 5.6 h | 13.4 h |
| 5 | 33 (22) | 48% | 72 (29) | 1.7 h | the core drill | 3.6 h | 6.8 h | 20.1 h |
| 6 | 33 (22) | 48% | 150 (78) | 2.9 h | the silo's holes (one platform of 9 hole drills) | 6.4 h | 8.8 h | 28.9 h |

**In play:** what the player does is build, and builds run in parallel:
30 min times the square root of the stage's new processing buildings
(furnaces, assemblers, grinders, winnowers, refineries...) and new bores,
those with modules counting twice (the bores on floors 5 and 6); in the
time the bores leave them: they take 8% of it for one bore, 8% more each
time their number quadruples (24% at 4, 40% at 16, 56% at 64). A stage
takes at least three times its own time. The buildings do all the stage's
production over its play time, at 80% of the time: what the bores use up
in the stage's own time of digging (spread over the play time, so the bores
dig slower), its one-off needs, and grinding its spare stone to dust and
winnowing it away. More time needs fewer buildings, which take less time to
build: the two are settled together (10 rounds, halfway each time).
Buildings stay from stage to stage. The script also counts the veins each
stage digs out: by floor 6, ~9 of floor 3's iron veins and ~6 of its
copper ones, ~6 of floor 5's uranium veins.

That comes to ~29 h, within the 20–40 h target. Floor 6 is at its least
(three times its own time: the silo's holes); the others are building time,
floor 4's heads (steel furnaces) and floor 5-6's grinding the most.

What set the numbers (0.1.1): with every bore on the best heads, the heads'
running costs decide how many support bores there are, and reinforced heads
(floor 4) set most of them: their steel (iron veins), circuits' plastic and
sulfur (oil from floor 4's walls), with dust for drilling mud and coolant
(stone). Oil ran away before: an oily rock gave 9 petroleum, and the plastic
in reinforced heads' circuits cost more than floor 4's walls gave back;
now an oil sand separates into 100 crude oil (36 petroleum an oily rock),
and reinforced heads take 1 sulfur. The large bore's coolant matters less:
at 30 a second instead of 100 it would save ~7 bores.

(Each stage builds its own bores from what they all dig, though the first
are built before the rest dig, so the figures are a little short.)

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
  power connectors), lamps, radars, winnowers, floor pipes, the core drill, turrets,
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
  crafted there); floor 6's 20 processing units, 10 low density structures
  and 50 steel. From floor 5 they find caverns too.
  Lakes for water.
- **Make:** wooden drill heads, stone furnaces.
- **Shaft to floor 1:** 100 hits (10 wooden heads), 4 hits in 5 bringing up
  3 clay and 9 in 10 a sand (~240 clay, ~90 sand to start with, small drops so it doesn't hang on luck). The core drill takes any
  drill head and hits 20 times as fast as a burner bore with it. The
  core drill is the factory's main sink for drill heads. With "Use
  loaders" ticked in its panel (off by default), a red loader on each
  side without stairs carries its drops out (up to 30 a second), once that
  side is dug out.

## Floor 1 — clay (hardness 10) ✔

- **Arrival unlocks:** the burner tunnel bore (wood, clay bricks, glass), glass (smelted from sand). Bricks are fired from clay. Clay drill
  heads and the burner pusher only come with the first bore crafted, so the
  first shaft's clay can't all go into heads and leave none for the bore's
  bricks.
- **Landing:** only the shaft's 5x5 (the 5x3 drill, the stairs up beside
  it) and two rows beyond each stairs are open; the rest has to be dug
  out.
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
  (~5 plates of each), ~10 sulfur, ~87 stone and about one small biter egg,
  five times as often as on floor 3, and now and then (every ~10 tiles) a
  medium one, which hatches a medium biter.
- **Oil:** oily rock grinds to gravel and oil sand (80%); the **oil
  separator** (electric, 3x3, oil gathering) splits each oil sand into a sand
  and 100 crude oil in 2 s, ~2 000 crude oil a step. No wells and no pumpjacks;
  the first 100 crude oil separated brings oil processing.
- **Arrival unlocks:** reinforced drill heads, oil gathering (the oil
  separator), plastics, sulfur processing, military 3 (poison and slowdown
  capsules, made with foul compressed air) and the rest of the military tier.
- **Large bore:** oil processing brings the large tunnel bore and
  its coolant: 100 water, 20 petroleum gas and 2 dust make 100 bore coolant
  in a chemical plant; with lubricant, 4 lubricant replace the petroleum. A
  large bore uses 100 a second while digging (without it, 40% speed), so the
  oil industry and the rock disposal both feed it.
- **Shaft to floor 5:** 400 000 hits — 889 reinforced heads (5 334 steel, 889 sulfur, 2 667 advanced circuits: a head factory to run in parallel), about 37
  minutes: hardened stone at three times the rate, 15 a second (~33 300).

## Floor 5 — hot rock (hardness 2560)

- **Hazard — heat:** only coolant-cooled bores dig here: the large tunnel bore,
  or the electric one with coolant piped in (40 a second); the burner bore stops
  with "too hot", an electric one with no coolant waits for it.
- **Walls give per step:** ~77 iron-rich and ~77 copper-rich rock (~15
  plates of each), ~10 sulfur, ~164 stone; uranium, iron and copper veins. Uranium is
  only in its veins.
- **Arrival unlocks:** the blue tier (with blue crafting milestones along
  the way), and the start of the production and utility tiers (below).
  Floor 5 is dug with reinforced heads; the first uranium ore dug brings
  uranium processing, and with it **depleted uranium drill heads**, tipped
  with its uranium-238, for floor 6.
- **Caverns:** hollows in the rock, full of biter nests and worms (see
  Caverns). The floor's enemies start at evolution 0.55: medium biters and
  spitters, a big one now and then.
- **Shaft to floor 6:** 1 500 000 hits — 500 depleted uranium heads (3 000
  steel, 1 000 uranium-238, 1 500 advanced circuits), and 37 500 lubricant,
  about 1.7 hours: hardened stone at ~7 a second (~41 700).

## Floor 6 — magma and gas (hardness 10 240), the deepest for now

- **Hazard — heat:** as on floor 5, only coolant-cooled bores dig
  here, with depleted uranium heads: a 3-wide step is 30 720
  hits, ~4 minutes.
- **Walls give per step:** ~102 iron-rich and ~102 copper-rich rock (~20
  plates of each), ~20 sulfur, ~225 stone; iron and copper veins, four
  times floor 5's.
- **Caverns:** bigger than floor 5's, at evolution 0.85: big biters and
  spitters and big worms; behemoths once evolution reaches 0.9, which
  pollution (mostly), time and killed nests bring, at a seventh of the
  usual pace by then: ~8 hours at floor 4's pollution.
- **Magma pockets:** breaking into one floods the whole pocket with
  **magma**, which nothing walks, builds or moves a platform onto. A
  **magma tap** (3x3, 50 steel, 10 heat pipes, 50 concrete, 10 processing
  units) stands only on magma and gives 20 MW of heat for nothing, up to
  1000 °C, like a nuclear reactor without fuel (no neighbour bonus). Heat
  pipes take it to heat exchangers and steam turbines; no heat pipe goes
  through a floor, so the room around a pocket, and water piped down six
  floors (1200 a second a floor pipe column, ~115 MW of heat exchangers),
  are the limits. Power connectors take the power up.
- **Gas fissures:** breaking into one leaves a fissure (crude oil's look,
  yellower) that seeps 2 pollution a second until a **gas extractor** (a
  pumpjack: 10 steel, 10 gears, 5 advanced circuits, 10 pipes) caps it,
  drawing petroleum gas: ~30 a second, never running dry.
- **Arrival unlocks:** magma taps, heat pipes, heat exchangers and steam
  turbines; the gas extractor; floor 6's radar; and the rest of the
  production and utility tiers (below).
- **Shaft to floor 7:** none: floor 6 is the deepest, for now.

## Caverns (floors 5 and 6)

Hollows hidden in the rock like veins (`cavern` in `shared/layers.lua`),
showing as darker rock with a nest's icon once a tunnel reaches them. They
stay sealed until a bore breaks into one: then the whole cavern opens at
once (`runtime/deep.lua`), and nests (one for every ~70 of its tiles,
biters and spitters in turn) and worms (one for every ~45, sized by the
floor's evolution) wake in it, away from the breach. Room for free, at the
price of a fight: open one when ready. Sealed, they hold no enemies and take
no pollution in; once open, the nests soak up pollution and send attacks
down the tunnels like any. Each floor has its own evolution (enemy
evolution is kept per surface): 0.55 on floor 5, 0.85 on floor 6, set when
the floor is first reached.

## Tech tree

There is no science and no lab. Red, green, military and blue technologies
unlock by progression instead (`shared/progression.lua`): each has a goal,
such as reaching a floor, a discovery, or producing or building so many of
something. Science pack technologies are removed, and what needed the
military, blue or later packs needs what those packs needed. The tree's
trunk is reaching each floor, so only reaching floor 1 shows at the start,
and a technology only shows once it can actually be worked on.

**Counted goals are chosen** (`prototypes/milestones.lua`,
`runtime/progression.lua`), so working on one is a choice, one at a time.
Each costs one "milestone", which no lab makes: the player selects it in the
research screen (or queues it), its description states the goal, and the
script moves its bar as the goal is reached:

- **Counted goals** (produce, build or kill so many, any amount of a fluid,
  so many of each of a few items) count only what's done while the
  technology is the current research; switching away keeps what it had.
- **One thing to happen** (the first bore, grinder, iron plate or steam
  engine, a floor reached, something dug up) stays a trigger technology, as
  the base game's first ones: not chosen, researched by itself once met and
  its prerequisites are done, counting everything so far. (Otherwise the
  moment can pass: the iron-rich rock the shaft to floor 2 brings up stops
  once the core drill moves on, and everything after iron would stay
  locked.)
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
| Craft 1 000 iron and 200 copper plates (floor 3, while researching) | ore grinding: ore to 5 granules in a grinder |
| Craft the first steam engine (floor 3) | electric machinery: electric grinder, assembling machine 2 |
| Craft 4 floor pipes (after electric machinery) | ventilation: air intake, air exchanger, air discharge point |
| Reach floor 3 | radar, toolbelt, steel |
| Craft circuits (20/25/50/100) | circuit network, lamps, repair packs, fast inserters |
| Craft 10 steel plates (floor 3) | electric energy distribution 1, power connector |
| Craft steel / engines / plastic | engines, fluid handling (10 engines), railways, advanced circuits |
| Reach floor 4 | oil gathering (oil separator), plastics, sulfur |
| Craft the first advanced circuit / 50 more | modules / each level-1 module |
| Craft 20 copper plates (floor 3) | gun turrets |
| Kill 50 enemies (while researching) | damage and shooting speed 1 |
| Reach floor 2 | military: submachine gun, shotgun |
| Reach floor 4 | military 3 (capsules take foul compressed air), flamethrower, energy shields |
| Separate 100 crude oil (floor 4) | oil processing |
| Kill 250 enemies (while researching) | damage and shooting speed 2 |
| Craft piercing rounds / grenades / explosives | defender, damage upgrades, rocketry, land mines |
| Craft plastic, heavy oil, lubricant, robot frames | advanced oil, lubricant, electric engines, robotics |
| Craft processing units / batteries | lasers |
| Craft 50 level-1 modules of a kind | that kind's level 2 |
| Reach floor 5 | batteries, power armour, laser weapons, tank |
| Dig up uranium ore (floor 5) | uranium processing |
| Craft 50 speed modules / 500 fast belts (floor 5) | assembling machine 3, express belts |
| Craft 40 U-235 / 100 and 50 uranium fuel cells (floor 5) | Kovarex, reprocessing, portable fission reactor |
| Craft heavy oil (10 000, floor 5) | coal liquefaction |
| Craft bulk inserters, locomotives, logistic robots (floor 5) | inserter capacity 4, braking force 3–4, robot storage 2, robot speed 3–4 |
| Kill 1 000–1 500 enemies (floor 5) | military 4, damage, shooting speed and laser upgrades 5–6 |
| Craft distractors / destroyers / U-238 / cluster grenades | destroyer, follower count 4, uranium ammo, stronger explosives 4 |
| Craft 4 laser rangers (floor 4) | rocket silo 1/4, survey: the stake |
| Break a level of the silo through (after the survey) | rocket silo 2/4, shaft and lining: the walls, every level |
| Craft 100 LDS / processing units / rocket fuel / explosives, 20 storage tanks, 20 000 bore coolant, 200 engines (after 2/4) | rocket silo 3/4, one fit-out per level side by side (surface, floors 1–6) |
| Fit out every level (after all seven 3/4) | rocket silo 4/4, rocket: the segments, the rocket silo and the rocket |
| Reach floor 6 | spidertron, logistic system, power armour Mk2, personal roboport Mk2, beacons, artillery, landfill, the rest of the inserter, braking, robot and mining upgrades |
| Craft 50 level-2 modules of a kind (floor 6) | that kind's level 3 |
| Craft 500 U-235 (floor 6) | atomic bomb |
| Kill 2 500–5 000 enemies (floor 6) | the last damage and shooting speed upgrades |

The space science pack's endless levels have no floor to come with: they
are out of the game (prototypes/progression.lua), for now.

## Open questions

- **Enemies:** biter eggs in the walls from floor 3 (medium ones on floor
  4), and caverns of nests on floors 5 and 6. Anything on the surface?
- **Floor 7 and the core:** the silo plan (SILO.md, on its own branch) wants
  seven floors; the endless levels could come back with launches.
