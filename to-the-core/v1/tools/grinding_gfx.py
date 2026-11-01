"""Render the grinder (2x2) and the winnower (3x3), 8-frame animations.

The grinder comes from the shared 3D renderer (render3d.py); the winnower is
still drawn by hand in the game's 3/4 view at 4x supersampling. 64 px per tile
(scale 0.5). Outputs into <out>:
  grinder.png          8 frames of 256x256 (4x4 tiles; footprint centre 0.5
                       tiles below the frame centre)
  grinder-shadow.png   1 frame of 256x256, same layout
  grinder-icon.png     64x64
  winnower.png         8 frames of 256x320 (4x5 tiles; footprint centre 0.5
                       tiles below the frame centre)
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


def grinder_scene(frame):
    """An open brick tub with a millstone turning inside: what it grinds stays
    in there."""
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
    # Firebox at the front, its fire flickering, and a chimney at the back.
    scene.box(-0.34, 0.34, 0.66, 0.95, 0.12, 0.42, dark_brick)
    scene.box(-0.22, 0.22, 0.94, 0.955, 0.16, 0.36, (34, 30, 28))
    flicker = 0.85 + 0.15 * math.sin(2 * math.pi * frame / FRAMES)
    scene.box(-0.17, 0.17, 0.95, 0.96, 0.18, 0.32, (255 * flicker, 150 * flicker, 50 * flicker), glow=True)
    scene.cylinder(0.74, -0.74, 0.1, 0.12, 0.92, (70, 68, 66), sides=12, top=(30, 28, 26))
    return scene


def winnower_frame(frame):
    W, H = 4, 5
    img = Image.new("RGBA", (W * TILE * SS, H * TILE * SS), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    P = projector(2, 3)
    # slatted timber tower
    top = 2.1
    d.polygon([P(-1.3, 1.3, top), P(1.3, 1.3, top), P(1.3, 1.3, 0), P(-1.3, 1.3, 0)], fill=(140, 98, 56), outline=(60, 40, 20))
    for k in range(8):
        z = 0.25 + k * 0.23
        d.line([P(-1.3, 1.3, z), P(1.3, 1.3, z)], fill=(70, 46, 24), width=SS * 3)
    # pyramid roof: back, sides, front
    apex = P(0, 0, top + 0.8)
    corners = {
        "nw": P(-1.45, -1.45, top), "ne": P(1.45, -1.45, top),
        "se": P(1.45, 1.45, top), "sw": P(-1.45, 1.45, top)
    }
    for a, b, shade in (("nw", "ne", (86, 58, 32)), ("ne", "se", (104, 70, 38)),
                        ("sw", "nw", (118, 80, 44)), ("sw", "se", (138, 94, 52))):
        d.polygon([corners[a], corners[b], apex], fill=shade, outline=(50, 32, 16))
    # sails on the front, turning in the wind
    hub = P(0, 1.35, 1.2)
    for k in range(4):
        a = 2 * math.pi * (k / 4 + frame / (FRAMES * 4))
        tip = (hub[0] + 1.0 * TILE * SS * math.cos(a), hub[1] + 1.0 * TILE * SS * math.sin(a))
        side = (math.cos(a + math.pi / 2), math.sin(a + math.pi / 2))
        w = 0.18 * TILE * SS
        d.polygon([(hub[0] + side[0] * w * 0.3, hub[1] + side[1] * w * 0.3), (tip[0] + side[0] * w, tip[1] + side[1] * w),
                   (tip[0], tip[1]), (hub[0], hub[1])], fill=(226, 214, 186), outline=(90, 76, 56))
        d.line([hub, tip], fill=(80, 56, 30), width=SS * 3)
    d.ellipse([hub[0] - SS * 10, hub[1] - SS * 10, hub[0] + SS * 10, hub[1] + SS * 10], fill=(60, 44, 28))
    # dust blowing off the top, drifting east
    for k in range(6):
        t = ((frame / FRAMES) + k / 6) % 1
        x, z = 0.3 + t * 1.5, top + 0.6 + t * 0.3
        r = 0.12 + t * 0.2
        c = P(x, -0.2, z)
        alpha = int(150 * (1 - t))
        d.ellipse([c[0] - r * TILE * SS, c[1] - r * TILE * SS * 0.7, c[0] + r * TILE * SS, c[1] + r * TILE * SS * 0.7],
                  fill=(214, 206, 190, alpha))
    return img.resize((W * TILE, H * TILE), Image.LANCZOS)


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

winnower_frames = [winnower_frame(f) for f in range(FRAMES)]
sheet_of(winnower_frames).save(f"{out}/winnower.png", optimize=True)
w, h = winnower_frames[0].size
side = min(w, h)
winnower_frames[0].crop((0, h - side, side, h)).resize((64, 64), Image.LANCZOS).save(f"{out}/winnower-icon.png", optimize=True)
