"""Render the transfer entities between floors (1x1 tile each).

Outputs into <out>:
  downpipe-top.png / downpipe-bottom.png            128x128, and -shadow.png
                                                    (the floor pipe's ends)
  power-connector-top.png / -bottom.png             128x384 (2x6 tiles; tile
                                                    centre 2.5 tiles below
                                                    the frame's), the arrow on
                                                    the indicator down / up,
                                                    and
  power-connector-shadow.png                        512x256 (8x4 tiles; tile
                                                    centre 1 tile below the
                                                    frame's)
  power-connector-icon.png                          64x64
The pipe ends are modelled with render3d.py, in the tunnel bores' brass and
copper, on a 2-tile frame centred on their tile. Each stands on an iron block
as high as the base game's pipes, which run into its sides (the stubs are
the base pipe sprites, cropped in prototypes/transfer.lua).
The pipe down's top end sits on the upper floor and swallows fluid; its
bottom end hangs out of the ceiling of the floor below. The pipe from below
uses the same shapes with the arrows turned around. Belt ends use the base
game's underground belt sprites. The power connector is modelled the same
way; its wire points are printed for prototypes/transfer.lua.

Usage: python3 transfer_gfx.py <output-dir>
"""
import math
import sys

from PIL import Image, ImageDraw

import render3d

out = sys.argv[1]
SS = 4
C = 96 * SS          # canvas
T = 64 * SS          # one tile
O = (C - T) / 2      # tile origin inside the canvas


def p(x, y):
    """Tile-local fractions (0..1) to supersampled canvas pixels."""
    return (O + x * T, O + y * T)


def box(x0, y0, x1, y1):
    return [p(x0, y0), p(x1, y1)]


def finish(img, size=96):
    return img.resize((size, size), Image.LANCZOS)


# --- pipe ends, modelled with render3d.py --------------------------------------

IRON, IRON_DARK, IRON_PLATE = (62, 60, 58), (46, 44, 42), (96, 94, 92)
COPPER, COPPER_DARK = (186, 112, 58), (140, 80, 40)
BRASS, BRASS_DARK = (206, 166, 72), (150, 116, 46)
COOLANT_GLOW = (110, 200, 235)
PIPE_FRAME = 2  # tiles: the tile and half a tile round it, room to rise


def arrow(scene, z, size=1.0):
    """A brass plate lying flat at height z: a double-headed arrow, north and
    south, as fluid goes both ways through the floor pipe."""
    half, stem = 0.11 * size, 0.04 * size
    for sign in (-1, 1):
        tip, base = 0.22 * sign * size, 0.07 * sign * size
        scene.quad((-half, base, z), (half, base, z), (0, tip, z), (0, tip, z), BRASS)
    scene.quad((-stem, -0.07 * size, z), (stem, -0.07 * size, z), (stem, 0.07 * size, z), (-stem, 0.07 * size, z), BRASS)


# The junction block every pipe end is built on: as high as the base game's
# pipes, so that their stubs (prototypes/transfer.lua crops them from the
# base pipe sprites, drawn behind the block) run into its sides.
BLOCK = 0.36   # half its width, tiles
BLOCK_TOP = 0.42


def block(scene):
    """A riveted iron block, brass bolts at its top corners."""
    scene.box(-BLOCK, BLOCK, -BLOCK, BLOCK, 0, BLOCK_TOP, IRON_PLATE)
    scene.box(-BLOCK - 0.005, BLOCK + 0.005, -BLOCK - 0.005, BLOCK + 0.005, 0.3, 0.34, IRON_DARK)
    for u in (-0.28, 0.28):
        for v in (-0.28, 0.28):
            scene.cylinder(u, v, 0.035, BLOCK_TOP, BLOCK_TOP + 0.03, BRASS, sides=8)


def downpipe_top():
    """The top end, on the upper floor: a copper collar round a sight glass,
    the fluid glowing in it, and an arrow plate."""
    scene = render3d.Scene()
    block(scene)
    scene.ring(0, 0, 0.22, 0.15, BLOCK_TOP, 0.5, COPPER, sides=20)
    scene.cylinder(0, 0, 0.15, BLOCK_TOP, 0.46, COOLANT_GLOW, sides=20, glow=True)
    arrow(scene, 0.465, size=0.6)
    return scene


def downpipe_bottom():
    """The bottom end, on the floor below: a copper pipe out of the ceiling
    (above the frame) into a valve body on the block, with a sight tube."""
    scene = render3d.Scene()
    block(scene)
    top = BLOCK_TOP + 0.2
    scene.cylinder(0, 0, 0.2, BLOCK_TOP, top, COPPER, sides=20, top=IRON_DARK)
    scene.ring(0, 0, 0.22, 0.2, BLOCK_TOP + 0.08, BLOCK_TOP + 0.12, BRASS, sides=20)
    # The pipe from the ceiling, with a collar and a glowing sight tube.
    scene.cylinder(0, 0, 0.09, top, 1.8, COPPER, sides=14)
    scene.ring(0, 0, 0.12, 0.09, top + 0.13, top + 0.18, BRASS, sides=14)
    scene.box(-0.03, 0.03, 0.08, 0.1, top + 0.23, top + 0.53, COOLANT_GLOW, glow=True)
    arrow(scene, top + 0.005, size=0.8)
    return scene


def save_pipe(name, scene):
    render3d.render(scene, PIPE_FRAME, PIPE_FRAME, PIPE_FRAME / 2).save(f"{out}/{name}.png", optimize=True)
    render3d.shadow(scene, PIPE_FRAME, PIPE_FRAME, PIPE_FRAME / 2).save(f"{out}/{name}-shadow.png", optimize=True)


save_pipe("downpipe-top", downpipe_top())
save_pipe("downpipe-bottom", downpipe_bottom())


# --- power connector, modelled with render3d.py ----------------------------

# A tall mast: its insulators are where the wires attach. Kept in step with
# POWER_WIRES in prototypes/transfer.lua (screen offsets from the pole's tile
# centre, in tiles: (u, v - z * RISE), and the shadow's, where the sun casts
# it (printed below)).
POLE_W, POLE_H, POLE_GROUND = 2, 6, 5.5       # sprite frame, footprint centre
SHADOW_W, SHADOW_H, SHADOW_GROUND = 8, 4, 1   # shadow frame
INSULATORS = {"copper": (0.2, 0, 4.55), "red": (0.55, 0, 4.0), "green": (-0.35, 0, 4.0)}
CERAMIC = (232, 226, 210)


def power_pole(up):
    """`up`: the bottom pole, its indicator's arrow pointing up to the floor
    above; else the top one, pointing down."""
    scene = render3d.Scene()
    # The base, where the power goes through the floor: riveted iron, a copper
    # cable trunk into the ground, a glowing indicator.
    scene.box(-0.38, 0.38, -0.38, 0.38, 0, 0.42, IRON_PLATE)
    scene.box(-0.4, 0.4, -0.4, 0.4, 0.42, 0.45, BRASS_DARK)
    scene.box(-0.34, 0.34, -0.34, 0.34, 0.45, 0.48, IRON_PLATE)
    for u in (-0.3, 0.3):
        for v in (-0.3, 0.3):
            scene.cylinder(u, v, 0.03, 0.48, 0.51, BRASS, sides=8)
    scene.box(-0.17, 0.17, 0.38, 0.41, 0.08, 0.38, (120, 200, 255), glow=True)
    # A dark arrow on it, toward the floor the other pole stands on.
    face, ink = 0.412, (16, 40, 72)
    tip, base, tail = (0.34, 0.23, 0.12) if up else (0.12, 0.23, 0.34)
    scene.quad((-0.12, face, base), (0.12, face, base), (0, face, tip), (0, face, tip), ink, glow=True)
    scene.quad((-0.04, face, base), (0.04, face, base), (0.04, face, tail), (-0.04, face, tail), ink, glow=True)
    scene.cylinder(0.24, 0.22, 0.07, 0, 0.42, COPPER, sides=10)
    # The mast, brass-banded, and the crossarm.
    scene.cylinder(0, 0, 0.09, 0.48, 4.1, IRON, sides=12)
    for z in (1.2, 2.2, 3.2):
        scene.cylinder(0, 0, 0.11, z, z + 0.06, BRASS, sides=12)
    scene.strut((-0.45, 0, 3.8), (0.65, 0, 3.8), 0.05, IRON_DARK)
    scene.strut((-0.3, 0, 3.8), (0, 0, 3.3), 0.03, IRON_DARK)
    scene.strut((0.5, 0, 3.8), (0, 0, 3.3), 0.03, IRON_DARK)
    scene.strut((0, 0, 4.1), (0.2, 0, 4.25), 0.04, IRON_DARK)
    # Insulators: ceramic bells with brass caps, a wire on each cap.
    for u, v, z in INSULATORS.values():
        scene.cylinder(u, v, 0.07, z - 0.25, z - 0.05, CERAMIC, sides=10)
        scene.cylinder(u, v, 0.05, z - 0.05, z, BRASS, sides=10)
    return scene


top_pole, bottom_pole = power_pole(up=False), power_pole(up=True)
render3d.render(top_pole, POLE_W, POLE_H, POLE_GROUND).save(f"{out}/power-connector-top.png", optimize=True)
render3d.render(bottom_pole, POLE_W, POLE_H, POLE_GROUND).save(f"{out}/power-connector-bottom.png", optimize=True)
render3d.shadow(top_pole, SHADOW_W, SHADOW_H, SHADOW_GROUND).save(f"{out}/power-connector-shadow.png",
                                                                  optimize=True)
render3d.icon(render3d.render(top_pole, POLE_W, POLE_H, POLE_GROUND)).save(f"{out}/power-connector-icon.png",
                                                                           optimize=True)
east, south = -render3d.SUN[0] / render3d.SUN[2], -render3d.SUN[1] / render3d.SUN[2]
for colour, (u, v, z) in INSULATORS.items():
    print(f"{colour}: wire {{{u:.3f}, {v - z * render3d.RISE:.3f}}}, shadow "
          f"{{{u + east * z:.3f}, {v + south * z:.3f}}}")
