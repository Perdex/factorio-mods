"""Render the grinder (2x2) and the winnower (3x3, a brick platform with a
sweeper), 8-frame animations, with
the shared 3D renderer (render3d.py). 64 px per tile
(scale 0.5). Outputs into <out>:
  grinder.png          8 frames of 256x256 (4x4 tiles; footprint centre 0.5
                       tiles below the frame centre)
  grinder-shadow.png   1 frame of 256x256, same layout
  grinder-icon.png     64x64
  electric-grinder.png, electric-grinder-shadow.png, electric-grinder-icon.png
                       the same, with a motor for the firebox
  winnower.png         8 frames of 384x320 (6x5 tiles; footprint centre 1
                       tile below the frame centre)
  winnower-shadow.png  1 frame of 384x320, same layout
  winnower-icon.png    64x64
  oil-separator.png, oil-separator-shadow.png, oil-separator-icon.png
                       the same layout as the winnower's: a settling tank
                       with a stirrer, its oil pipe to the north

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


def grinder_scene(frame, electric=False):
    """An open brick tub with a millstone turning inside: what it grinds stays
    in there. Burning fuel in a firebox, or (`electric`) driven by a
    copper-wound motor."""
    scene = render3d.Scene()
    brick, dark_brick, iron = (160, 84, 56), (112, 58, 40), (84, 86, 92)
    stone, groove = (168, 162, 150), (120, 114, 104)
    # Stone footing, the tub (eight-sided, so it sits square on the footprint)
    # and an iron band round it.
    scene.box(-0.95, 0.95, -0.95, 0.95, 0, 0.12, (116, 112, 106))
    turn = math.pi / 8
    scene.ring(0, 0, 0.93, 0.76, 0.12, 0.56, brick, sides=8, turn=turn, top=dark_brick)
    scene.ring(0, 0, 0.945, 0.76, 0.38, 0.44, iron, sides=8, turn=turn)
    scene.cylinder(0, 0, 0.76, 0.12, 0.3, (58, 54, 50))
    # The runner stone, its grooves showing it turn. Both patterns repeat every
    # quarter turn, which the 8 frames make up.
    angle = math.pi / 2 * frame / FRAMES
    scene.cylinder(0, 0, 0.68, 0.3, 0.47, (138, 132, 122), sides=24, turn=angle,
                   top=lambda side: stone if side % 2 else groove)
    scene.cylinder(0, 0, 0.09, 0.47, 0.76, iron, sides=12)
    for arm in range(4):
        scene.beam(0, 0, angle + arm * math.pi / 2, 0.05, 0.6, 0.06, 0.55, 0.63, (132, 92, 54))
    if electric:
        # The motor at the front: copper windings between brass caps, a
        # glowing valve, a cable trunk going off at the back.
        copper, copper_dark, brass = (186, 112, 58), (140, 80, 40), (206, 166, 72)
        for k in range(4):
            u = -0.3 + k * 0.15 + 0.075
            scene.lying_cylinder("u", (u, 0.8, 0.3), 0.13, 0.07, copper if k % 2 else copper_dark, sides=14)
        for u in (-0.33, 0.33):
            scene.lying_cylinder("u", (u, 0.8, 0.3), 0.15, 0.03, brass, sides=14)
        glow = 0.85 + 0.15 * math.sin(2 * math.pi * frame / FRAMES)
        scene.cylinder(0, 0.8, 0.04, 0.43, 0.55, (110 * glow, 220 * glow, 255 * glow), sides=10, glow=True)
        scene.cylinder(0, 0.8, 0.06, 0.4, 0.44, brass, sides=10)
        scene.cylinder(0.74, -0.74, 0.07, 0.12, 0.5, copper, sides=10, top=copper_dark)
        return scene
    # Firebox at the front, its fire flickering, and a chimney at the back.
    scene.box(-0.34, 0.34, 0.66, 0.95, 0.12, 0.42, dark_brick)
    scene.box(-0.22, 0.22, 0.94, 0.955, 0.16, 0.36, (34, 30, 28))
    flicker = 0.85 + 0.15 * math.sin(2 * math.pi * frame / FRAMES)
    scene.box(-0.17, 0.17, 0.95, 0.96, 0.18, 0.32, (255 * flicker, 150 * flicker, 50 * flicker), glow=True)
    scene.cylinder(0.74, -0.74, 0.1, 0.12, 0.92, (70, 68, 66), sides=12, top=(30, 28, 26))
    return scene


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


def separator_scene(frame):
    """The oil separator: a riveted iron base with a hopper for oil sand at
    the back, a tall settling tank with a stirrer turning on top, a sight
    glass showing the crude oil, and the oil pipe going out to the north
    (where the fluid connection is)."""
    scene = render3d.Scene()
    iron, iron_dark, plate = (98, 96, 94), (58, 56, 54), (124, 122, 118)
    brass, brass_dark = (206, 166, 72), (150, 116, 46)
    steel = (178, 184, 192)
    # Base, with a brass rim and rivets.
    scene.box(-1.42, 1.42, -1.42, 1.42, 0, 0.22, plate)
    for u0, u1, v0, v1 in ((-1.42, 1.42, -1.42, -1.34), (-1.42, 1.42, 1.34, 1.42),
                           (-1.42, -1.34, -1.34, 1.34), (1.34, 1.42, -1.34, 1.34)):
        scene.box(u0, u1, v0, v1, 0.22, 0.26, brass_dark)
    for u in (-1.3, 1.3):
        for v in (-1.3, 1.3):
            scene.cylinder(u, v, 0.04, 0.22, 0.29, brass, sides=8)
    # The hopper: a funnel of iron on legs, oil sand in it.
    for u in (-1.2, -0.45):
        for v in (0.35, 1.1):
            scene.box(u - 0.05, u + 0.05, v - 0.05, v + 0.05, 0.22, 0.9, iron_dark)
    scene.block(-1.25, -0.4, 0.3, 1.15, 0.85, 1.35, 1.35, iron)
    scene.box(-1.15, -0.5, 0.4, 1.05, 1.35, 1.38, (52, 40, 30))
    # A chute from the hopper into the tank.
    scene.strut((-0.6, 0.6, 1.0), (0.0, 0.2, 1.5), 0.08, iron_dark)
    # The settling tank: steel, banded in brass.
    tank_u, tank_v = 0.45, -0.2
    scene.cylinder(tank_u, tank_v, 0.78, 0.22, 2.0, steel, sides=28)
    for z in (0.6, 1.2, 1.8):
        scene.cylinder(tank_u, tank_v, 0.8, z, z + 0.06, brass, sides=28)
    scene.cylinder(tank_u, tank_v, 0.7, 2.0, 2.18, iron, sides=28, top=iron_dark)
    # The sight glass on its front, dark with oil, a faint amber glow.
    scene.box(tank_u - 0.12, tank_u + 0.12, tank_v + 0.74, tank_v + 0.8, 0.45, 1.55, (70, 46, 20), glow=True)
    # The stirrer: a motor on the lid and its arms turning.
    scene.cylinder(tank_u, tank_v, 0.18, 2.18, 2.5, iron_dark, sides=14, top=brass_dark)
    turn = 2 * math.pi * frame / FRAMES
    for k in range(3):
        scene.beam(tank_u, tank_v, turn + k * 2 * math.pi / 3, 0.1, 0.55, 0.05, 2.5, 2.56, brass)
    # The oil pipe out to the north edge.
    scene.strut((tank_u, tank_v - 0.6, 0.6), (0, -1.5, 0.6), 0.13, (40, 36, 34))
    scene.box(-0.2, 0.2, -1.48, -1.36, 0.4, 0.8, brass_dark)
    return scene


def sheet_of(frames):
    w, h = frames[0].size
    sheet = Image.new("RGBA", (w * FRAMES, h), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        sheet.paste(f, (w * i, 0))
    return sheet


grinder_frames = [render3d.render(grinder_scene(f), 4, 4, 2.5) for f in range(FRAMES)]
sheet_of(grinder_frames).save(f"{out}/grinder.png", optimize=True)
render3d.shadow(grinder_scene(0), 4, 4, 2.5).save(f"{out}/grinder-shadow.png", optimize=True)
render3d.icon(grinder_frames[0]).save(f"{out}/grinder-icon.png", optimize=True)

electric_frames = [render3d.render(grinder_scene(f, electric=True), 4, 4, 2.5) for f in range(FRAMES)]
sheet_of(electric_frames).save(f"{out}/electric-grinder.png", optimize=True)
render3d.shadow(grinder_scene(0, electric=True), 4, 4, 2.5).save(f"{out}/electric-grinder-shadow.png", optimize=True)
render3d.icon(electric_frames[0]).save(f"{out}/electric-grinder-icon.png", optimize=True)

winnower_frames = [winnower_frame(f) for f in range(FRAMES)]
sheet_of(winnower_frames).save(f"{out}/winnower.png", optimize=True)
render3d.shadow(winnower_scene(0), WINNOWER_W, WINNOWER_H, WINNOWER_GROUND).save(f"{out}/winnower-shadow.png",
                                                                               optimize=True)
render3d.icon(winnower_frames[0]).save(
    f"{out}/winnower-icon.png", optimize=True)

separator_frames = [render3d.render(separator_scene(f), WINNOWER_W, WINNOWER_H, WINNOWER_GROUND)
                    for f in range(FRAMES)]
sheet_of(separator_frames).save(f"{out}/oil-separator.png", optimize=True)
render3d.shadow(separator_scene(0), WINNOWER_W, WINNOWER_H, WINNOWER_GROUND).save(
    f"{out}/oil-separator-shadow.png", optimize=True)
render3d.icon(separator_frames[0]).save(f"{out}/oil-separator-icon.png", optimize=True)
