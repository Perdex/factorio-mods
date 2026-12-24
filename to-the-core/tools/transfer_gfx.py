"""Render the transfer entities between floors (1x1 tile each). The floor
pipe's top end is the base game's pipe-to-ground and its bottom end is
rendered in Blender (tools/blender/floor_pipe.py), not here.

Outputs into <out>:
  power-connector-top.png / -bottom.png             128x384 (2x6 tiles; tile
                                                    centre 2.5 tiles below
                                                    the frame's), the arrow on
                                                    the indicator down / up,
                                                    and
  power-connector-shadow.png                        512x256 (8x4 tiles; tile
                                                    centre 1 tile below the
                                                    frame's)
  power-connector-icon.png                          64x64
Belt ends use the base game's underground belt sprites. The power connector
is modelled with render3d.py; its wire points are printed for
prototypes/transfer.lua.

Usage: python3 transfer_gfx.py <output-dir>
"""
import sys

import render3d

out = sys.argv[1]


# --- colours ------------------------------------------------------------------

IRON, IRON_DARK, IRON_PLATE = (62, 60, 58), (46, 44, 42), (96, 94, 92)
COPPER = (186, 112, 58)
BRASS, BRASS_DARK = (206, 166, 72), (150, 116, 46)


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
