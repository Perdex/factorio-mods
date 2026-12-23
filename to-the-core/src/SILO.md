# The rocket silo: an eight-story construction

Status: **plan**, nothing implemented. The first launch is the win. A
second goal after it (something the rocket brings back for the way down
to the core?) may come later; nothing here should block one.

The silo is the first big late-game milestone: one building through eight
stories, from the surface down to floor 7. It needs floors 6 and 7 first
(FLOORS.md); their contents are still open, and the suggestions below say
what the silo would like them to have.

Not built on the Rocket-Silo Construction mod: it does one surface only,
targets Factorio 2.0 (this mod is 2.1), and brings its own recipes,
technologies and compatibility swaps. Its idea is borrowed: each stage is a
machine with one fixed recipe, and finishing that recipe replaces it with
the next stage.

## Footprint

- **Shaft:** 9x9, the same spot on every story. The building only ever
  takes these 9x9 tiles.
- **Apron:** a 2-tile ring around it, 13x13 in all. It must be **dug out**
  on every floor before that floor's slab can be broken, but stays
  **buildable**: it's where the inserters, loaders, pipes and poles that
  feed the section go. The outline shows it as "dig this", not as
  "keep clear".
- On the surface the 9x9 just has to be land (no water) and free of
  buildings; the surface isn't dug, and its apron is ordinary ground.

## Stages

Each story goes through its stages by itself, as far as the rules below
allow. Floors are numbered from the surface (S) down to 7.

1. **Survey.** A *silo survey stake* (cheap, 1x1, allowed on the
   radioactive surface: `shared/radiation.lua`) placed on the surface marks
   the shaft. Every floor gets the 13x13 outline drawn and the 9x9
   **reserved**: no other building can be placed there (refused and given
   back, as the surface refuses buildings, rather than by collision), except
   what digs it out: tunnel bores, pushers, rotators and mobile floor, with
   whatever a platform carries through. Placing a stake checks nothing
   below: it's a plan. One silo at a time. Mining the stake cancels the
   whole silo, until the first slab tile is broken; from then on the stake
   can't be removed. The reservation lets in what the slab needs too: slab
   drills and scaffolding.
2. **Clear.** Dig the 13x13 out on floors 1–7 with tunnel bores.
3. **Break the slabs** (S–6; floor 7 keeps its floor) with **slab drills**,
   one tile at a time, on the player's own platforms (see "Holes, slab
   drills and scaffolding" below). Nothing about this is special to the
   silo: it's 81 holes side by side, on seven stories.
4. **The section appears** on a story once its whole 9x9 is open: every
   slab tile broken and no scaffolding left over it (pulling the
   scaffolding out is the last step), nothing standing there. Floor 7's
   appears once its 13x13 is dug out; the surface's once its slab is
   broken. A section is an assembling machine with a fixed recipe, like
   every stage after it, and stands over the hole (holes don't block it).
5. **Walls.** Line the shaft: a recipe per floor, its material by depth
   (concrete near the top; refractory or steel-lined on hot floor 5 and
   below). Once a story's walls stand, nobody can walk into its hole.
6. **Fit out.** Each story's own machinery (roles below). When this is done
   the story starts making its **rocket segment**.
7. **Ready.** With all eight stories fitted out, the surface section turns
   into the real rocket silo (the base game's entity, kept because it does
   the launch).

## Holes, slab drills and scaffolding

Holes are a general mechanic, anywhere, not just for the silo; they
**replace the manhole**.

### The slab drill

- A small drill that breaks through the floor under **one tile**: the
  tile under the front of its body (its bit). The building is **1x2**,
  turnable (the bit always at the front), electric; it takes drill heads
  like the core drill (a furnace, one dig recipe per head) and, for the
  deep slabs, the same fluid the shaft from that floor took, through a
  pipe connection at its back. Its drops come out of its output slots, to
  inserters at its sides or back.
- It works only where the ground under its bit is solid floor and the
  floor below is dug out there (as the manhole needs now), on any story
  with a floor below: the surface (it joins the surface's allowed
  buildings) down to floor 6, as long as floor 7 is the bottom.
- **What a tile takes and gives:** a twenty-fifth of the shaft dug from
  that floor (the core drill's shaft is 5x5): its hits, its fluid and its
  drops, per tile. The head rules are the core drill's: weak heads are
  weak by the floor the drill stands on.
- **Speed:** 5 times a burner bore's hits with the same head (the large
  bore's pace), so a platform of 9 does a slab in about the time the core
  drill took for that floor's shaft, times 1.5.
- When the tile breaks, the drill lays **scaffolding** into the hole (one
  from its input, a slot of its own; without one it waits, "needs
  scaffolding"), so a platform can go on over it. The scaffolding is a
  tile hidden under the platform's mobile floor (LuaSurface.set_hidden_tile)
  until the platform moves on. A circuit enable condition, as pushers
  have, to switch single drills off.

| Slab | A tile: hits | The silo's 81 tiles | Fluid in all | With |
|---|---|---|---|---|
| S → 1 | 4 | 324 | none | wooden heads |
| 1 → 2 | 80 | 6 480 | none | clay heads |
| 2 → 3 | 1 200 | 97 200 | 19 440 water | clay heads |
| 3 → 4 | 4 000 | 324 000 | 162 000 drilling mud | steel heads |
| 4 → 5 | 20 000 | 1 620 000 | 324 000 coolant | reinforced heads (5 400 of them) |
| 5 → 6, 6 → 7 | from floors 6 and 7's shafts | | | |

A platform of 9 drills hits 45 times as fast as one burner bore with the
same heads: 3 → 4 in ~40 min with steel heads (the shaft took 28),
4 → 5 in ~67 min with reinforced (46).

### Doing the whole 9x9

- **The bit is at the front of the drill**, so a drill on a platform
  moving forward breaks the row it's arriving at, and then rolls on over
  its own scaffolding. Starting with the bit on the last row of the 9x9,
  the drill's back and the pushers behind it stand in the 2-tile apron;
  ending on the first row, they stand on scaffolding. The 2-tile apron is
  just enough for that. Bigger platforms dig more apron.
- **Across the width:** drills side by side cover one column each, but
  with their inputs and outputs at their sides they want gaps. Drills at
  every third column (3 of them, a belt and inserters between each) cover
  the 9x9 in 3 passes, the platform shifted one column sideways between
  passes by a second pusher facing sideways (on circuits) or turned with a
  rotator. The drill's enable condition keeps a stray drill from holing
  the apron on a pass.
- Platforms can roll over **scaffolding**, never over a **bare hole**. So
  from one floor's view, a slab done means a 9x9 of scaffolding, and
  pulling it up (by hand or with robots' deconstruction planner) opens the
  shaft.

### Holes

- **The hole tile:** walkable (that's how one falls in), not buildable: no
  building, no other tile goes over it, except scaffolding, and the
  silo's sections. Mobile floor can't be laid over one by hand; a platform
  can't move onto one (`mobile-platforms` needs a list of tiles a platform
  refuses, in its mod data, read by `platform.can_move`).
- **Falling.** A character stepping onto a bare hole falls through, on
  through every hole directly below, and lands on the first floor with
  solid ground (or scaffolding) under that spot. **40 physical damage a
  floor fallen** (armor resists as usual): a one-floor drop is 40, the
  surface to floor 7 is 280, more than a character's 250 health. The
  manhole's landing (`runtime/manhole.lua`) is reused.
- **Venting.** Every hole tile, bare or under scaffolding (it's a grating),
  passes **0.2%** a second of its chunk's pollution to the same chunk below
  and back, worked tile by tile (a hole across a chunk border just splits).
  That's the air vent's rate per tile (0.8% for its 2x2). The silo's 81
  tiles are 16.2% a second: all eight stories even out within a minute or
  so, and the surface at the top absorbs it. It keeps venting once the
  walls are up and after the silo is finished: the shaft is the base's
  biggest chimney. Capped at some share a chunk (50%?) for huge fields of
  holes.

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
  slab drill and scaffolding instead. A one-tile hole is enough to jump
  through.
- Saves: every manhole turns into four hole tiles where it stood, given
  the floor below is dug out there (it was, to be built), and the manhole
  item into slab drills or scaffolding.
- Fall damage is new: the manhole's drop was free.

## The rocket (one segment per story)

A rocket is eight **segments**, one made on each story out of that story's
own inputs. Each story makes its segment at its own pace and keeps one
finished one waiting; a rocket goes up once every story has one, which
takes one from each. So every story has to be supplied, but a slow one
only holds up the launch, not the others.

- Each section is a fixed-recipe machine making its segment; the surface
  silo's rocket-part recipe takes the eight segments, moved into it by
  script once all eight are ready.
- **Rough cost:** a whole rocket about what the base game's is (50 parts:
  500 low density structure, 500 rocket fuel, 500 processing units), split
  over the stories by role, plus what each story's role adds. Numbers
  once floors 6 and 7 exist.

### Story roles (suggestions)

In the rocket's own order, nose at the top, engines at the bottom. Each
story's role (stage 5) and its segment's inputs should come from
somewhere else: ideally from a different floor, so the silo needs belts,
pipes and power running up and down the shaft.

| Story | Role | Segment takes (suggestion) | Why here |
|---|---|---|---|
| S | Launch doors, gantry, payload fairing | low density structure | open sky; the only story you can't stay on for long (radiation) |
| 1 | Guidance and avionics | processing units, copper cable | cool and dry, near the top |
| 2 | Upper stage | rocket fuel, low density structure | |
| 3 | Interstage and separation | explosives, steel | sulfur from floor 4 below |
| 4 | Main fuel tank | rocket fuel, or light oil piped in | the oil floor |
| 5 | Oxidizer tank, kept cold | bore coolant, all the time | hot rock: without coolant the tank boils off and the segment spoils |
| 6 | Thrust structure | refined concrete, steel (or floor 6's material) | |
| 7 | Engines and the flame trench | engine units, plus the deluge water at launch | the bottom: the exhaust goes here |

### Launch

- **Deluge:** the flame trench on floor 7 needs a large tank of water
  piped in (from the surface lakes, seven floors of floor pipe) before a
  launch can start, and uses it all up.
- **Exhaust:** the launch dumps a huge amount of pollution into floor 7's
  shaft chunks (some on every story as it climbs). The shaft vents it over
  all eight stories within the minute, well past the 100 where it starts
  to hurt: be on the surface, or have the air handling to get it out.
  Amount to be set (a first guess: ~100 000, ~12 000 a story once evened
  out).
- The first launch shows the win screen. Check what 2.1's freeplay already
  does on a launch, and set the win info ourselves if it doesn't.

## The silo window

Click any section (or the stake, or the finished silo) on any story and the
same window shows all eight, one row each, top to bottom:

- the story's name and its stage (survey, clear, slab, walls, fit-out,
  ready);
- that stage's progress (tiles dug out of 169, slab tiles broken out of
  81, the stage recipe's progress bar), and what it's waiting for
  ("needs floor 4 cleared", "no drill heads", "no coolant");
- once fitted out: its segment's progress and whether one is waiting.

A row's button shows that story in remote view. Built as a relative GUI
attached to the section's machine window (the base game's recipe and
inputs window stays as it is), so the base window still takes items and
shows the story's own inventory.

## How it's built (notes)

- **Reservation:** a script check like the surface's
  (`runtime/radiation.lua`) refusing builds in the 9x9 of every floor, with
  bores and platform pieces allowed; outlines drawn with `rendering`, per
  floor. A builder inserter or a pushed platform doesn't raise build
  events, so the refusal has to cover only what players and robots build.
  The base game's "can't build" preview (`runtime/build_preview.lua`)
  could shade the reserved tiles too.
- **Sections:** one entity per story per stage, replaced as each stage's
  recipe completes (watched like the core drill's progress, on an
  nth-tick handler). Graphics per stage, for the 9x9.
- **Slab drill:** the core drill's hit, drop and fluid code
  (`runtime/shaft.lua`, `runtime/wear.lua`), with the shaft's `hits` / 25
  and its drops and fluid (`shared/layers.lua`); a 1x2 furnace with its bit
  offset to the front tile, and the bores' push hooks so it moves with
  platforms (and stops them while a tile is half broken, as a bore does).
- **Hole tile:** collides with buildings and tiles but not players; the
  fall checks characters on hole tiles (a tick handler on players only,
  like radiation's). Scaffolding: a tile placeable only on holes
  (`on_built_tile` refusal, given back otherwise). Mobile floor gets
  refused there the same way, and `mobile-platforms` learns tiles to
  refuse moving onto.
- **Venting:** `runtime/pollution.lua`'s air-vent exchange, counting hole
  tiles per chunk (kept in storage as they're made and filled, not
  searched for).
- **State:** `storage.ttc.silo`: stake position, each story's stage and
  progress, the slab tiles broken, the segments waiting.

## Open questions

- Floors 6 and 7 (another agent's first version): what they give, and
  what the silo's roles want from them; their shafts set the 5 → 6 and
  6 → 7 slabs.
- Holes on the surface: do they let the radiation down onto the tile
  below? (The air vent blocks it.)
- Does the air vent stay (cheap, early, the same rate per tile) or go
  with the manhole?
- Biters falling through holes, and items dropped on one.
- All the numbers: stage recipes, slab hardness, segment costs, the
  deluge, the exhaust.
- Order: may stories go ahead of each other freely (as above), or does
  breaking a slab need the story above walled first, so nobody gets caught
  in a slab opening above them?
- Does a launched rocket's exhaust also heat up floor 7 (a later hazard)?
- The second goal after the first launch.
