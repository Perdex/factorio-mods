# To the Core

An early playable slice of a Factorio 2.1 digging-progression mod.

## Try it in-game

Copy the `to-the-core` directory into Factorio's `mods` directory as
`to-the-core_0.1.0`, enable the mod, and start a new game. New players receive
a core drill and a starter supply of iron plates, stone, wood, gears, belts
and drill heads.

1. The starting surface has no ore. Salvage the core drill, five wooden
   drill heads and resource radars for floors 1 and 2 from the crashed ship and 2 coal, 15
   iron plates and a floor 3 resource radar from the wreckage (you carry only a pistol and 10 rounds), and gather wood and
   stone. Be quick: the surface is radioactive. Your radiation shielding
   keeps most of it off but falls apart after 6 minutes up there, armor
   helps less (until radiation shielding modules for its grid, on floor 5),
   and only belts, inserters, chests, pipes, power poles, lamps,
   radars and winnowers can be built on the surface. Used on its floor, a radar shows the
   nearest vein no tunnel has found yet (not stone) and says which way it is.
   Each floor has a radar of its own, dearly made of what that floor brings. Wooden drill
   heads take 2 wood and 1 stone. Place the core drill (5x3) and feed
   it fuel and drill heads: it takes any head, like the tunnel bore, and wears
   them out hit by hit, 20 times as fast as a burner tunnel bore does. The
   shaft to floor 1 is 100 hits deep (10 wooden heads), with hits bringing up
   sand and clay; a panel beside its window shows the shaft's depth.
2. When the shaft breaks through, the drill leaves a plus-shaped pit behind,
   with stairs going down over the ends of two of its arms (where the drill's
   own ends were), and it moves down onto a small landing on the first
   underground layer, at the bottom of the same stairs. Everything in the
   drill moves down with it, and it carries on with the next, deeper shaft,
   turned a quarter: each shaft's stairs are on the other two arms, so on
   every floor the pit is a 3x3 hole with stairs up and down all round it.
3. The landing below is only the shaft's 5x5 and two rows beyond each
   stairs: dig out the rest. Walking past the
   middle of a stairway takes you to the middle of the same stairs on the
   other floor. Stairs are also an item (10 rock, 5 iron, with holes): build
   them over three holes in a row to make your own way down. Floor 1 reveals
   the burner tunnel bore (2x2, wood, clay bricks and glass), glass (smelted
   from sand) and bricks (fired from clay). From here on, choose what to
   research in the research screen: each technology's description says its
   goal (craft the first bore, produce 20 iron plates...), and its bar fills
   as you reach it. Goals of a first of something (the first bore, a floor
   reached, something dug up) are researched by themselves once met; only
   counted goals need choosing. Crafting the first bore unlocks clay drill heads (shape clay, then fire it in a furnace), so don't spend
   the first shaft's clay on anything else. Firing the first clay head unlocks
   clay pots (8 clay, fired): chests with 24 slots, between a wooden
   chest and an iron one. The bore can be placed anywhere on open
   ground, facing the rock it will dig into.
4. Open the bore. It works like a burner furnace: no recipe to choose, just
   put in any drill head you have unlocked and it digs with it, the way a
   turret takes any ammo. It has a fuel slot with its own burn bar and a
   progress bar that shows the current head wearing down (heads wear out like
   repair packs). The floor decides how hard the rock is and what comes out:
   floor 1 is clay, 10 hits per tile, whatever the bore: a 2-wide step takes 0.8
   clay heads and 20 s in a burner bore. Each step
   yields about 6 clay and a lot of loose stone, plus a little coal and
   sand: getting rid of the rock is part of the job. Iron is on floor 2,
   which is four times harder.
5. A bore doesn't move itself: once nothing is left in front of it, it waits.
   A burner pusher (one push per 5 s) placed behind it pushes it and itself a
   tile forward; an electric pusher does so every second. Mobile floor makes
   whole platforms: a pusher standing on it moves all connected tiles with
   everything on them, or nothing at all if anything is in the way; a
   rotator turns a platform a quarter turn, from a button or a signal. Builder
   inserters build what they pick up in front of them, so a platform can lay
   its own belts, pipes and poles behind it. The electric tunnel bore (floor 3, with
   steam power) runs on electricity; four of them unlock the bore unloader,
   which takes any bore's drops out onto a belt.
6. The rock hides veins, shown by ore on the exposed rock face: forty
   times harder to dig, but they yield their resource in bulk (on floor 1
   stone, an obstacle to dig around, and softer clay).
7. If anything stands in the way of a push, the pusher waits without consuming
   anything and shows "Tunnel ahead is blocked".
8. Underground belts and pipes-to-ground really go underground: a belt comes
   as a down end and an up end, a pipe as one floor pipe that carries fluid
   either way, and the other end opens directly below on the next floor,
   which must already be dug out. To cross something, route the belt or
   pipe through the floor below and bring it back up. Halfway down the shaft to
   floor 4 come holes: a hole drill breaks through the floor a tile at a
   time, and anything on a hole falls to the floor below. Once steel is made (floor 3), power connectors join the floors' power networks into one. Water comes down from the
   surface's lakes; pipes need glass.
   See `FLOORS.md` for the plan of floors 1-6.

Digging leaves far more stone than anything needs. From floor 2, grinders
crush it to gravel, sand and dust (electric ones, twice as fast, once there
is steam power), and winnowers on the surface let the wind
carry the dust away; until then it has to be stored. Tunnels are edged with rock walls of their own tileset. To play the working copy, link this folder into the
mods folder (`ln -s "$PWD" ~/.factorio/mods/to-the-core`, with no packaged
to-the-core zip of the same version beside it), and Mobile Platforms (which
To the Core needs: mobile floor, pushers, rotators and builder inserters) the
same way from `../../mobile-platforms/src`. `../../test.sh` runs every test
suite of both mods: `../tests/static.sh` checks the prototypes without a game
(locale keys, file paths, unlock order, and `tests/prototypes.txt`, a record of
every recipe, technology, item and building number the mod changes: after
changing them on purpose, `--update` records them and `git diff` shows what
changed); `../tests/run.sh` runs the headless engine test, failing on a FAIL or
on a check in `tests/checks.txt` that no longer runs (`--accept` after removing
one on purpose).

## Current scope

Six floors: clay; stone with iron; copper and coal, and biter eggs; no veins, but sulfur, oily rock and more eggs in the walls; hot
rock that only the coolant-cooled large tunnel bore can dig, with uranium, rare earths and
caverns of biter nests; and the deepest, with magma to draw heat from, gas
fissures and fully grown biters. Three bores (burner, electric and large) and
seven kinds of drill head. The whole tech tree is chosen in the research
screen and unlocks by reaching floors, discoveries, crafting milestones and
enemies killed, up to the rocket silo on floor 6; there is no science and no
lab.
Underground belts and pipes go through the floor below. A game
starts with nothing in your pockets but a pistol and 10 rounds, in radiation
shielding: the surface is radioactive, and little built there lasts.

Floors, shafts, drops, veins and unlocks are configured in
`shared/layers.lua`, drill heads and bore tiers in `shared/bore.lua`, the
technology mapping in `shared/progression.lua`. `FLOORS.md` explains the
plan. Graphics are rendered by the scripts in `../tools/`.
