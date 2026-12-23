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
   whole silo, until the first slab is broken; from then on the stake
   can't be removed.
2. **Clear.** Dig the 13x13 out on floors 1–7 with tunnel bores. As soon
   as a floor's 13x13 is all open, its **section** appears in the 9x9 (an
   assembling machine with a fixed recipe, like every stage after it). On
   the surface the section appears with the stake.
3. **Break the slab** (S–6; floor 7 keeps its floor). The section digs out
   the rock between its story and the one below, the way the core drill
   digs a shaft: drill heads in, hits per tile set by the floor below's
   hardness, the rock out through loaders on the section's sides into the
   apron. It can start only once the floor below is cleared (so there's
   something to break into). The slab goes tile by tile: every tile broken
   opens the hole a bit more (see "The hole" below).
4. **Walls.** Line the shaft: a recipe per floor, its material by depth
   (concrete near the top; refractory or steel-lined on hot floor 5 and
   below). Once a story's walls stand, nobody can walk into its hole.
5. **Fit out.** Each story's own machinery (roles below). When this is done
   the story starts making its **rocket segment**.
6. **Ready.** With all eight stories fitted out, the surface section turns
   into the real rocket silo (the base game's entity, kept because it does
   the launch).

## The hole

From the first tile of a slab broken until that story's walls are up:

- **Falling.** A character walking onto broken slab falls through, on
  through every broken slab below, and lands on the first floor whose slab
  is still whole (or floor 7). 40 physical damage a floor fallen (armor
  resists as usual): from the surface to floor 7 is 280, more than a
  character's 250 health. The manhole's fall (`runtime/manhole.lua`) does
  the landing; it takes no damage there.
- **Venting.** Every broken slab tile passes **0.2%** a second of its
  chunk's pollution to the same chunk on the story below and back, like an
  air vent (0.8%) or the stairs (1.6%) do (`runtime/pollution.lua`). A
  whole slab (81 tiles) is 16.2% a second: all eight stories even out
  within a minute or so, and the surface at the top absorbs it. Worked
  tile by tile, so a shaft across a chunk border just splits between the
  chunks. It keeps venting once the walls are up and after the silo is
  finished: the shaft is the base's biggest chimney.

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
- **Slab breaking:** the core drill's hit and drop code (`runtime/shaft.lua`,
  `runtime/wear.lua`), with the floor below's hits per tile and a slab
  drop table (hardened stone, mostly).
- **Opening the hole:** broken slab tiles become a "shaft" tile on the
  story above (fall, vent) and stay ordinary dug ground below.
- **State:** `storage.ttc.silo`: stake position, each story's stage and
  progress, the slab tiles broken, the segments waiting.

## Open questions

- Floors 6 and 7: what they give, and what the silo's roles want from them.
- All the numbers: stage recipes, slab hardness, segment costs, the
  deluge, the exhaust.
- Order: may stories go ahead of each other freely (as above), or does
  breaking a slab need the story above walled first, so nobody gets caught
  in a slab opening above them?
- Does a launched rocket's exhaust also heat up floor 7 (a later hazard)?
- The second goal after the first launch.
