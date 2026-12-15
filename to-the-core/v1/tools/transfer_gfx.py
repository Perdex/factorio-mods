"""Render the one-way transfer entities between floors (1x1 tile each).

Outputs into <out>:
  downpipe-top.png / downpipe-bottom.png            128x128, and -shadow.png
  lift-pump-top.png / lift-pump-bottom.png          128x128, and -shadow.png
  power-connector.png                               128x384 (2x6 tiles; tile
                                                    centre 2.5 tiles below
                                                    the frame's), and
  power-connector-shadow.png                        512x256 (8x4 tiles; tile
                                                    centre 1 tile below the
                                                    frame's)
  power-connector-icon.png                          64x64
The pipe ends are modelled with render3d.py, in the tunnel bores' brass and
copper, on a 2-tile frame centred on their tile.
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


def arrow(scene, z, up, v=0.0, size=1.0):
    """A brass arrow plate, lying flat at height z, centred `v` south of the
    middle: pointing north for a pipe up, south for one down."""
    sign = -1 if up else 1
    tip, base, shaft = v + 0.2 * sign * size, v + 0.02 * sign * size, v - 0.14 * sign * size
    half, stem = 0.12 * size, 0.045 * size
    scene.quad((-half, base, z), (half, base, z), (0, tip, z), (0, tip, z), BRASS)
    scene.quad((-stem, shaft, z), (stem, shaft, z), (stem, base, z), (-stem, base, z), BRASS)


def flange(scene):
    """The fitting set in the floor: a riveted iron ring round a dark opening,
    brass bolts, a short collar."""
    scene.ring(0, 0, 0.44, 0.2, 0, 0.1, IRON_PLATE, sides=24)
    for k in range(8):
        a = 2 * math.pi * k / 8
        scene.cylinder(0.33 * math.cos(a), 0.33 * math.sin(a), 0.035, 0.1, 0.13, BRASS, sides=8)
    scene.ring(0, 0, 0.24, 0.17, 0.1, 0.2, COPPER, sides=20)
    scene.cylinder(0, 0, 0.17, 0, 0.02, (18, 15, 13), sides=20)


def downpipe_top(up=False):
    """The top end, on the upper floor: fluid goes down through it (or, for
    the pipe up, comes out of a pump dome on it)."""
    scene = render3d.Scene()
    flange(scene)
    if up:
        scene.cylinder(0, 0, 0.2, 0.2, 0.42, COPPER, sides=20, top=COPPER_DARK)
        scene.ring(0, 0, 0.215, 0.2, 0.28, 0.32, BRASS, sides=20)
        arrow(scene, 0.425, True)
    else:
        # A sight glass in the collar, the fluid glowing in it.
        scene.box(0.12, 0.2, 0.16, 0.2, 0.12, 0.18, COOLANT_GLOW, glow=True)
        scene.box(-0.1, 0.1, 0.26, 0.42, 0.1, 0.11, IRON_DARK)
        arrow(scene, 0.112, False, v=0.33, size=0.5)
    return scene


def downpipe_bottom(up=False):
    """The bottom end, on the floor below: a copper pipe out of the ceiling
    (above the frame) into a valve body on a floor plate, with a sight tube;
    for the pipe up, a pump with a brass flywheel."""
    scene = render3d.Scene()
    scene.box(-0.38, 0.38, -0.38, 0.38, 0, 0.06, IRON_PLATE)
    for u in (-0.3, 0.3):
        for v in (-0.3, 0.3):
            scene.cylinder(u, v, 0.03, 0.06, 0.08, BRASS, sides=8)
    scene.cylinder(0, 0, 0.22, 0.06, 0.42, COPPER, sides=20, top=IRON_DARK)
    scene.ring(0, 0, 0.24, 0.22, 0.2, 0.25, BRASS, sides=20)
    # The pipe from the ceiling, with a collar and a glowing sight tube.
    scene.cylinder(0, 0, 0.09, 0.42, 1.6, COPPER, sides=14)
    scene.ring(0, 0, 0.12, 0.09, 0.55, 0.6, BRASS, sides=14)
    scene.box(-0.03, 0.03, 0.08, 0.1, 0.65, 0.95, COOLANT_GLOW, glow=True)
    if up:
        scene.lying_cylinder("v", (0.3, 0.12, 0.3), 0.15, 0.03, BRASS, sides=14,
                             cap=lambda i: BRASS_DARK if i % 3 == 0 else BRASS)
        arrow(scene, 0.425, True)
    else:
        arrow(scene, 0.425, False)
    return scene


def save_pipe(name, scene):
    render3d.render(scene, PIPE_FRAME, PIPE_FRAME, PIPE_FRAME / 2).save(f"{out}/{name}.png", optimize=True)
    render3d.shadow(scene, PIPE_FRAME, PIPE_FRAME, PIPE_FRAME / 2).save(f"{out}/{name}-shadow.png", optimize=True)


save_pipe("downpipe-top", downpipe_top())
save_pipe("downpipe-bottom", downpipe_bottom())
save_pipe("lift-pump-top", downpipe_top(up=True))
save_pipe("lift-pump-bottom", downpipe_bottom(up=True))


# --- power connector, modelled with render3d.py ----------------------------

# A tall mast: its insulators are where the wires attach. Kept in step with
# POWER_WIRES in prototypes/transfer.lua (screen offsets from the pole's tile
# centre, in tiles: (u, v - z * RISE), and the shadow's (u + 0.649 z,
# v + 0.519 z)).
POLE_W, POLE_H, POLE_GROUND = 2, 6, 5.5       # sprite frame, footprint centre
SHADOW_W, SHADOW_H, SHADOW_GROUND = 8, 4, 1   # shadow frame
INSULATORS = {"copper": (0.2, 0, 4.55), "red": (0.55, 0, 4.0), "green": (-0.35, 0, 4.0)}
CERAMIC = (232, 226, 210)


def power_pole():
    scene = render3d.Scene()
    # The base, where the power goes through the floor: riveted iron, a copper
    # cable trunk into the ground, a glowing indicator.
    scene.box(-0.38, 0.38, -0.38, 0.38, 0, 0.42, IRON_PLATE)
    scene.box(-0.4, 0.4, -0.4, 0.4, 0.42, 0.45, BRASS_DARK)
    scene.box(-0.34, 0.34, -0.34, 0.34, 0.45, 0.48, IRON_PLATE)
    for u in (-0.3, 0.3):
        for v in (-0.3, 0.3):
            scene.cylinder(u, v, 0.03, 0.48, 0.51, BRASS, sides=8)
    scene.box(-0.12, 0.12, 0.38, 0.41, 0.18, 0.3, (120, 200, 255), glow=True)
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


pole = power_pole()
render3d.render(pole, POLE_W, POLE_H, POLE_GROUND).save(f"{out}/power-connector.png", optimize=True)
render3d.shadow(pole, SHADOW_W, SHADOW_H, SHADOW_GROUND).save(f"{out}/power-connector-shadow.png", optimize=True)
render3d.icon(render3d.render(pole, POLE_W, POLE_H, POLE_GROUND)).save(f"{out}/power-connector-icon.png",
                                                                       optimize=True)
for colour, (u, v, z) in INSULATORS.items():
    print(f"{colour}: wire {{{u:.3f}, {v - z * render3d.RISE:.3f}}}, shadow "
          f"{{{u + 0.649 * z:.3f}, {v + 0.519 * z:.3f}}}")
