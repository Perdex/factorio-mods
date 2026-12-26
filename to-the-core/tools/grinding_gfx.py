"""Render the electric duster (3x3, a brick platform with a sweeper: the
winnower's old look, which the duster keeps, tinted, for now), an 8-frame
animation, with the shared 3D renderer (render3d.py). 64 px per tile (scale
0.5). (The grinders, the winnower and the oil separator are Blender models:
tools/blender/grinder.py, winnower.py, oil_separator.py.) Outputs into <out>:
  electric-duster.png  8 frames of 384x320 (6x5 tiles; footprint centre 1
                       tile below the frame centre)
  electric-duster-shadow.png  1 frame of 384x320, same layout
  electric-duster-icon.png    64x64

Usage: python3 grinding_gfx.py <output-dir>
"""
import math
import sys

from PIL import Image, ImageDraw

import render3d

out = sys.argv[1]
SS = 4
TILE = 64
FRAMES = 8
HEIGHT = 0.85

def projector(cx, cy):
    def P(x, y, z=0):
        return (int((x + cx) * TILE * SS), int((y + cy - z * HEIGHT) * TILE * SS))
    return P

# The winnower: frames 6 tiles wide (room for its shadow to fall east) and 5
# tall, the 3x3 footprint's centre 1 tile below the frame's centre.
WINNOWER_W, WINNOWER_H, WINNOWER_GROUND = 6, 5, 3.5

PLATFORM_TOP = 0.5   # the brick platform's height, tiles
BLADE_REACH = 1.18   # from the hub to a blade's tip
BLADE_Z = 0.56       # the blades' height, just over the dust bed

def blade_turn(frame):
    """The sweeper's angle: two blades, so half a turn makes the loop."""
    return math.pi * frame / FRAMES

def winnower_scene(frame):
    """A low brick platform round a bed of dust, a two-bladed steel sweeper
    turning over it on an iron post, driven by a cup rotor in the wind on top."""
    scene = render3d.Scene()
    brick, brick_dark, mortar = (166, 82, 56), (140, 66, 44), (190, 176, 150)
    coping, paving, dust = (184, 100, 72), (172, 90, 62), (176, 170, 156)
    iron, steel, steel_edge, brass = (98, 96, 94), (172, 176, 184), (212, 218, 226), (206, 166, 72)
    top = PLATFORM_TOP

    # The platform, in courses of brick, its joints staggered, on the faces
    # the camera sees.
    scene.box(-1.45, 1.45, -1.45, 1.45, 0, top, brick)
    courses = 4
    height = top / courses
    for k in range(courses):
        z = k * height
        for face in ("south", "east", "west"):
            if face == "south":
                scene.box(-1.45, 1.45, 1.45, 1.462, z, z + 0.015, mortar)
            elif face == "east":
                scene.box(1.45, 1.462, -1.45, 1.45, z, z + 0.015, mortar)
            else:
                scene.box(-1.462, -1.45, -1.45, 1.45, z, z + 0.015, mortar)
            offset = 0.18 if k % 2 else 0.0
            for j in range(9):
                s = -1.45 + offset + j * 0.36
                if -1.43 < s < 1.43:
                    if face == "south":
                        scene.box(s - 0.008, s + 0.008, 1.45, 1.462, z, z + height, mortar)
                    elif face == "east":
                        scene.box(1.45, 1.462, s - 0.008, s + 0.008, z, z + height, mortar)
                    else:
                        scene.box(-1.462, -1.45, s - 0.008, s + 0.008, z, z + height, mortar)
        # A few darker bricks so the wall isn't flat.
        for j in range(0, 8, 3):
            s = -1.27 + ((k * 5 + j) % 8) * 0.36
            if s + 0.34 < 1.45:
                scene.box(s, s + 0.34, 1.452, 1.456, z + 0.02, z + height - 0.005, brick_dark)
    # The top paved in brick, in rows with staggered joints; a round pit of
    # dust in the middle, kerbed with bricks on edge, for the blades to sweep.
    scene.box(-1.45, 1.45, -1.45, 1.45, top, top + 0.04, paving)
    pave = top + 0.04
    rows = 12
    for r in range(rows + 1):
        v = -1.45 + r * 2.9 / rows
        scene.box(-1.45, 1.45, v - 0.007, v + 0.007, pave, pave + 0.004, mortar)
        if r < rows:
            offset = 0.24 if r % 2 else 0.0
            for j in range(8):
                u = -1.45 + offset + j * 0.48
                if -1.44 < u < 1.44:
                    scene.box(u - 0.007, u + 0.007, v, v + 2.9 / rows, pave, pave + 0.004, mortar)
    pit = 1.26
    scene.cylinder(0, 0, pit, pave, pave + 0.008, dust, sides=40)
    scene.ring(0, 0, pit + 0.08, pit, top, pave + 0.06, coping, sides=40,
               top=lambda i: coping if i % 2 else brick_dark)

    # The post and its gear box.
    scene.cylinder(0, 0, 0.2, top, top + 0.12, iron, sides=20)
    scene.ring(0, 0, 0.21, 0.2, top + 0.04, top + 0.08, brass, sides=20)
    scene.cylinder(0, 0, 0.09, top + 0.12, 1.75, iron, sides=14)

    # Two steel blades, each an arm with a scraper plate trailing it low over
    # the dust, sweeping it up into the wind.
    turn = blade_turn(frame)
    for k in range(2):
        a = turn + k * math.pi
        scene.beam(0, 0, a, 0.16, BLADE_REACH, 0.05, BLADE_Z + 0.04, BLADE_Z + 0.1, steel)
        scene.beam(0, 0, a - 0.13, 0.42, BLADE_REACH, 0.018, top + 0.02, BLADE_Z + 0.16, steel_edge)
        scene.strut((0.16 * math.cos(a), 0.16 * math.sin(a), BLADE_Z + 0.07),
                    (0.05 * math.cos(a), 0.05 * math.sin(a), 1.05), 0.022, steel)

    # The cup rotor up top: three arms, a cup at each end, turning in the wind
    # (a third of a turn makes the loop).
    spin = 2 * math.pi / 3 * frame / FRAMES
    z = 1.75
    scene.cylinder(0, 0, 0.07, z - 0.03, z + 0.05, brass, sides=12)
    for k in range(3):
        a = spin + k * 2 * math.pi / 3
        cu, cv = 0.42 * math.cos(a), 0.42 * math.sin(a)
        scene.strut((0, 0, z), (cu, cv, z), 0.018, iron)
        scene.cylinder(cu, cv, 0.09, z - 0.07, z + 0.07, steel_edge, sides=12, top=steel)
    return scene

def winnower_frame(frame):
    image = render3d.render(winnower_scene(frame), WINNOWER_W, WINNOWER_H, WINNOWER_GROUND)
    # Puffs of dust kicked up at the blade tips, rising and drifting east as
    # they thin out; drawn over the model (the renderer has nothing
    # see-through). Each puff is followed from where a tip was when it rose,
    # so the loop (half a turn) meets itself.
    dust = Image.new("RGBA", image.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(dust)
    ages = 6
    puffs = []
    for j in range(ages):
        t = (j + frame / FRAMES) / ages
        born = blade_turn(frame) - t * ages * math.pi
        for k in range(2):
            a = born + k * math.pi
            u = BLADE_REACH * 0.9 * math.cos(a) + t * 1.5
            v = BLADE_REACH * 0.9 * math.sin(a) - t * 0.4
            z = BLADE_Z + 0.08 + t * 2.2
            puffs.append((t, u, v, z))
    # Farthest back first.
    for t, u, v, z in sorted(puffs, key=lambda p: p[2]):
        x = (u + WINNOWER_W / 2) * TILE
        y = (v - z * render3d.RISE + WINNOWER_GROUND) * TILE
        r = (0.14 + t * 0.42) * TILE
        alpha = int(235 * (1 - t) ** 1.1)
        d.ellipse([x - r, y - r * 0.75, x + r, y + r * 0.75], fill=(170, 162, 146, alpha))
        d.ellipse([x - r * 0.8, y - r * 0.8, x + r * 0.5, y + r * 0.35], fill=(214, 208, 194, int(alpha * 0.9)))
        d.ellipse([x - r * 0.6, y - r * 0.7, x + r * 0.05, y - r * 0.1], fill=(240, 236, 226, int(alpha * 0.8)))
    image.alpha_composite(dust)
    return image

def sheet_of(frames):
    w, h = frames[0].size
    sheet = Image.new("RGBA", (w * FRAMES, h), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        sheet.paste(f, (w * i, 0))
    return sheet

winnower_frames = [winnower_frame(f) for f in range(FRAMES)]
sheet_of(winnower_frames).save(f"{out}/electric-duster.png", optimize=True)
render3d.shadow(winnower_scene(0), WINNOWER_W, WINNOWER_H, WINNOWER_GROUND).save(f"{out}/electric-duster-shadow.png",
                                                                               optimize=True)
render3d.icon(winnower_frames[0]).save(
    f"{out}/electric-duster-icon.png", optimize=True)
