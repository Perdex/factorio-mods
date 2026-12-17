# To the Core — TODO

Design goal (from the original brief): replace science-based progression with
digging. Start with almost nothing, dig down with core drills to new floors,
dig sideways with tunnel bores that need a constant supply of materials, and
open the tech tree as new depths are reached. Floors, drops and unlocks stay
easy to configure for balancing. `FLOORS.md` has the floor-by-floor plan.

Legend: `[x]` done, `[ ]` open, `[~]` partly done / needs revisiting.

---

## Next up

1. **Playtest from an empty start** against the pacing target (20–40 h in
   total, 5–10 h to floor 5, 1–2 h for speedrunners; see `FLOORS.md`): soft-locks, pacing of floors 1–5, stair feel, the rock walls, vein visibility, the core drill depth bar.
2. **Getting rid of rock** — grinders (3:2 per step, 3x slower per step: 1, 3, 9 s,
   from floor 2) and surface-only winnowers. Playtest whether it's hard
   enough, and whether dust should also be usable (e.g. as filler).
3. **Enemies from floor 4**, now that the military tier unlocks there.
4. **Floors 6+** for production, utility and space science, and a win
   condition.

## Known quirks

- [~] Dig recipes list every possible drop as an amount-0 product (so the
  furnace output slots accept them); the recipe tooltips show those. No way
  to hide a product; a bore's own tooltip now shows what it actually digs up
  a minute.
- [ ] Furnace input is one slot: a bore or core drill only takes another kind
  of head once the current kind is used up (shift-click does nothing). The
  base game's furnaces do the same; left as is.
- [x] The head being worn when a core drill moves down keeps its wear; heads
  of another kind wait for the slot.
- [x] Switching head type mid-dig no longer loses the old head's last wear.

## 1. Tunnel bore

- [x] Three tiers, named in game burner, electric and large tunnel bore:
  Mk1 (speed 1, burns fuel), Mk2 (speed 2, electric, loaders at its rear,
  unlocked by electric machinery: the first steam engine), Mk3 (speed 5,
  electric, bore coolant 100 a second while
  digging, unlocked with oil processing along with coolant from 100 water,
  20 petroleum gas and 2 dust; lubricant brings a recipe with 4 lubricant
  instead of the petroleum).
- [x] Heads hit three times as fast per tier (wooden 10 hits, clay 25, iron
  80, reinforced 500), so veins are long but feasible projects.
- [x] Mk1/Mk2 are 2x2, rotatable (a connectionless fluid box keeps a square
  furnace rotatable), 4-direction sprites with the cutter overlapping the wall
  ahead; placeable anywhere on open ground. Hits take turns over the tiles
  in front, skipping open ones, each tile needing the floor's hits per tile
  whatever the bore (progress kept per tile in `storage.ttc.wall_hits`): a
  half open face takes half the hits and drops, rock beside a vein averages,
  a Mk3 step takes and gives 1.5 times a 2-wide step, and each hit drops
  what its tile holds.
- [x] Mk3 is 3x3 with two cutters: supply loader, coolant inlet and output
  loader across its back.
- [x] Burner furnace: any drill head goes in, like ammo in a turret, and picks
  its dig recipe. Heads wear out like repair packs; the crafting bar is the
  head's wear. Dig recipes are always enabled; crafting heads unlocks.
- [x] Wall hardness per floor (`hits_per_tile`); each hit rolls the floor's
  drops (`runtime/wear.lua`), with rock-chip particles. Output-full pauses.
- [x] Bores only dig; with nothing left in front they wait, burning no heads.
- [x] Pushers (`runtime/pusher.lua`): 1x1 assembling machines with a fixed
  "push" recipe (burner 5 s, electric 1 s), moving itself with any building
  in front of it, or a whole mobile floor platform (`runtime/platform.lua`),
  all or nothing. Things teleport, keeping their state; belts and their kin
  are cloned. Enable condition; one-tick pulse on a real push.
- [x] Mobile floor (real tile, 4 bricks + 2 iron plates, floor 2).
- [x] Builder inserter (`runtime/builder.lua`): a filtered inserter dropping
  into a hidden chest on the tile in front, which the script builds from;
  rotation and side settings. Buildings only.
- [x] Wires survive pushes and reloads however far they stretch; belts, being
  cloned, get theirs put back. Poles a builder inserter builds take on the
  red and green wires of the nearest pole they connect to.
- [x] Hidden lane bore (`ttc-lane-bore`, no recipe): the old Mk2, which moves
  itself and lays belt lanes, kept for possible reuse. Its belt stock has no
  panel: belts only reach it along its supply lane.
- [x] Circuit: bores output hits remaining and "cannot move"; furnace's own
  settings give contents, ingredients and fuel; Mk2/Mk3 loaders can be off.
- [x] Mine walls and mine veins, set in the wall panel: a bore digs only the
  ticked kinds of tile in front of it and stops before the rest.
- [x] Rotator (`runtime/rotator.lua`, `platform.turn`): turns a platform a
  quarter turn about itself, from buttons or arrow signals, once a second
  at most; belts are relaid turned with their items per lane. Builder
  inserters' rotation turns with it, and is kept in tags relative to the
  inserter's facing, so it turns with a turned blueprint (a mirrored
  blueprint doesn't mirror it).
- [x] Mobile floor, pushers, the rotator and builder inserters are their own
  mod, Mobile Platforms (`../../mobile-platforms`), which works in vanilla
  and which this mod depends on. This mod tells it about its own entities
  through its mod-data (`prototypes/platforms.lua`) and answers its move
  hooks for the bores' loaders (`runtime/init.lua`). The buildings keep
  their ttc- names; old saves hand them over (settings reset).
- [ ] Corner bore, for platforms moving in several directions.
- [ ] Move the remaining sprites onto `tools/render3d.py` (core drill,
  winnower, loader, transfer ends, manhole, shafts), so all share its camera
  and sun. Grinder, pushers and tunnel bores are done.
- [ ] Electric grinder graphics of its own (now the grinder's, tinted blue).
- [ ] Not yet tried in a live game: panels, carrying the player, a builder
  on a moving platform, the look of the pusher and tile, panels on ghosts,
  settings in blueprints made by hand and copy-paste.
- [x] Panel settings of builders, pushers and bores also on ghosts, in
  blueprints and copy-paste (`runtime/entity_settings.lua`); a bore's loaders
  keep which way they're turned through pushes, turns and blueprints.
- [x] A pushed bore's loaders go back on only once everything has moved, so
  never under a building that moved in; another bore's loaders block a push.
- [x] Wall bar panel beside the bore's window (like the core drill's depth
  bar), with the vein's icon when digging one. Each push (and turning)
  starts the hit count over.
- [ ] Meeting another tunnel or the map edge.
- [x] Mk2/Mk3 run on electricity (power connectors bring it down).
- [x] Underground ends' ghosts are refused where the floor below is blocked,
  else show their other end below as a planned ghost (a copy of the bottom
  end placed only by a hidden item); building the top end replaces it.
- [ ] Check in a live game whether robots raise "missing materials" alerts
  for the planned bottom ends' ghosts.
- [x] A bore with no drill head left blinks a drill head over it, like the
  out-of-fuel icon (`show_no_head` in `runtime/bore.lua`).
- [x] Soft heads on hard rock: wooden from floor 2, clay from floor 3 hit and
  last 75% less (`weak_from` in `shared/bore.lua`), bores and core drill.
- [ ] Hit and break-through sounds; dust.
- [ ] Map visibility of tunnels (chart dug tiles).

## 2. Floors

- [x] Floors 1–3 in `shared/layers.lua`: clay with lots of loose stone (10
  hits/tile), stone with a little iron (40), copper, coal and more iron (160,
  rough). Surfaces `ttc-floor-N`.
- [x] Rock walls of their own: one picture per rock tile touching open
  ground, picked from 46 shapes by its 8 neighbours (4 variants each), lit
  like `tools/render3d.py`'s sprites; rendered by `tools/wall_gfx.py`. Old
  saves rebuild their walls once.
- [x] Floors 4 (sulfur, oil pockets) and 5 (hot rock: Mk3 only, uranium).
- [ ] Floors 6+ for the second half of the game.
- [x] Ore veins in the rock (`veins` per floor, `runtime/veins.lua`): placed
  from the map seed, shown by base ore sprites on exposed rock, 40x harder,
  rich in their resource, with an icon on every third exposed tile. Floor 1 stone and clay; floor 2 stone, iron and coal; floor 3
  copper, coal and iron. "Ore veins" setting; remote `set_veins`/`vein_at`.
- [x] Walls give metal-rich rock instead of stone and plain ore: iron-rich
  from floor 2, copper-rich from floor 3 (same rate as iron there). Sorted
  by hand (2 s: 20% ore, else stone) or ground (one gravel, 80%
  granules); granules smelt 4:1 to plates. Plain ore only in veins. The
  first iron-rich rock is the iron discovery, the first copper-rich rock
  unlocks steam power. The shaft from floor 1 to floor 2 brings some up
  (20%, the rest stone); hand sorting unlocks on floor 2 (copper on 3).
  Icons from `tools/ore_gfx.py`.
- [x] Floor 2 has no copper and so no electricity: the first assembling
  machine burns fuel (bricks instead of circuits); pipes and the offshore
  pump come with floor 2, steam power with copper, the splitter and
  long-handed inserter with electronics (`prototypes/power.lua`).
- [x] Floor 2 (40 hits a tile, soft enough to go looking for its coal
  veins; no iron veins): 20 iron-rich rock a step, ground to ~4 iron
  plates, the cost of the iron heads a
  step would take: clay heads from floor 1 dig floor 2; steel heads (steel,
  sticks, circuits; once iron heads) come with electronics on floor 3, reinforced with floor 4, hardened with
  floor 5, carbide with floor 6. Deeper shafts bring up both floors' wall
  materials, but nothing the floor above lacks; uranium only in veins.
- [x] The core drill hits 20 times as fast as a Mk1, making it the main sink
  for heads, which last their stated hits: shafts take 80 clay heads to
  floor 2, 2 000 to floor 3, 1 250 steel heads to floor 4, 1 667 reinforced
  to floor 5. The first shaft is 100 hits (10 wooden heads).
- [ ] Pacing of the head-per-floor ladder: shafts now take ~40-55 min each
  (clay heads to floor 3, iron to floor 4, reinforced to floor 5); floor 3's
  walls (160 a tile) are four times floor 2's.
- [x] Plain rock halved (hits and so drops a tile); veins kept as hard, so
  they are 40x the rock around them (clay 20x).
- [x] Vein frequency and size tuned (FLOORS.md, Walls and ore veins): on
  average no more than ~4 h of one bore's tunnelling to find any vein, ~100
  tiles for floor 1's clay (~190 for floor 2's coal, rare, with a radar for it in the ship); key veins at least a
  starter patch (floor 3 iron and copper ~157k ore; floor 2 coal only
  ~37k, as little coal is needed there before power grows).
- [ ] Rare finds (geodes, artifacts).
- [x] Heat on floor 5: bores without coolant stop.
- [ ] More hazards: gas, flooding, collapses.
- [ ] Power and pollution underground: how does electricity get down?
- [ ] Wall polish: shadows on the floor, per-floor tint.
- [ ] Per-floor ambience: lighting, tunnel tile, wall tint.

## 3. Core drill, shafts and travel

- [x] 5x5 burner furnace taking any drill head (crafting speed 20). Shafts are
  `hits` deep with per-hit drops: 100 to floor 1 (sand, clay), 2 000 to
  floor 2 (both dug by hand-fed drills), then 30 000 to floor 3, 100 000 to
  floor 4 and 500 000 to floor 5 (~15–20 min of digging each), leaving
  2 000–5 000 stone: getting rid of it is the real limit. There is one core
  drill, from the crashed ship: it can't be mined once placed and has no
  recipe (for now). Each break-through message hints at the ground below.
- [x] The burner inserter is a mechanical inserter (no fuel), so floor 2
  can be automated; 15% slower than the base game's, and the electric
  inserter 20% faster (`prototypes/inserters.lua`).
- [x] Break-through clears the site (buildings are mined and dropped on the
  ground with their contents), leaves a 7x7 pit with stairs along two rims,
  and opens a landing below: the drill's spot plus, on the two stair sides
  only, the stairs and two rows beyond (room for a bore), as wide as the
  drill. Each side is reached by its own stairs. Walking past the middle of
  the stairs switches floors, landing mid-stairs. The drill moves down with
  everything in it and digs on. Stair rims alternate by depth.
- [x] Nothing can be built on the stairs: invisible blockers stop buildings,
  belts and vehicles but not players. Pit stairs on a floor are cut one tile
  longer at each end so they join the ground around them.
- [x] Shaft links per direction (`storage.ttc.shafts`), rebuilt from the
  pits for older saves. Stair travel covered by the engine test.
- [x] Underground belts replaced by down and up ends (linked belts keep
  lanes), pipes-to-ground by one floor pipe that evens fluid out both ways
  (1200/s), with the other end created directly below.
  Power connector (electric energy distribution 1, 10 steel plates: a hidden
  copper wire across the floors joins twin poles into one network).
- [x] Manhole (2x2, halfway down the shaft to floor 4, with a chat line):
  step in to land on the floor below; chains through holes below it.
- [ ] Test the manhole fall and the halfway unlock (the headless test has
  no player and doesn't reach floor 3).
- [ ] Belt end art: the belt ends use the base game's underground belt sprites (the floor pipe has its own).
- [ ] Power connector graphics (reuses the medium electric pole).
- [x] Depth bar panel beside the core drill's window.
- [x] The bores and core drill use the mod's own hidden loader (base 1x1
  loader with a plate over only the machine's half of the tile, so the belt
  end shows, drawn as a low box with a front face; art from
  `tools/loader_gfx.py`). The game picks an output loader's frame by the
  opposite of its facing, which the art allows for.
- [x] A yellow output loader on each side of the core drill without stairs,
  appearing once its spot is dug out (like a bore's); what's on them moves
  down with the drill. Only with "Use loaders" ticked in its panel (off by
  default; older saves' drills with loaders keep them).
- [x] Shaft drops retuned per second: ~120 clay and ~45 sand to floor 1; 2 stone and
  0.2 iron-rich rock a second to floor 2; 8 stone a second to floor 3;
  hardened stone (stack 1, not sortable) at 5 and 15 a second to floors 4
  and 5. Stone stacks to 20.
- [ ] Grinding hardened stone (10 s to one gravel) is a stand-in: it should
  also take resources.
- [ ] Shaft drops and depths for floors 3+ need real designs.
- [ ] Landing spot blocked by player builds: currently waits; clear/relocate?
- [ ] Travel UX: hint on the stairs, maybe a hotkey.
- [ ] Shaft art: depth in the pit, light on the landing, break-through effect.
- [ ] Vehicles/trains between floors (later).

## 4. Progression and tech tree

- [x] No science or labs. Red/green technologies unlock by floor arrivals and
  crafting/building triggers (`shared/progression.lua`); floor arrivals and
  discoveries (iron, copper) use scripted triggers.
- [x] Automation unlocks with the first 30 smelted iron plates, logistics
  with 10 belts crafted.
- [x] Military and blue tiers mapped (floor 4–5 arrivals, crafting and fluid
  milestones); the first military technologies from floor 4. Uranium
  processing with the first uranium dug up; landfill on floor 9 (out of
  reach for now). All research speed upgrades and uranium mining removed.
- [x] Prerequisites kept when the science packs went: floors are the trunk of
  the tree, and nothing shows before it can be worked on
  (`tests/check_unlocks.py` checks that).
- [ ] Enemies from floor 4 on, to go with the military tier: underground
  creatures, and whether the surface gets any.
- [ ] Production/utility/space tiers (floors 6+), win condition.
- [ ] Freeplay intro / tips explaining the loop.

## 5. Start and items

- [x] No ore on the surface. Crash site: core drill, 5 wooden drill heads
  and floor 1 and 2 resource radars in the ship, 2 coal in the wreckage, a pistol and 10 rounds in the pockets.
- [x] Resource radars (`runtime/radar.lua`): one-use capsules that reveal
  the nearest vein not yet found on their own floor and give its direction;
  one per floor, made of that floor's materials (floor 1's in the ship).
  Icons are the base radar's, tinted, with the floor's number: need their own.
- [x] Drill heads: wooden (wood, stone), unfired clay (shaped; one hit),
  clay (shaped, then fired; both unlock with the first Mk1 bore crafted, so
  the first shaft's clay can't go to heads and leave too little for its
  bricks), iron (floor 2), reinforced (floor 4).
- [x] Sand → glass (pipes, lamps); clay → clay bricks (4:1; the base stone
  brick, renamed; boilers, steam engines, bore Mk1).
- [x] Rock disposal from floor 2: grinder (burner, 2x2, 3:2 per step) and
  winnower (3x3, wind-powered, surface only), `prototypes/grinding.lua`, art
  from `tools/grinding_gfx.py`. The electric mining drill is removed: ore comes from digging.
- [x] Electric grinder (twice as fast) and assembling machine 2 in electric
  machinery, from the first steam engine; automation 2 is out of the tree.
- [x] Hardened (floor 5) and carbide (floor 6) drill heads; Mk3 bores use
  bore coolant (water, petroleum gas or lubricant, dust).
- [ ] Balance pass on dig times, fuel, heads and drops per floor.
  Fuel: no coal in plain rock; floor 1 gives biomass worth 124% of its
  digging (bore, pusher, firing), floor 2 nothing (FLOORS.md, Fuel); coal
  comes from coal veins. Floors 3-5 and the core drill's shafts not yet
  balanced.

## 6. Polish

- [ ] Technology icons; dig recipe icons per head and machine.
- [ ] Locale review, factoriopedia entries, map colours.
- [x] Mod portal thumbnail and description.

## 7. Tooling and testing

- [x] Headless engine test (`v1/tests/run.sh`, 256 checks): tunnels and walls,
  bore placement, digging, belts, wires, core drill shafts to floor 2, stairs,
  transfers, crash site, technologies.
- [x] `deploy_local.sh` links `src` into the mods folder; `package.sh`
  builds the mod portal zip.
- [x] Static checks (`v1/tests/static.sh`), on a prototype dump: every
  visible name, description and runtime message key exists, following the
  game's fallbacks (keys the base game alone misses are ignored); and no
  recipe unlocks on a floor before its ingredients can be had there
  (`check_unlocks.py`, simulating progression floor by floor).
- [x] Tests for a bore with its output full, a bore fed by belt, and a second force digging.
- [ ] Lua language server annotations (`.luarc.json`).
