# The rocket silo: a seven-story construction

Status: **playable, being balanced** (merged to master). Done: holes, the hole drill, scaffolding, shaft
pits as holes, the manhole's retirement, the survey (stake, outlines, the
shaft outlined, cleared by the player with warnings, progress per story, no magma in the round 13), the sections
(walls, fit-out, then making segments, each story on its own; placeholder
costs in `shared/silo.lua`), the silo window, the rocket (the surface
story ends in a real rocket silo; segments carried up; the launch's
exhaust; the base game's silo can't be crafted), and the art (sections and
the hole drill, tools/silo_gfx.py). Next: playtesting and balancing the
numbers (every cost in `shared/silo.lua` is a placeholder), and what each
story's fit-out really is. Each step has its technology ("The way to the
silo" below). The first launch is the win. A
second goal after it (something the rocket brings back for the way down
to the core?) may come later; nothing here should block one.

The silo is the first big late-game milestone: one building through seven
stories, from the surface (S) down to floor 6, the bottom. It needs floor 6
(FLOORS.md); floor 6 has **magma**, which the silo has to avoid. The suggestions below say what the
silo would like floor 6 to have.

Not built on the Rocket-Silo Construction mod: it does one surface only,
targets Factorio 2.0 (this mod is 2.1), and brings its own recipes,
technologies and compatibility swaps. Its idea is borrowed: each stage is a
machine with one fixed recipe, and finishing that recipe replaces it with
the next stage.

## Footprint

- **Shaft:** round, 9 tiles across (the 69 tiles whose middles are within
  4.5 of the middle tile's), the same spot on every story: no sense digging
  out a square. The building only ever takes these tiles: a 7x7 machine
  and four hidden 5x1 rims round it.
- **Apron:** a 2-tile ring around it, round and 13 across in all. Digging it out is up
  to the player, not required: the hole drill digs the rock under the
  shaft as it breaks through, so the floors needn't be dug out first. Dug
  out, the apron stays **buildable**: it's where the inserters, loaders,
  pipes and poles that feed the section go, and digging the floors out
  ahead lets hole drills work on several floors at once. The outline shows
  it as room to use, not as "keep clear".
- On the surface the shaft just has to be land (no water) and free of
  buildings; the surface isn't dug, and its apron is ordinary ground.
- **No magma** anywhere in the round 13 on floor 6 (or any floor that has
  it). Magma is placed from the map seed, like the veins, so this is
  known before anything is dug (to agree with floor 6's design).

## Stages

Each story goes through its stages by itself, as far as the rules below
allow: a story's walls and fit-out can go in as soon as its own shaft is
open, while the floors below are still being dug. The only link between
stories is that a hole opens onto the floor below (dug out under it, by the
hole drill if need be).

The stake comes partway through floor 4 (the silo survey technology: 4
laser rangers crafted, one for each corner, after reaching floor 4 and
holes; surveying is measuring), long
before the silo can be finished: it's the target for floors 5 and 6, which
are dug with its shaft in mind, and the upper stories can be built while
they are. The technologies after it ("The way to the silo" below)
unlock the stages.

1. **Survey.** A *silo survey stake* (cheap, 1x1, allowed on the
   radioactive surface: `shared/radiation.lua`) placed on any story, the
   surface or a floor, marks the shaft, at the same spot on every story.
   It's refused, and given back, where floor 6 has magma in the
   round 13: while one is held, its outline shows red where
   that is (`runtime/build_preview.lua`). Every story gets the shaft (red)
   and the apron round it (yellow) outlined along the tiles' edges, so the
   tiles to dig out or break through show one by one. Nothing is refused
   in the shaft: platforms, drills and whatever feeds them stand there
   while it's dug; clearing it is the player's job (step 3). Otherwise
   placing a stake
   checks nothing below: it's a plan. One silo at a time. Mining the stake
   cancels the whole silo, until the first hole in it is broken (holes
   there before the survey, a core drill's pit, don't count); from then on
   the stake can't be removed.
2. **Break through the floors** (S–5; floor 6 keeps its floor) with **hole drills**,
   one tile at a time, on the player's own platforms (see "Holes, hole
   drills and scaffolding" below). Nothing about this is special to the
   silo: it's 69 holes side by side, on six stories. A core drill's
   shafts can do part of it (see "The core drill's shafts").
3. **Clear the shaft, and the section appears.** Once a story is dug
   (every shaft tile broken through, floor 6's dug out by floor 5's holes
   or bores; on a floor, the yellow apron round it dug out too), whatever
   is still in the shaft gets a warning icon: each building standing over
   it, and each floor tile laid in it (scaffolding, mobile floor,
   concrete: any tile something places), and each bare hole in the apron
   (a hole there is fine once scaffolding covers it). The silo window
   counts them. Once
   none is left, the section appears. A section is an assembling machine
   with a fixed recipe, like every stage after it, and stands over the
   hole (holes don't block it). While its walls go in it's a building site:
   supports laid criss-cross round the open hole, which shows through
   (`silo-section-building.png`); from the fit-out on (as soon as the
   walls recipe finishes), the finished wall.
4. **Walls.** Line the shaft: a recipe per floor, its material by depth
   (concrete near the top; refractory or steel-lined on hot floor 5 and
   floor 6). Once a story's section stands, nobody can walk into its hole.
5. **Fit out.** Each story's own machinery (roles below), with its
   part's technology. When this is done
   a floor's section starts making its **rocket segment**, and the surface
   section turns into the real rocket silo (the base game's entity, kept
   because it does the launch). A rocket needs every floor's segment, so
   the first launch waits for all seven stories.

## The way to the silo: its technologies

The silo is built in four stages, and the technologies are named for
them, so the research screen reads as one build: "Rocket silo 1/4:
Survey", "Rocket silo 2/4: Shaft and lining", then one "Rocket silo 3/4"
for each level's fit-out ("Rocket silo 3/4, floor 1: Guidance"), and
last "Rocket silo 4/4: Rocket". Each description says what its stage is,
what to do, and what comes next. Stage 3's seven sit side by side after
the lining, and the player picks the order; their other prerequisites
differ, so they show up as their materials do. Stage 4 needs all seven.

### Rules

- **Every stage needs its technology.** A section moves on to a stage only
  once that stage's recipe is unlocked: `runtime/silo.lua` checks
  `force.recipes[name].enabled` before it places the next section, and
  again on `on_research_finished`. The stage recipes are ordinary unlocks
  (`hide_from_player_crafting`), so a technology's effects show exactly
  which stories it opens and what each takes (`silo.technology_recipes`
  in `shared/silo.lua`).
- **A finished stage turns into the next at once**: finished walls become
  the walled section, whether or not its stage is unlocked. Sections have
  no fixed recipe: `runtime/silo.lua` sets the stage's recipe (and
  `recipe_locked`, so the player can't pick one) only once its technology
  is researched. Until then it holds a placeholder recipe, "Needs
  research: <technology>" (`silo.placeholder_recipe`): nothing in, nothing
  out, never researched, so it doesn't run but the section still opens,
  with the silo window beside it. A story broken through before lining just stays open.
- **Levels don't wait for each other** until the rocket. Once a level's
  technology is done, it moves on as soon as its own shaft and materials
  allow: the upper levels get lined and fitted out on floors 4 and 5, long
  before floor 6. A fitted-out level stands as its segment's section (the
  surface's as the rocket silo), its recipe a placeholder, until stage 4; then every
  floor makes its segment (keeping one waiting) and the rocket silo builds
  the rocket.

### The technologies

| Technology | Prerequisites | Goal | Unlocks |
|---|---|---|---|
| 1/4: Survey | floor 4, holes, circuit network | craft 4 laser rangers | the stake |
| 2/4: Shaft and lining | 1/4, concrete | break the silo's shaft open through one level (condition) | walls, every level |
| 3/4, surface: Launch doors and fairing | 2/4, low density structure, electric engine | craft 100 low density structures | the surface's fit-out |
| 3/4, floor 1: Guidance | 2/4, processing unit, electric engine | craft 100 processing units | floor 1's fit-out |
| 3/4, floor 2: Upper stage | 2/4, rocket fuel, low density structure, fluid handling | craft 100 rocket fuel | floor 2's |
| 3/4, floor 3: Interstage | 2/4, explosives, electric engine | craft 100 explosives | floor 3's |
| 3/4, floor 4: Fuel tank | 2/4, rocket fuel, fluid handling | craft 20 storage tanks | floor 4's |
| 3/4, floor 5: Oxidizer tank | 2/4, oil processing, low density structure, fluid handling | make 20 000 bore coolant | floor 5's |
| 3/4, floor 6: Engines | 2/4, engine, processing unit, low density structure, fluid handling | craft 200 engines | floor 6's |
| 4/4: Rocket (the base game's rocket silo) | all seven 3/4 | fit out every level (condition) | every floor's segment; the surface's section turned rocket silo, and the rocket |

- **2/4** is one technology for all seven levels. Each level's own shaft
  sets when its walls can go in: the surface takes 276 hits with wooden
  heads, while floor 5 needs depleted uranium heads. It's a condition,
  researched as a floor's arrival is: its goal teaches the next step, and
  the first level through is nearly always the surface, in minutes.
- **3/4** is one technology per level (`part` in `shared/silo.lua`): its
  fit-out, the level's machinery. Their goals are milestones to choose:
  each ramps up the production line that level's segment will need.
- **4/4** stays the base game's rocket silo technology, so saves keep it
  (`silo.rocket_technology`). A condition too (`scripted` in
  `shared/progression.lua`): researched once every level is fitted out.
- In `tests/check_unlocks.py` every one of them can be had on floor 4's
  materials. The deep levels wait for their own shafts instead.

### How the player finds the way

- **Floor 4.** The survey brings the stake, and stage 2 shows
  after it: its goal says to break through a story. Hole drills are
  known by then, and the surface's 69 tiles go in minutes. Then the
  surface's walls ask for concrete, and floors 1–3 follow with clay and
  steel heads (floor 3's 276 000 hits with drilling mud are this floor's
  real job). Stage 3's seven show once the first story is through, and
  unlock as their materials come. Floor 4's own holes take reinforced heads
  and coolant (1.1 M hits).
- **Floor 5.** Floor 5's holes are the biggest job in the silo: 4.1 M hits,
  1 380 depleted uranium heads and 103 500 lubricant. They run beside the
  core drill's shaft to floor 6, and break into floor 6's rock before
  anyone gets there: `layers.surface` makes the floor on demand, at the
  floor's own evolution (`layers.allow_enemies`), so a cavern opened from
  above wakes as it would on arrival.
- **Floor 6.** Floor 5's holes have already dug floor 6's shaft out, so its
  section stands on arrival: walls, then the engines.
- **The silo window** says on each row what that story waits for ("Needs
  Rocket silo 3/4, floor 1: Guidance"), with a button that opens the technology in the
  research screen (`LuaPlayer.open_technology_gui`), where its goal shows.
  The rows are rebuilt only when what the stories wait for changes, so a
  click isn't lost to a refresh.

### Saves

On load, every stage a story already has gets its technology researched
(`silo.research_built_stages`), so whatever stands keeps going.
`reset_technology_effects` then gives a rocket silo researched on floor 6
its new unlocks.

### Pacing

`tests/drilling_time.sh` still puts the whole silo on floor 6, and that is
what holds floor 6 at its 3x minimum. In play the work spreads out: the
holes and walls for S–3 on floor 4, and the holes for floors 4 and 5 on
floor 5. Next: move each story's holes and stages to the floor they now
come on in the model, and check the "In play" total against 20–40 h.

## Holes, hole drills and scaffolding

Holes are a general mechanic, anywhere, not just for the silo. They
**replace the manhole**, and the core drill's shafts leave the same holes.

### The hole drill

- A small drill that breaks through the floor under **one tile**: the
  tile under the front of its body (its bit). The building is **1x2**,
  turnable (the bit always at the front), electric; it takes drill heads
  like the core drill (a furnace, one dig recipe per head) and, for the
  deep floors, the same fluid the shaft from that floor took, through a
  pipe connection at its back. Its drops come out of its output slots, to
  inserters at its sides or back.
- It works wherever the ground under its bit is solid floor, on any story
  with a floor below: the surface (it joins the surface's allowed
  buildings) down to floor 5. Over rock below, it digs that tile out as
  it breaks through (as a bore would). Falling into such a pit strands a
  player: no stairs up to walk to, so after 10 s they take 10 damage a
  second until they die and respawn (runtime/stranded.lua).
- **What a tile takes and gives:** a 21st of the shaft dug from that
  floor (the core drill digs the 21 tiles of its pit's plus, one at a time
  from the middle out; each keeps its hits, so either drill carries on the
  other's tile): its hits, its fluid and its drops, per tile. The head rules are the core drill's: weak heads are
  weak by the floor the drill stands on.
- **Speed:** 5 times a burner bore's hits with the same head (the large
  bore's pace), so a platform of 9 does the silo's 69 in about the time the
  core drill took for that floor's shaft, times 1.3.
- With its tile broken the drill waits, burning no heads, until it's
  moved over solid floor again (as a bore waits with nothing in front).
- **Each tile remembers its hits** (`storage.ttc.hole_progress`, per
  surface): a drill moved off a tile halfway, or taken up, leaves them, and
  whichever drill comes back to the tile goes on from there.
- **Wires**, as a pump's: the furnace's own enable condition (to switch
  single drills off on a pass) and contents, and from its panel (the tile's
  progress bar beside its window) the hits dealt to the tile (D) and left
  (H). A bore unloader at its side takes its drops out onto a belt.

| Through the floor | A tile: hits | The silo's 69 tiles | Fluid in all | With |
|---|---|---|---|---|
| S → 1 | 4 | 276 | none | wooden heads |
| 1 → 2 | 80 | 5 520 | none | clay heads |
| 2 → 3 | 1 200 | 82 800 | 16 560 water | clay heads |
| 3 → 4 | 4 000 | 276 000 | 138 000 drilling mud | steel heads |
| 4 → 5 | 16 000 | 1 104 000 | 220 800 coolant | reinforced heads (about 2 450 of them) |
| 5 → 6 | 60 000 | 4 140 000 | 103 500 lubricant | depleted uranium heads (1 380 of them) |

A platform of 9 drills hits 45 times as fast as one burner bore with the
same heads: 3 → 4 in ~34 min with steel heads (the shaft took 28),
4 → 5 in ~45 min with reinforced (37).

### Doing the whole shaft

The one rule: **a platform can't move onto a bare hole** (empty space),
but can move onto scaffolding. How a platform gets across its own holes is
the player's puzzle; there are many ways.

- A drill on mobile floor breaks the tile under the platform: the hole is
  the tile hidden under the mobile floor (LuaSurface.set_hidden_tile), and
  shows once the platform moves off it. Moving on forward is always
  possible: the holes are left behind.
- Coming back over them (a second pass, a column further along, or a
  platform turned by a rotator) needs scaffolding in them first. A
  **builder inserter** facing backward lays it into each hole as it opens
  behind the platform, the way it lays belts and poles now (it learns to
  build tiles: scaffolding, at least); or the player lays it by hand, or
  robots do.
- Starting with the bits on the last row of the shaft, the drills' backs and
  the pushers behind them stand in the 2-tile apron; the apron is just
  enough for a drill and one row behind it. Bigger platforms dig more apron.
- Across the width, drills side by side cover one column each, but with
  their inputs and outputs at their sides they want gaps: e.g. drills at
  every third column, 3 passes, the platform shifted a column sideways
  between passes by a pusher facing sideways (on circuits). The drill's
  enable condition keeps a stray drill from holing the apron on a pass.
- From one floor's view, a floor broken through is a round 9 of holes, some or all under
  scaffolding; pulling the scaffolding up (by hand, or robots with the
  deconstruction planner) opens the shaft.

### Holes

- **The hole tile:** walkable (that's how one falls in), not buildable: no
  building, no other tile goes over it, except scaffolding, and the
  silo's sections. Mobile floor can't be laid over one by hand; a platform
  can't move onto one (`mobile-platforms` needs a list of tiles a platform
  refuses, in its mod data, read by `platform.can_move`, which now only
  refuses tiles that block players).
- **Falling.** Whatever is on a bare hole falls to the floor below, landing
  at the same spot or, if that's taken (a building, the core drill), the
  **closest open tile**; landing on another bare hole, it falls on, and
  landing on stairs going down, on to the floor they lead to (jumping into
  the surface's pit lands on floor 2).
  - **Characters:** 80 physical damage a floor fallen (armor resists as
    usual): a one-floor drop is 80, three floors (240) is nearly all of a
    character's 250 health without armor, and the surface to floor 6 (480)
    needs good armor to survive.
  - **Biters** and other units: the same, but never more than half their
    health, however far: a small biter survives.
  - **Items on the ground**, spilled or dropped there: no damage.
- **Venting.** Every hole tile, bare or under scaffolding (it's a grating),
  passes **0.1%** a second of its chunk's pollution to the same chunk below
  and back, worked tile by tile (a hole across a chunk border just splits).
  Half the air vent's rate per tile (0.8% for its 2x2), so a shaft doesn't
  vent too much. The silo's 69 tiles are 6.9% a second: all seven stories
  even out within a couple of minutes, and the surface at the top absorbs
  it. It keeps venting once the walls are up and after the silo is
  finished: the shaft is the base's biggest chimney. Capped at 50% a chunk
  a second for huge fields of holes.
- Holes don't let the surface's radiation down (a TODO to reconsider).
- **Air vents stay:** they're the early game's way to vent, long before
  hole drills.

### The core drill's shafts

- The core drill is 5x3, its long side along the shaft it digs. When it
  breaks through it leaves a **plus** of hole tiles (the 5x5 but its
  corners, the nearest to round), as the hole drill leaves them, and goes
  on digging the next shaft at the same spot on the floor below, turned a
  quarter, so once it moves on from there too the holes line up: a fall
  from the surface can go all the way down the finished shafts.
- **Stairs** stand over the ends of two arms (the drill's own ends),
  their partner up at the same spot below, beside the next drill. The holes
  under stairs are **stairwell** tiles: solid, still holes for the air,
  and the hole's stone face shows in front of the stairs. On a floor the
  stairs up take the other two arms, so the open hole is the middle 3x3,
  with stairs all round it: the shaft is 5x5 all the way down.
- **Rails**: no fences. Wherever stairs border a hole, an unseen rail on
  that edge keeps anyone from walking off them into it. The pit's other
  sides are open (on the surface its other two arms, on a floor its
  corners): anyone can jump in there, biters too.
- Venting: the 21 tiles pass 2.1% a second, the hole rule.
- Saves: every existing shaft gets its stairs, stairwell and rails as now
  (its corners filled back in), and core drills turn to match.
- **The stairs are ordinary stairs**: they can be picked up and built
  elsewhere, and biters attack them (either end lost, the pair goes).
  Built from below (the build-from-below toggle), stairs lead up to three
  holes above: a way back up for a stranded player.
- **For the silo:** a core drill may stand in the shaft, and its
  pits are holes the silo counts (the plus's corners still need hole
  drills). For a story's section to appear its stairs have to go; the pit and landing markers under a section go by themselves.
  A stake put over a pit isn't locked by the pit's holes.
- **Lost drill:** the core drill can't be picked up. If biters destroy it,
  the core drill plans technology (floor 2, 2000 iron plates made) gives a
  recipe for a new one, for any floor. Platforms can push it on any floor
  (its loaders come along; its shaft breaks through wherever it stands
  then): out of the silo's way on floor 6, or to dig a shaft elsewhere.

### Scaffolding

- A tile, the only one that can go over a hole: placed only on hole
  tiles, mined to open the hole again. Cheap (steel and wood?). Players
  and buildings can stand on it; a platform can roll over it. The game
  doesn't let a tile be mined from under a building that couldn't stand
  on what's under it, so a building on scaffolding keeps its scaffolding.
- On a platform's path it sits under the mobile floor as the hidden tile,
  as any ground does.

### The manhole goes

- The manhole's unlock (halfway down the shaft to floor 4) unlocks the
  hole drill and scaffolding instead. A one-tile hole is enough to jump
  through.
- Saves: every manhole turns into four hole tiles where it stood, given
  the floor below is dug out there (it was, to be built), and the manhole
  item into scaffolding.
- Fall damage is new: the manhole's drop was free.

## The rocket (one segment per story)

A rocket is seven **segments**, one made on each story out of that
story's own inputs. Each story makes its segment at its own pace and
keeps one finished one waiting; a rocket goes up once every story has one,
which takes one from each. So every story has to be supplied, but a slow
one only holds up the launch, not the others.

- Each floor's section is a fixed-recipe machine making its segment, and
  keeps one waiting; the script carries one at a time up into the rocket
  silo. The surface story's last stage is the rocket silo itself (the base
  game's, so the launch and the win are vanilla's): its one rocket part is
  the rocket, taking the six floors' segments and the surface's own (the
  fairing's low density structure, put in there directly).
- **Rough cost:** a whole rocket about what the base game's is (50 parts:
  500 low density structure, 500 rocket fuel, 500 processing units), split
  over the stories by role, plus what each story's role adds. The numbers
  in `shared/silo.lua` are placeholders until playtested.

### Story roles (suggestions)

In the rocket's own order, nose at the top, engines at the bottom. Each
story's role (stage 6) and its segment's inputs should come from
somewhere else: ideally from a different floor, so the silo needs belts,
pipes and power running up and down the shaft.

| Story | Role | Segment takes (suggestion) | Why here |
|---|---|---|---|
| S | Launch doors, gantry, payload fairing | low density structure | open sky; the only story you can't stay on for long (radiation) |
| 1 | Guidance and avionics | processing units, copper cable | cool and dry, near the top |
| 2 | Upper stage | rocket fuel, low density structure | |
| 3 | Interstage and separation | explosives, steel | sulfur from floor 4 below |
| 4 | Main fuel tank | rocket fuel, or light oil piped in | the oil floor |
| 5 | Oxidizer tank, kept cold | bore coolant, piped in at two corners of the section | hot rock |
| 6 | Engines, thrust structure, flame trench | engine units, refined concrete (or floor 6's material) | the bottom, on the magma floor: the exhaust goes here |

### Launch

- **Exhaust:** the launch dumps 20 000 pollution on floor 6, at the shaft.
  The shaft vents it over all seven stories within a couple of minutes,
  even while its stories are being built (sections don't stop the holes
  venting), well past the 100 where it starts to hurt: be on the surface,
  or have the air handling to get it out.
- The first launch shows the win screen, as in vanilla: freeplay sets the
  victory screen up, and the game shows it on a launch from any rocket
  silo.

## The silo window

Open any section (or the finished rocket silo) on any story and the same
window shows all seven, one row each, top to bottom: the story's name and
where it's at:

- not reached yet;
- breaking through (holes out of 69; floor 6: its shaft dug out from above),
  or clearing the shaft (no scaffolding, nothing standing in it);
- a stage (walls, fit-out, segment) and its recipe's progress;
- once fitted out: its segment's progress and whether one is waiting; for
  the surface, the rocket's progress and whether it's ready to launch.

Built as a relative GUI attached to the section's machine window (and the
rocket silo's), so the base window still takes items and shows the story's
own inventory. Later: a button per row to see that story in remote view,
and what a stage is waiting for.

## How it's built (notes)

- **Outlines and warnings:** outlines drawn with `rendering` along the
  tiles' edges, per story; on a story dug out, a warning sprite on each
  building over the shaft and each placed tile in it, drawn afresh at each
  look (`runtime/silo.lua`'s `in_the_way`). Nothing is refused there. The
  magma check asks floor 6's generation (its seeded lookup) about the
  round 13.
- **Sections:** one entity per story per stage, replaced as each stage's
  recipe completes (watched like the core drill's progress, on an
  nth-tick handler). One picture for every stage and story (steel walls
  round the opening), another for floor 6's, from `tools/silo_gfx.py`.
- **Hole drill:** the core drill's hit, drop and fluid code
  (`runtime/shaft.lua`, `runtime/wear.lua`), with the shaft's `hits` / 25
  and its drops and fluid (`shared/layers.lua`); a 1x2 furnace with its bit
  offset to the front tile, and the bores' push hooks so it moves with
  platforms (and stops them while a tile is half broken, as a bore does).
- **Hole tile:** collides with buildings and tiles but not players, units
  or items on the ground. Falling: characters checked per player (a tick
  handler, like radiation's); units and item entities found on the stored
  hole tiles every second or so. Scaffolding: a tile placeable only on
  holes (the item's `tile_condition`). Mobile floor can't go over a hole
  (the hole tile collides with it), `mobile-platforms` refuses moving
  onto its `blocked_tiles`, and its builder inserter builds tiles.
- **Shafts:** `break_through` in `runtime/shaft.lua` lays the hole tiles and
  the stairs (with their rails); the shaft top's collision mask loses `player`.
- **Venting:** `runtime/pollution.lua`'s air-vent exchange, counting hole
  tiles per chunk (kept in storage as they're made and filled, not
  searched for).
- **State:** `storage.ttc.silos[force index]`: the stake and its position,
  each story's section and stage; progress is worked out from the tiles
  (and the holes registry, `storage.ttc.holes`) when asked.

## Open questions

- What the silo's roles want from floor 6.
- What each story's fit-out is beyond a recipe: the inter-floor logistics
  that make it a puzzle.
- All the numbers: stage recipes, segment costs, the exhaust.
- Does a launch's exhaust also heat up floor 6, or stir the magma (a later
  hazard)?
- The second goal after the first launch.
