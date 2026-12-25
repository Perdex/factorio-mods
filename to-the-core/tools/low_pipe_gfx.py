"""Render the low pipe and its riser (prototypes/low_pipe.lua).

A low pipe is a flattened pipe you can walk on: a flat top 0.7 tiles wide and
0.2 high, rounded down at the sides, with a copper criss-cross grating on the
top to walk on and, in the window pieces, a window in the middle like a
normal pipe's. A riser takes it from that up to a normal pipe.

Usage: python3 tools/low_pipe_gfx.py src/graphics

Outputs into <graphics>/entities:
  low-pipe-<shape>.png and -shadow.png    128x128 (2x2 tiles, the tile in the
                                          middle), one per pipe picture
  low-pipe-riser-<direction>.png and -shadow.png  128x128
and into <graphics>/icons: low-pipe.png, low-pipe-riser.png (64x64).
"""
import math
import os
import sys

import pipe_parts
import render3d

root = sys.argv[1]
entities, icons = os.path.join(root, "entities"), os.path.join(root, "icons")

# The base game's pipe iron and its flanges' rust, as tools/pipe_match.py
# fitted them to pipe-straight-*.png: shaded smooth, with its grain.
PIPE, PIPE_DARK, _ = pipe_parts.materials()
COPPER, COPPER_DARK = (186, 112, 58), (140, 80, 40)
GLASS = (34, 44, 52)
# 2x2-tile frame, the tile in its middle; drawn LOWER tiles down the screen,
# so the flat pipe lies as low as a normal pipe's bottom instead of seeming
# to float at a normal pipe's middle.
FRAME, LOWER = 2, 0.2
GROUND = FRAME / 2 + LOWER

TOP, FLAT, ROUND = 0.2, 0.35, 0.1   # height; half the flat top; the sides' radius
GRATE = FLAT - 0.03                  # half width the grating covers
WINDOW_ALONG, WINDOW_ACROSS = 0.16, 0.1


def profile(scale=1.0):
    """The cross-section as (across, z), left foot over the top to the right
    foot: a flat top with quarter-round... half-round sides."""
    points = []
    for i in range(9):
        a = math.pi * (1.5 - i / 8)            # 270 -> 90 degrees: left side
        points.append((-FLAT + ROUND * math.cos(a), ROUND + ROUND * math.sin(a)))
    for i in range(9):
        a = math.pi * (0.5 - i / 8)            # 90 -> -90 degrees: right side
        points.append((FLAT + ROUND * math.cos(a), ROUND + ROUND * math.sin(a)))
    return [(x * scale, z * scale) for x, z in points]


def profile_normals():
    """Each profile point's normal, (across, z): out from its side's round,
    straight up along the flat top."""
    normals = []
    for start in (1.5, 0.5):
        for i in range(9):
            a = math.pi * (start - i / 8)
            normals.append((math.cos(a), math.sin(a)))
    return normals


def extrude(scene, start, end, colour, scale=1.0, caps=(False, False)):
    """The profile along u from `start` to `end` (v across)."""
    shape, normals = profile(scale), profile_normals()
    for (x0, z0), (x1, z1), (n0, m0), (n1, m1) in zip(shape, shape[1:], normals, normals[1:]):
        scene.quad((start, x0, z0), (end, x0, z0), (end, x1, z1), (start, x1, z1), colour,
                   normals=((0, n0, m0), (0, n0, m0), (0, n1, m1), (0, n1, m1)))
    middle = (0.0, ROUND * scale)
    for at, capped in zip((start, end), caps):
        if capped:
            for (x0, z0), (x1, z1) in zip(shape, shape[1:]):
                scene.quad((at, middle[0], middle[1]), (at, x0, z0), (at, x1, z1), (at, x1, z1), colour)


def grating(scene, start, end, skip=None):
    """Copper criss-cross strips on the flat top between u = start and end,
    leaving out u in `skip` (the window)."""
    z = TOP + 0.012
    spans = [(start, end)]
    if skip:
        spans = [(start, max(start, skip[0])), (min(end, skip[1]), end)]
    step = 0.22
    for lo, hi in spans:
        if hi - lo < 0.02:
            continue
        for slope in (1, -1):
            c = lo - GRATE - step
            while c < hi + GRATE + step:
                # u = c + slope * v, for v across the top.
                if slope == 1:
                    v_lo, v_hi = max(-GRATE, lo - c), min(GRATE, hi - c)
                else:
                    v_lo, v_hi = max(-GRATE, c - hi), min(GRATE, c - lo)
                if v_hi - v_lo > 0.02:
                    a = (c + slope * v_lo, v_lo, z)
                    b = (c + slope * v_hi, v_hi, z)
                    scene.strut(a, b, 0.014, COPPER)
                c += step
    # Rails along both edges of the top, holding the grating.
    for side in (-GRATE, GRATE):
        scene.strut((start, side, z), (end, side, z), 0.016, COPPER_DARK)


def arm(scene, start, end, caps=(False, False), window=False):
    """One straight run of low pipe along u: body, joint band at a tile edge,
    grating, and a window in the middle if asked."""
    extrude(scene, start, end, PIPE, caps=caps)
    for edge in (start, end):
        if abs(abs(edge) - 0.5) < 1e-6:
            inner = edge - math.copysign(0.07, edge)
            extrude(scene, min(edge, inner), max(edge, inner), PIPE_DARK, scale=1.06)
    if window:
        # Glass, dark, under the grating: the game draws no fluid in it (it
        # would draw it among the buildings, over what stands on the pipe).
        scene.quad((-WINDOW_ALONG, -WINDOW_ACROSS, TOP + 0.002), (WINDOW_ALONG, -WINDOW_ACROSS, TOP + 0.002),
                   (WINDOW_ALONG, WINDOW_ACROSS, TOP + 0.002), (-WINDOW_ALONG, WINDOW_ACROSS, TOP + 0.002),
                   GLASS)
    grating(scene, start, end)


# Corners bend round the tile corner between their two sides, half a tile
# out: they meet each edge square, and the far corner stays empty.
EDGE_MIDDLE = {"north": (0, -0.5), "east": (0.5, 0), "south": (0, 0.5), "west": (-0.5, 0)}
BEND = 0.5


def bend_frame(sides):
    """The bend's centre and its start and end angles, the short way round."""
    (ax, ay), (bx, by) = EDGE_MIDDLE[sides[0]], EDGE_MIDDLE[sides[1]]
    centre = (ax + bx, ay + by)
    a0 = math.atan2(ay - centre[1], ax - centre[0])
    a1 = math.atan2(by - centre[1], bx - centre[0])
    if a1 - a0 > math.pi:
        a1 -= 2 * math.pi
    elif a0 - a1 > math.pi:
        a1 += 2 * math.pi
    return centre, a0, a1


def bent_point(centre, angle, out, z):
    """A point `out` from the bend's middle line (outward positive)."""
    radius = BEND + out
    return (centre[0] + radius * math.cos(angle), centre[1] + radius * math.sin(angle), z)


def sweep(scene, centre, a0, a1, colour, scale=1.0, steps=16):
    """The profile swept round the bend from angle a0 to a1."""
    shape, normals = profile(scale), profile_normals()
    angles = [a0 + (a1 - a0) * i / steps for i in range(steps + 1)]

    def normal(angle, out, up):
        return (out * math.cos(angle), out * math.sin(angle), up)

    for b0, b1 in zip(angles, angles[1:]):
        for (x0, z0), (x1, z1), (n0, m0), (n1, m1) in zip(shape, shape[1:], normals, normals[1:]):
            scene.quad(bent_point(centre, b0, x0, z0), bent_point(centre, b1, x0, z0),
                       bent_point(centre, b1, x1, z1), bent_point(centre, b0, x1, z1), colour,
                       normals=(normal(b0, n0, m0), normal(b1, n0, m0), normal(b1, n1, m1), normal(b0, n1, m1)))


def corner(sides):
    """A bend from one side's edge to the other's, its outside rounded."""
    scene = render3d.Scene()
    centre, a0, a1 = bend_frame(sides)
    sweep(scene, centre, a0, a1, PIPE)
    # Joint bands where it meets each tile edge.
    band = 0.07 / BEND * math.copysign(1, a1 - a0)
    sweep(scene, centre, a0, a0 + band, PIPE_DARK, scale=1.06, steps=2)
    sweep(scene, centre, a1 - band, a1, PIPE_DARK, scale=1.06, steps=2)
    # The grating, following the bend: criss-cross in (along, across), each
    # strip in short straight pieces.
    z = TOP + 0.012
    length = BEND * abs(a1 - a0)

    def at(along, across):
        return bent_point(centre, a0 + (a1 - a0) * along / length, across, z)

    step = 0.22
    for slope in (1, -1):
        c = -GRATE - step
        while c < length + GRATE + step:
            if slope == 1:
                lo, hi = max(-GRATE, -c), min(GRATE, length - c)
            else:
                lo, hi = max(-GRATE, c - length), min(GRATE, c)
            if hi - lo > 0.02:
                pieces = 4
                for i in range(pieces):
                    t0 = lo + (hi - lo) * i / pieces
                    t1 = lo + (hi - lo) * (i + 1) / pieces
                    scene.strut(at(c + slope * t0, t0), at(c + slope * t1, t1), 0.014, COPPER)
            c += step
    for side in (-GRATE, GRATE):
        pieces = 12
        for i in range(pieces):
            s0, s1 = length * i / pieces, length * (i + 1) / pieces
            scene.strut(at(s0, side), at(s1, side), 0.016, COPPER_DARK)
    return scene


# Facing each way: u along the arm, v across it.
FACING = {"north": ((0, -1), (1, 0)), "east": ((1, 0), (0, 1)), "south": ((0, 1), (-1, 0)),
          "west": ((-1, 0), (0, -1))}
# The pipe's pictures: which sides each connects to.
SHAPES = {
    "straight_vertical_single": (), "straight_vertical": ("north", "south"),
    "straight_vertical_window": ("north", "south"), "straight_horizontal": ("east", "west"),
    "straight_horizontal_window": ("east", "west"), "corner_up_right": ("north", "east"),
    "corner_up_left": ("north", "west"), "corner_down_right": ("south", "east"),
    "corner_down_left": ("south", "west"), "t_up": ("north", "east", "west"),
    "t_down": ("south", "east", "west"), "t_right": ("north", "south", "east"),
    "t_left": ("north", "south", "west"), "cross": ("north", "south", "east", "west"),
    "ending_up": ("north",), "ending_down": ("south",), "ending_right": ("east",), "ending_left": ("west",),
}


def low_pipe(sides, window=False):
    scenes = []
    if not sides:
        # A lone piece: a short run north-south, closed at both ends.
        scene = render3d.Scene(*FACING["north"])
        arm(scene, -0.32, 0.32, caps=(True, True))
        return scene
    scene = render3d.Scene()
    vertical = set(sides) == {"north", "south"}
    horizontal = set(sides) == {"east", "west"}
    if len(sides) == 2 and not (vertical or horizontal):
        return corner(sides)
    if vertical or horizontal:
        facing = "north" if vertical else "east"
        part = render3d.Scene(*FACING[facing])
        arm(part, -0.5, 0.5, window=window)
        scenes.append(part)
    else:
        for side in sides:
            part = render3d.Scene(*FACING[side])
            # From a little past the middle (so the arms meet in a block) out
            # to the tile's edge; a lone arm is closed at the middle.
            start = -FLAT - ROUND if len(sides) > 1 else -0.15
            arm(part, start, 0.5, caps=(len(sides) == 1, False))
            scenes.append(part)
    for index, part in enumerate(scenes):
        # Each arm a hair higher than the last, so where they overlap in the
        # middle one top is the top: tops in one plane shade each other black
        # in Blender.
        lift = 0.002 * index
        for a, b, c, *rest in part.triangles:
            scene.triangles.append((*((p[0], p[1], p[2] + lift) for p in (a, b, c)), *rest))
    return scene


def save(scene, name):
    image = render3d.render(scene, FRAME, FRAME, GROUND)
    image.save(os.path.join(entities, name + ".png"), optimize=True)
    render3d.shadow(scene, FRAME, FRAME, GROUND).save(os.path.join(entities, name + "-shadow.png"), optimize=True)
    return image


for shape, sides in SHAPES.items():
    window = shape.endswith("_window")
    image = save(low_pipe(sides, window), "low-pipe-" + shape.replace("_", "-"))
    if shape == "straight_horizontal":
        render3d.icon(image).save(os.path.join(icons, "low-pipe.png"), optimize=True)


# The base game's pipe as this camera sees it: 0.81 tiles tall on the
# screen, its middle 0.08 below the tile's. A lying pipe of this radius, its
# axis this high, covers the same (its lower part below the ground line, as
# the base sprite's does). Lifted by LOWER, to stay where the base pipe is.
NORMAL_RADIUS, NORMAL_AXIS = 0.33, -0.11 + LOWER / render3d.RISE


def riser(facing):
    """From a low pipe (behind, -u) into a normal pipe (ahead, +u), joined by
    a collar."""
    scene = render3d.Scene(*FACING[facing])
    arm(scene, -0.5, -0.04)
    centre = NORMAL_AXIS
    scene.lying_cylinder("u", (0.27, 0, centre), NORMAL_RADIUS, 0.23, PIPE, sides=24)
    # The collar, where the flat pipe goes into the round one, and a band at
    # the tile's edge.
    scene.lying_cylinder("u", (0.0, 0, centre), NORMAL_RADIUS + 0.05, 0.06, PIPE_DARK, sides=24)
    scene.lying_cylinder("u", (0.46, 0, centre), NORMAL_RADIUS + 0.02, 0.035, PIPE_DARK, sides=24)
    return scene


for facing in FACING:
    image = save(riser(facing), "low-pipe-riser-" + facing)
    if facing == "east":
        render3d.icon(image).save(os.path.join(icons, "low-pipe-riser.png"), optimize=True)
print("done")
