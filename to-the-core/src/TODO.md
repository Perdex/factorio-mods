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
3. **Biter eggs**: in floor 3's walls, five times as many in floor 4's;
   they hatch after 3 minutes into small biters. Playtest how they feel and
   how many; bigger eggs deeper down; anything on the surface?
   Floor 4's oil (oily rock, oil separator) and sulfur from the walls only
   need balancing against plastic, sulfur and the reinforced heads.
4. **Floors 6+** for production, utility and space science, and a win
   condition.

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

- [ ] Floors 6+ for the second half of the game.
- [ ] Rare finds (geodes, artifacts).
- [ ] Veins can still leave a resource (`resource` in shared/layers.lua, as
  floor 4's oil pockets did), but no floor uses it now: keep or remove.
- [ ] More hazards: gas, flooding, collapses.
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
- [ ] Holes anywhere with a slab drill, scaffolding over them, fall damage;
  replaces the manhole (`SILO.md`, Holes).
- [ ] Consider letting the surface's radiation down through holes (the
  air vent blocks it).
- [ ] Test the manhole fall and the halfway unlock in a run (the headless
  test has no player and doesn't reach floor 3).
- [ ] Belt end art: the belt ends use the base game's underground belt
  sprites.
- [ ] Shaft art: light on the landing, a break-through effect.
- [ ] Travel UX: a hint on the stairs, maybe a hotkey.
- [ ] Vehicles and trains between floors (later).

## 4. Progression and tech tree

- [ ] The rocket silo as a seven-story construction, surface to floor 6,
  fed on every floor to build a rocket; the first launch wins. Planned in
  `SILO.md`. For now it can only be built on the surface.

- [ ] Production, utility and space tiers (floors 6+), win condition.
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
