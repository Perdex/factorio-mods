# To the Core — TODO

Design goal (from the original brief): replace science-based progression with
digging. Start with almost nothing, dig down with core drills to new floors,
dig sideways with tunnel bores that need a constant supply of materials, and
open the tech tree as new depths are reached. Floors, drops and unlocks stay
easy to configure for balancing. `FLOORS.md` has the floor-by-floor plan, `SILO.md` the rocket silo,
`changelog.txt` what's been done.

Legend: `[ ]` open, `[~]` partly done / needs revisiting.

---

## Next up

1. **The first copper should feel like an achievement.** Playtested: it
   still doesn't, even with floor 3's walls giving a third of the copper.
2. **Wall mining as the core loop**: big self-sustaining drilling platforms
   should be central. Idea: veins supply the equipment (iron, copper for
   bores, heads, belts), walls supply the descent: a wall-only material
   (e.g. limestone made into shaft lining) that the core drill consumes as
   it digs the next shaft, so going down takes thousands of tiles dug.
   Floor 4 is now the excavation floor (no veins at all); the shaft
   material is still an idea. Needs balance numbers first.
3. **Biter eggs**: in floor 3's walls, five times as many in floor 4's,
   with medium ones there too; they hatch after 3 minutes. Playtest how
   they feel and how many; anything on the surface? (Space Age's own eggs,
   whose hatchlings follow evolution, would need Space Age itself, and
   switching off nearly all of it: planets, its tech tree, quality. Not
   worth it for now.) Floor 4's oil (oily rock, oil separator) and sulfur
   from the walls only need balancing against sulfur, advanced circuits and
   the reinforced heads.
4. **Floor 6** playtesting: caverns (how many nests, how often found,
   floor 5's evolution 0.55 and floor 6's 0.85), magma taps (20 MW each,
   free: too much?), gas fissures (~30 petroleum gas a second each), the
   shaft to floor 6 (2 million hits, 50 000 lubricant). The magma's look
   (our own textures through the engine's lava shader) needs seeing in game.

## Known quirks

- [~] Dig recipes list every possible drop as an amount-0 product (so the
  furnace output slots accept them), and the recipe tooltips show those.
  There's no way to hide a product; a bore's own tooltip shows what it
  actually digs up a minute.
- [ ] Furnace input is one slot: a bore or core drill only takes another kind
  of head once the current kind is used up (shift-click does nothing). The
  base game's furnaces do the same; left as is.
- [ ] A mirrored blueprint doesn't mirror builder inserters' rotation (a
  turned one does).

## 1. Tunnel bores and platforms

- [ ] Corner bore, for platforms moving in several directions.
- [ ] Blasting charges (once floor 4 has sulfur): a consumable that clears a
  vein tile at once, a step up from crushing veins.
- [ ] A bore reaching the edge of the generated map: untested.
- [ ] Check in a live game whether robots raise "missing materials" alerts
  for the planned other ends' ghosts of through-floor pieces.
- [ ] Hit and break-through sounds (bores now use the burner drill's working
  sound); dust.
- [ ] Map visibility of tunnels (chart dug tiles).

## 2. Floors

- [ ] Floor 7 and below (floor 6 is the silo's bottom for now), and the core.
- [ ] A warning before a bore breaks into a cavern (beyond its darker rock),
  and loot in them?
- [ ] Rare finds (geodes, artifacts).
- [ ] Magma: does it need to heat what's near it, or hurt? Lights over it are
  drawn once, when it floods.
- [ ] More hazards: flooding (breaking into water underground, pumping it out,
  landfill to seal it), collapses. Floor 6's gas fissures are the start of
  gas.
- [ ] Pollution underground: where does it go, does it matter?
- [ ] Wall polish: shadows on the floor, a tint per floor.
- [ ] Per-floor ambience: lighting (floors are always dark), wall tint.

## 3. Core drill, shafts and travel

- [ ] Pacing of the shafts: ~40–55 min each from floor 3 down (clay heads to
  floor 3, steel to floor 4, reinforced to floor 5); floor 3's walls are four
  times floor 2's. Shaft drops and depths for floors 3+ need real designs.
- [ ] Grinding hardened stone (5 s to one gravel) is a stand-in: it should
  also take resources.
- [ ] Landing blocked by the player's builds: the drill waits ("landing
  blocked"); clear or relocate instead?
- [ ] Consider letting the surface's radiation down through holes (the
  air vent blocks it).
- [ ] Test the fall through a hole and the halfway unlock in a run (the headless
  test has no player and doesn't reach floor 3).
- [ ] Belt end art: the belt ends use the base game's underground belt
  sprites.
- [ ] Shaft art: light on the landing, a break-through effect.
- [ ] Travel UX: a hint on the stairs, maybe a hotkey.
- [ ] Vehicles and trains between floors (later).

## 4. Progression and tech tree

- [~] The rocket silo as a seven-story construction, surface to floor 6,
  fed on every floor to build a rocket; the first launch wins (`SILO.md`).
  Playable; the costs are placeholders, the stories' fit-outs only
  recipes, and a full launch and the art not yet seen in a game. Each stage
  has its technology (lining, then the rocket's parts side by side).
- [ ] Silo: hot floors' walls (5 and 6) as their own technology, the walls
  taking coolant while they set: the silo's first pipe down the shaft?

- [ ] The space science pack's endless levels (mining productivity 4,
  damage 7, robot speed 6...) are out of the game: back with rocket
  launches?
- [ ] Freeplay intro / tips explaining the loop (tips and tricks entries).

## 5. Items and balance

- [ ] Balance pass on dig times, fuel, heads and drops per floor. Floors 1–2
  are tuned (FLOORS.md, Fuel); floors 3–5 and the core drill's shafts not
  yet.
- [ ] Resource radars use the base radar's icon, tinted, with the floor's
  number: they need their own.

## 6. Polish

- [ ] Technology icons (most use the base game's or a building's icon); dig
  recipe icons per head and machine.
- [ ] Locale review, factoriopedia entries, map colours.

## 7. Tooling and testing

- [ ] Lua language server annotations (`.luarc.json`).
