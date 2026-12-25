"""Render the core drill (5x5) and the shaft it leaves behind (7x7).

Outputs into the given directory (64 px per tile, drawn at scale 0.5):
  core-drill-<facing>.png 8-frame row of 448x576 frames (7x9 tiles; the 5x3
                          footprint's centre 1 tile below the frame centre),
                          facing north (long side north-south) or east
  core-drill-<facing>-shadow.png  640x576 (10x9 tiles), the footprint centred
                          across and 1 tile below the middle, as the frames' is
  core-drill-icon.png     64x64
  shaft-top-<axis>.png    512x512 (8x8 tiles, centred): the 5x5 pit and its
                          curb; transparent elsewhere
  shaft-bottom-<axis>.png 512x512: the 5x5 landing's floor; transparent
                          elsewhere
  stairs-down-<dir>.png   256x256 (4x4 tiles, centred on the 3x1 stairs):
                          five steps going down towards <dir>, the hole and
                          a handrail on their right
  stairs-up-<dir>.png     256x256: the same steps rising from the floor below
  stairs-icon.png         64x64
  shaft-fence-<axis>.png  the pit's fence along a stairs' inner side, 5 tiles,
                          drawn at its corner ends: "ns" runs east-west
                          (384x192, 6x3 tiles), "we" north-south (192x384);
                          centred on the fence
  shaft-fence-short-<axis>.png  the fence across a floor pit's open side, 3
                          tiles, the same frames
The core drill, shafts and stairs are modelled with render3d.py. A shaft's
stairs are stairs entities (runtime/stairs.lua) on its rims, drawn by
themselves.

Usage: python3 core_drill_gfx.py <output-dir> [drill] [shaft] [stairs] [fence]
(all four by default)
"""
import math
import random
import math
import sys

from PIL import Image, ImageDraw

import render3d

out = sys.argv[1]
TILE = 64
FRAMES = 8


# --- core drill -------------------------------------------------------------

# Modelled with the shared 3D renderer (render3d.py), in the tunnel bores'
# brass-and-copper style. The drill is 5x3, its long side along the shaft it
# digs: a round deck over the bore, the width of the drill, with a braced end
# frame at each end (where its stairs go once it's through): the steam plant
# on one, the winch on the other. Built facing north-south and turned for
# east-west. Frames are 7x9 tiles, the footprint's centre a tile below the
# frame's (so the rig can rise above it); the shadow sheets are 10x9.
DRILL_W, DRILL_H = 7, 9
GROUND = 5.5  # footprint centre, tiles from the frame's top
SHADOW_W = 10

IRON, IRON_DARK, IRON_PLATE = (62, 60, 58), (46, 44, 42), (96, 94, 92)
COPPER, COPPER_DARK = (186, 112, 58), (140, 80, 40)
BRASS, BRASS_DARK = (206, 166, 72), (150, 116, 46)
BRICK = (160, 80, 54)
PIT = (18, 15, 13)
# Model axes to the ground's: built with its long side (v) north-south.
FACINGS = {"north": ((1, 0), (0, 1)), "east": ((0, -1), (1, 0))}


def drill_model(frame, facing="north"):
    forward, right = FACINGS[facing]
    scene = render3d.Scene(forward, right)
    deck = 0.25
    # The round deck over the bore, dark all the way down, a brass rim.
    scene.ring(0, 0, 1.46, 0.98, 0, deck, IRON_PLATE, sides=40)
    scene.cylinder(0, 0, 0.98, 0, 0.01, PIT, sides=40)
    scene.ring(0, 0, 1.08, 0.94, deck, deck + 0.06, BRASS_DARK, sides=40)
    for k in range(16):
        a = 2 * math.pi * k / 16
        u, v = 1.3 * math.cos(a), 1.3 * math.sin(a)
        scene.box(u - 0.03, u + 0.03, v - 0.03, v + 0.03, deck, deck + 0.02, BRASS)
    # The end frames: iron decks on beams out to the drill's ends.
    for side in (-1, 1):
        v0, v1 = sorted((side * 1.25, side * 2.45))
        scene.box(-1.3, 1.3, v0, v1, 0, deck - 0.05, IRON_PLATE)
        for u in (-1.15, 1.15):
            scene.box(u - 0.08, u + 0.08, v0, v1, deck - 0.05, deck + 0.02, IRON_DARK)
        for u in (-1.1, -0.55, 0, 0.55, 1.1):
            vv = side * 2.35
            scene.box(u - 0.03, u + 0.03, vv - 0.03, vv + 0.03, deck - 0.05, deck - 0.03, BRASS)
    # Four legs rising from the deck's rim to a crown, braced half way up.
    crown = 3.0
    feet = [(-1.0, -1.0), (1.0, -1.0), (1.0, 1.0), (-1.0, 1.0)]
    heads = [(-0.6, -0.6), (0.6, -0.6), (0.6, 0.6), (-0.6, 0.6)]
    for (fu, fv), (hu, hv) in zip(feet, heads):
        scene.strut((fu, fv, deck), (hu, hv, crown), 0.07, IRON)
        scene.box(fu - 0.15, fu + 0.15, fv - 0.15, fv + 0.15, deck, deck + 0.08, BRASS_DARK)
    for level in (0.35, 0.68):
        corners = []
        for (fu, fv), (hu, hv) in zip(feet, heads):
            corners.append((fu + (hu - fu) * level, fv + (hv - fv) * level, deck + (crown - deck) * level))
        for k in range(4):
            scene.strut(corners[k], corners[(k + 1) % 4], 0.045, IRON_DARK)
    # The crown: an iron collar, the copper gearbox on it, its brass wheels
    # turning.
    scene.box(-0.75, 0.75, -0.75, 0.75, crown, crown + 0.15, IRON_PLATE)
    scene.box(-0.5, 0.5, -0.45, 0.45, crown + 0.15, crown + 0.6, COPPER)
    scene.box(-0.52, 0.52, -0.47, 0.47, crown + 0.6, crown + 0.64, BRASS_DARK)
    scene.box(-0.42, 0.42, -0.37, 0.37, crown + 0.64, crown + 0.72, COPPER_DARK)
    turn = 2 * math.pi * frame / (FRAMES * 4)
    for cu, cz, r, sign in ((-0.2, crown + 0.42, 0.22, 1), (0.2, crown + 0.36, 0.15, -1)):
        scene.lying_cylinder("v", (cu, 0.5, cz), r, 0.04, BRASS, sides=16, turn=sign * turn * (0.22 / r),
                             cap=lambda k: BRASS_DARK if k % 4 == 0 else BRASS)
    # Drive shaft and auger: two flights round the shaft, turning; half a
    # turn over the loop matches the next loop's start.
    scene.cylinder(0, 0, 0.1, 0.0, crown, IRON_DARK, sides=12)
    phase = math.pi * frame / FRAMES
    steps = 64
    for flight in (0, math.pi):
        for k in range(steps):
            a = phase + flight + k * 0.21
            z = 0.3 + k * 0.036
            scene.beam(0, 0, a, 0.1, 0.6, 0.07, z, z + 0.03, (128, 128, 134) if k % 4 < 2 else (110, 110, 116))
    # The steam plant on the south end frame: a brick firebox, its door
    # glowing, a copper boiler on it, a banded chimney, and a steam pipe up to
    # the gearbox.
    base = deck - 0.05
    scene.box(-1.2, 0.2, 1.55, 2.35, base, base + 0.65, BRICK)
    for z in (base + 0.15, base + 0.45):
        scene.box(-1.22, 0.22, 1.53, 2.37, z, z + 0.04, IRON)
    scene.box(-0.75, -0.25, 2.35, 2.38, base + 0.1, base + 0.36, (240, 130, 40), glow=True)
    scene.lying_cylinder("u", (-0.5, 1.95, base + 0.9), 0.27, 0.6, COPPER, sides=20)
    for u in (-0.95, -0.5, -0.05):
        scene.lying_cylinder("u", (u, 1.95, base + 0.9), 0.29, 0.03, BRASS, sides=20)
    scene.cylinder(0.85, 2.0, 0.13, base, 2.5, COPPER_DARK, sides=12)
    for z in (1.0, 1.8):
        scene.cylinder(0.85, 2.0, 0.15, z, z + 0.05, BRASS, sides=12)
    scene.cylinder(0.85, 2.0, 0.19, 2.5, 2.6, BRASS, sides=12, top=(30, 26, 24))
    scene.strut((-0.5, 1.7, base + 1.1), (-0.3, 0.5, crown + 0.35), 0.045, COPPER)
    # The winch on the north end frame: a cable drum between two cheeks, its
    # cable up to the crown, and a coal bin.
    for u in (-0.85, 0.15):
        scene.box(u - 0.06, u + 0.06, -2.15, -1.6, base, base + 0.6, IRON)
    scene.lying_cylinder("u", (-0.35, -1.88, base + 0.42), 0.22, 0.48, COPPER_DARK, sides=18, turn=turn)
    scene.strut((-0.35, -1.88, base + 0.64), (0, -0.6, crown + 0.1), 0.02, IRON_DARK)
    scene.box(0.45, 1.2, -2.3, -1.6, base, base + 0.4, IRON_DARK)
    scene.box(0.5, 1.15, -2.25, -1.65, base + 0.4, base + 0.42, (30, 28, 26))
    return scene


# --- shaft ------------------------------------------------------------------

# Pits and landings, modelled with render3d.py on an 8x8-tile frame centred on
# the shaft (7x7: the 5x5 hole or landing, and the rims the stairs stand on).
SHAFT_FRAME = 8
STONE, STONE_DARK = (124, 112, 96), (92, 82, 70)
TIMBER = (120, 84, 46)
FLOOR = (138, 122, 98)
HOLE = 2.5     # half the hole's width
WALL = 2.6     # tiles the pit's far wall shows going down


STEPS = 5     # steps in a flight: wider (a tile) than deep
DROP = 0.4    # how far a flight down sinks over its length
RISE_UP = 0.6  # how far a flight up climbs over its length


def stairway(scene, high, low, descending, rail):
    """A flight of STEPS steps over the tiles from the high one to the low one
    (centre to centre), each a tile wide and shallower than that, a brass
    arrow on each pointing the way down, and an iron handrail on the `rail`
    side (a unit (u, v)). Going down they sink (DROP over the flight),
    darkening; up from the floor below they climb towards the ceiling. Each
    arrow sits on its step's top, and the rail follows the steps."""
    (hu, hv), (lu, lv) = high, low
    tiles = int(abs(lu - hu) + abs(lv - hv)) + 1
    # Unit along the flight, from the high end down.
    au, av = (lu - hu) / (tiles - 1), (lv - hv) / (tiles - 1)
    deep = tiles / STEPS
    # The flight's high edge.
    su0, sv0 = hu - au * 0.5, hv - av * 0.5
    ru, rv = rail
    across_u, across_v = abs(av), abs(au)

    def top(t):
        return -DROP * t if descending else 0.06 + RISE_UP * (1 - t)

    boxes = []
    for k in range(STEPS):
        t = k / (STEPS - 1)
        cu, cv = su0 + au * deep * (k + 0.5), sv0 + av * deep * (k + 0.5)
        height = top(t)
        shade = (1 - 0.6 * t) if descending else (0.75 + 0.25 * (1 - t))
        colour = tuple(c * shade for c in STONE)
        # Each step meets the next: no ground shows between them.
        half_along = deep / 2 + 0.005
        u0, u1 = cu - abs(au) * half_along - across_u * 0.5, cu + abs(au) * half_along + across_u * 0.5
        v0, v1 = cv - abs(av) * half_along - across_v * 0.5, cv + abs(av) * half_along + across_v * 0.5
        # Solid down to the flight's foot going down (the risers fill in as
        # the steps sink), to the floor going up.
        scene.box(u0, u1, v0, v1, -DROP - 0.15 if descending else 0, height, colour)
        boxes.append((u0, u1, v0, height))
        # Arrow on the step's top: down for a flight down, up for one up.
        du, dv = (au, av) if descending else (-au, -av)
        pu, pv = -dv, du
        z = height + 0.01

        def at(along, side):
            return (cu + du * along + pu * side, cv + dv * along + pv * side, z)

        scene.quad(at(0.15, 0), at(-0.09, 0.15), at(-0.02, 0), at(-0.09, -0.15), BRASS)
        # The handrail's post on this step.
        pu_, pv_ = cu + ru * 0.42, cv + rv * 0.42
        scene.box(pu_ - 0.04, pu_ + 0.04, pv_ - 0.04, pv_ + 0.04, height, height + 0.55, IRON)
    if descending:
        stairwell_wall(scene, boxes)
    # The rail along the post tops, from the first step to the last.
    first_t, last_t = 0.0, 1.0
    fu, fv = su0 + au * deep * 0.5 + ru * 0.42, sv0 + av * deep * 0.5 + rv * 0.42
    lu_, lv_ = su0 + au * deep * (STEPS - 0.5) + ru * 0.42, sv0 + av * deep * (STEPS - 0.5) + rv * 0.42
    scene.strut((fu, fv, top(first_t) + 0.55), (lu_, lv_, top(last_t) + 0.55), 0.035, BRASS_DARK)


def stairwell_wall(scene, boxes):
    """The stairwell's far (north) wall, the pit wall's stone, from the ground
    down to each sunken step along the flight's north edge: what shows
    between the steps and the top of the tiles. Coursed in bands, darker
    deeper down, as the pit's wall is."""
    north = min(v0 for _, _, v0, _ in boxes)
    course = 0.1
    for u0, u1, v0, height in boxes:
        if abs(v0 - north) > 1e-6 or height >= 0:
            continue
        v = north - 0.001
        z = 0.0
        band = 0
        while z > height + 1e-6:
            z1 = max(height, z - course)
            depth = -(z + z1) / 2
            shade = (1 - depth / WALL) ** 2 * (1.0 if band % 2 == 0 else 0.88)
            scene.quad((u0, v, z), (u1, v, z), (u1, v, z1), (u0, v, z1), tuple(c * shade for c in STONE_DARK))
            z = z1
            band += 1


# Stairs entities: 3x1, pointing the way down; the hole on the right going
# down, and the rail on that side (the other side is open to step on from).
STAIRS_FRAME = 4
DOWN_STEPS = {"north": (0, -1), "east": (1, 0), "south": (0, 1), "west": (-1, 0)}


def stairs(direction, descending):
    """A flight going down towards `direction` (or its partner going up).
    Going down, what sinks is hidden under the near (south) edge of its
    tiles, as a pit's rim hides its wall: nothing shows below that line,
    and a curb runs along it."""
    du, dv = DOWN_STEPS[direction]
    scene = render3d.Scene()
    stairway(scene, (-du, -dv), (du, dv), descending, rail=(-dv, du))
    # The footprint's near edge: 3 tiles long going north or south, 1 tile
    # deep going east or west.
    half_u, half_v = (0.5, 1.5) if du == 0 else (1.5, 0.5)
    if descending:
        scene.box(-half_u, half_u, half_v - 0.07, half_v, 0, 0.05, STONE_DARK)
    image = render3d.render(scene, STAIRS_FRAME, STAIRS_FRAME, STAIRS_FRAME / 2)
    if descending:
        edge = int(round((half_v + STAIRS_FRAME / 2) * TILE))
        clear = Image.new("RGBA", (image.width, image.height - edge), (0, 0, 0, 0))
        image.paste(clear, (0, edge))
    return image


def shaft_top_scenes(axis):
    """The pit: its far (north) wall going down into the dark, with timber
    shoring, as one scene shown only inside the hole; the curb round the rim
    and the stairs down as another."""
    wall = render3d.Scene()
    bands = 8
    for b in range(bands):
        z0, z1 = -WALL * b / bands, -WALL * (b + 1) / bands
        shade = (1 - (b + 0.5) / bands) ** 2
        wall.quad((-HOLE, -HOLE, z0), (HOLE, -HOLE, z0), (HOLE, -HOLE, z1), (-HOLE, -HOLE, z1),
                  tuple(c * shade for c in STONE_DARK))
    for u in (-1.8, -0.6, 0.6, 1.8):
        wall.strut((u, -HOLE + 0.05, 0), (u, -HOLE + 0.05, -WALL * 0.7), 0.07, TIMBER)
    for z in (-0.4, -1.1):
        wall.strut((-HOLE, -HOLE + 0.1, z), (HOLE, -HOLE + 0.1, z), 0.05, TIMBER)
    rim = render3d.Scene()
    for u0, u1, v0, v1 in ((-2.6, 2.6, -2.6, -2.5), (-2.6, 2.6, 2.5, 2.6), (-2.6, -2.5, -2.5, 2.5),
                           (2.5, 2.6, -2.5, 2.5)):
        rim.box(u0, u1, v0, v1, 0, 0.1, STONE)
    return wall, rim


def shaft_top(axis):
    wall, rim = shaft_top_scenes(axis)
    size = SHAFT_FRAME * TILE
    hole = Image.new("L", (size, size), 0)
    middle = size / 2
    ImageDraw.Draw(hole).rectangle([middle - HOLE * TILE, middle - HOLE * TILE, middle + HOLE * TILE,
                                    middle + HOLE * TILE], fill=255)
    image = Image.new("RGBA", (size, size), (8, 7, 6, 255))
    image.putalpha(hole)
    inside = render3d.render(wall, SHAFT_FRAME, SHAFT_FRAME, SHAFT_FRAME / 2)
    clipped = Image.new("RGBA", inside.size, (0, 0, 0, 0))
    clipped.paste(inside, (0, 0), Image.composite(inside.split()[3], Image.new("L", inside.size, 0), hole))
    image.alpha_composite(clipped)
    image.alpha_composite(render3d.render(rim, SHAFT_FRAME, SHAFT_FRAME, SHAFT_FRAME / 2))
    return image


def shaft_bottom(axis):
    """The landing: a flagstone floor where the shaft came through."""
    scene = render3d.Scene()
    for i in range(5):
        for j in range(5):
            shade = 0.92 + 0.08 * ((i * 7 + j * 3) % 3) / 2
            scene.box(-2.5 + i + 0.02, -1.5 + i - 0.02, -2.5 + j + 0.02, -1.5 + j - 0.02, 0, 0.03,
                      tuple(c * shade for c in FLOOR))
    return render3d.render(scene, SHAFT_FRAME, SHAFT_FRAME, SHAFT_FRAME / 2)


# The pit's fences: iron posts a tile apart, a brass top rail and a lower
# one, as the stairs' handrail. The long one runs along a stairs' inner side
# and the corners beside it, drawn only at the corners (the stairs' own
# handrail is between); the short one across an open side, on a floor.
FENCE_LONG = 5


def shaft_fence(axis, length, gap=0):
    scene = render3d.Scene()
    half = length / 2

    def at(along, z):
        return (along, 0, z) if axis == "ns" else (0, along, z)

    pieces = [(-half, half)] if gap == 0 else [(-half, -gap / 2), (gap / 2, half)]
    for start, end in pieces:
        k = start
        while k <= end + 1e-6:
            u, v, _ = at(k, 0)
            scene.box(u - 0.04, u + 0.04, v - 0.04, v + 0.04, 0, 0.6, IRON)
            k += 1
        for z, colour in ((0.58, BRASS_DARK), (0.3, IRON_PLATE)):
            scene.strut(at(start, z), at(end, z), 0.035, colour)
    width, height = (FENCE_LONG + 1, 3) if axis == "ns" else (3, FENCE_LONG + 1)
    return render3d.render(scene, width, height, height / 2)


parts = sys.argv[2:] or ["drill", "shaft", "stairs", "fence"]
if "drill" in parts:
    for facing in FACINGS:
        frames = [render3d.render(drill_model(f, facing), DRILL_W, DRILL_H, GROUND) for f in range(FRAMES)]
        fw, fh = DRILL_W * TILE, DRILL_H * TILE
        sheet = Image.new("RGBA", (fw * FRAMES, fh), (0, 0, 0, 0))
        for i, f in enumerate(frames):
            sheet.paste(f, (fw * i, 0))
        sheet.save(f"{out}/core-drill-{facing}.png", optimize=True)
        render3d.shadow(drill_model(0, facing), SHADOW_W, DRILL_H, GROUND).save(
            f"{out}/core-drill-{facing}-shadow.png", optimize=True)
        if facing == "north":
            render3d.icon(frames[0]).save(f"{out}/core-drill-icon.png", optimize=True)
if "shaft" in parts:
    for axis in ("ns", "we"):
        shaft_top(axis).save(f"{out}/shaft-top-{axis}.png", optimize=True)
        shaft_bottom(axis).save(f"{out}/shaft-bottom-{axis}.png", optimize=True)
if "stairs" in parts:
    for direction in DOWN_STEPS:
        stairs(direction, True).save(f"{out}/stairs-down-{direction}.png", optimize=True)
        stairs(direction, False).save(f"{out}/stairs-up-{direction}.png", optimize=True)
    render3d.icon(stairs("east", False)).save(f"{out}/stairs-icon.png", optimize=True)
if "fence" in parts:
    for axis in ("ns", "we"):
        shaft_fence(axis, FENCE_LONG, gap=3).save(f"{out}/shaft-fence-{axis}.png", optimize=True)
        shaft_fence(axis, 3).save(f"{out}/shaft-fence-short-{axis}.png", optimize=True)
