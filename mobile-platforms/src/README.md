# Mobile Platforms

Mobile floor that moves with everything on it, for Factorio 2.1. Works in
vanilla, and is what To the Core's tunnelling platforms are built from.

- **Mobile floor**: a tile. All connected mobile floor is one platform.
- **Pushers** (burner: a push every 5 s; electric: every second): each push
  moves the pusher one tile forward. On mobile floor it moves the whole
  platform, with buildings, ghosts, players, vehicles and items on it;
  elsewhere it pushes the building in front of it. All or nothing: if
  anything is in the way, nothing moves, and the pusher says what's in the
  way. Circuit enable condition; can pulse a signal when it really moves.
- **Rotator** (electric): turns the platform under it a quarter turn about
  itself, from buttons in its window or a clockwise or anticlockwise arrow
  signal (even a single tick), at most once a second. Buildings turn with it;
  nothing moves unless all of it can turn onto clear ground and nobody
  stands in the way.
- **Builder inserter**: picks up only what it can build in front of it, and
  builds it, at the rotation (and for wide buildings the side) set in its
  window: a platform can lay its own belts, pipes and poles behind it. Tiles
  too (stone bricks, concrete, landfill…), the way they're placed by hand,
  but only over natural ground: never over a tile already placed. A pole it
  builds, when it or the pole is on a platform, takes over the wires
  (copper, red, green) between the platform's poles and poles off it that it
  can reach: they run through the new pole instead, so the platform stays
  linked to the last pole it laid.
- **Deconstructor inserter**: the builder's opposite. It takes apart the
  building it picks up from (or the tree or rock standing there: wood,
  stone) and drops the pieces where it drops (a belt, a
  chest, the ground). It empties the building first, a handful a swing:
  inputs, outputs, fuel, modules, a belt's items. Only then does it take the
  building apart. A checkbox in its window (on by default) marks the
  building for deconstruction as it starts, which stops it working and lets
  robots finish the job if they get there first. Fluids are lost.
- **Laser ranger**: looks the way it's turned and puts the distance to the
  nearest thing standing on the ground that way (never the ground itself)
  on the circuit network as signal R, in tiles (1 right beside it; no signal when
  there's none within 64), with a red line drawn to it. It moves and turns
  with its platform, so a platform can tell how far it is from a wall.
  Buildings, trees, rocks, players and vehicles stop it; tiles (water,
  the edge of the map), ghosts and items on the ground don't.

Some things never move, so a pusher facing one, or a platform with one on
it, stays put: trees, rocks, cliffs, the crash site's wreckage, rails and
trains. A map setting, "Push other forces' buildings" (on by default), can
stop pushers and rotators moving buildings of other, unallied forces, for
PvP.

Pusher, builder and deconstructor settings live on ghosts and in blueprints (a builder's
rotation turns with a turned blueprint) and copy-paste between buildings.

Technologies: mobile floor, burner pushers, builder and deconstructor inserters after
automation and electronics (red science; the inserters are electric); electric pushers, rotators and laser rangers
after electronics (red and green).

## For other mods

Other mods tell platforms about their own entities through the `mod-data`
prototype `mobile-platforms` (see `prototypes/base.lua`): entities that never
move, entities that neither move nor block (and which of those laser rangers
see all the same), companions that their owner moves
itself, the ground left behind per surface, and remote interfaces to call
before and after each moved entity (`mobile_platforms_before_move`,
`mobile_platforms_after_move`, `mobile_platforms_carried`). The remote
interface `mobile-platforms` sets panel options and turns rotators.

The buildings are named `ttc-...`: they began in To the Core, and kept their
names so saves and blueprints carry over.

## Development

`tests/run.sh` loads the mod with only the base game, checks its locale, its
file paths and its prototypes' numbers against `tests/prototypes.txt`, and runs
a short map with the `mp-test` mod, failing on a FAIL or on a check in
`tests/checks.txt` that no longer runs (`--accept` records both after changing
them on purpose). `package.sh` builds
`dist/mobile-platforms_<version>.zip`. The sprites are rendered by
the Blender models `to-the-core/tools/blender/pusher.py`, `rotator.py` and
`laser_ranger.py`.
