"""Render the grinder (2x2) and the winnower (3x3), 8-frame animations, with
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


def winnower_scene(frame):
    """A planked timber tower on a stone footing, iron-strapped, under a
    pyramid roof; canvas sails on a brass hub turn in the wind on its south
    face."""
    scene = render3d.Scene()
    timber, seam, roof, roof_ridge = (140, 98, 56), (92, 62, 34), (110, 74, 40), (84, 56, 30)
    iron, brass, canvas = (62, 60, 58), (206, 166, 72), (214, 200, 168)
    scene.box(-1.45, 1.45, -1.45, 1.45, 0, 0.12, (116, 112, 106))
    top = 2.1
    scene.box(-1.25, 1.25, -1.25, 1.25, 0.12, top, timber)
    # Plank seams on the walls the camera sees, and iron straps up the corners.
    for k in range(8):
        z = 0.35 + k * 0.23
        scene.box(-1.25, 1.25, 1.25, 1.262, z, z + 0.02, seam)
        scene.box(1.25, 1.262, -1.25, 1.25, z, z + 0.02, seam)
        scene.box(-1.262, -1.25, -1.25, 1.25, z, z + 0.02, seam)
    for u in (-1.25, 1.25):
        for v in (-1.25, 1.25):
            scene.box(u - 0.07, u + 0.07, v - 0.07, v + 0.07, 0.12, top, iron)
    # The roof: four faces up to the apex, a lip all round.
    apex = (0, 0, top + 0.85)
    eaves = [(-1.45, -1.45, top), (1.45, -1.45, top), (1.45, 1.45, top), (-1.45, 1.45, top)]
    for i in range(4):
        a, b = eaves[i], eaves[(i + 1) % 4]
        scene.quad(a, b, apex, apex, roof if i % 2 else roof_ridge)
    scene.box(-1.45, 1.45, -1.45, 1.45, top - 0.06, top, roof_ridge)
    # Sails, turning in the plane of the south face; a quarter turn makes the
    # loop.
    # The sails lean back a little, as windmills' do, and catch the light.
    hub = (0, 1.42, 1.2)
    lean = math.radians(30)
    turn = math.pi / 2 * frame / FRAMES

    def sail_point(x, z, out=0.0):
        """A point (x across, z up) in the sails' leaning plane, `out` in
        front of it."""
        return (hub[0] + x, hub[1] - z * math.sin(lean) + out * math.cos(lean),
                hub[2] + z * math.cos(lean) + out * math.sin(lean))

    for k in range(4):
        a = turn + k * math.pi / 2
        c, s_ = math.cos(a), math.sin(a)

        def at(r, w):
            return sail_point(c * r - s_ * w, s_ * r + c * w, 0.02)

        # Canvas lets the light through: evenly lit, not shaded.
        scene.quad(at(0.2, 0), at(1.0, 0), at(1.0, 0.24), at(0.2, 0.1), canvas, glow=True)
        scene.strut(sail_point(0, 0, 0.03), sail_point(c * 1.02, s_ * 1.02, 0.03), 0.025, seam)
    scene.strut((0, 1.25, 1.2), sail_point(0, 0, 0.05), 0.05, iron)
    scene.cylinder(*sail_point(0, 0, 0.0)[:2], 0.1, hub[2] - 0.06, hub[2] + 0.06, brass, sides=14)
    return scene


def winnower_frame(frame):
    image = render3d.render(winnower_scene(frame), WINNOWER_W, WINNOWER_H, WINNOWER_GROUND)
    # Dust blowing off the top, drifting east, drawn over the model (the
    # renderer has nothing see-through).
    dust = Image.new("RGBA", image.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(dust)
    for k in range(6):
        t = ((frame / FRAMES) + k / 6) % 1
        u, v, z = 0.3 + t * 1.8, -0.2, 3.0 + t * 0.35
        x = (u + WINNOWER_W / 2) * TILE
        y = (v - z * render3d.RISE + WINNOWER_GROUND) * TILE
        r = (0.12 + t * 0.2) * TILE
        d.ellipse([x - r, y - r * 0.7, x + r, y + r * 0.7], fill=(214, 206, 190, int(150 * (1 - t))))
    image.alpha_composite(dust)
    return image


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
render3d.icon(render3d.render(winnower_scene(0), WINNOWER_W, WINNOWER_H, WINNOWER_GROUND)).save(
    f"{out}/winnower-icon.png", optimize=True)
