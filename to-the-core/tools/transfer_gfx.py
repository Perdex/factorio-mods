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


def crossarm(scene, drop, brace_to, mast_v=0.0):
    """The crossarm and its insulators, `drop` tiles below the tall mast's;
    the braces meet the mast at height `brace_to`. `mast_v`: the mast set
    back behind the arm (north, away from the camera), a standoff between."""
    arm = 3.8 - drop
    scene.strut((-0.45, 0, arm), (0.65, 0, arm), 0.05, IRON_DARK)
    if mast_v:
        scene.strut((0, mast_v, arm), (0, 0, arm), 0.04, IRON_DARK)
    scene.strut((-0.3, 0, arm), (0, mast_v, brace_to), 0.03, IRON_DARK)
    scene.strut((0.5, 0, arm), (0, mast_v, brace_to), 0.03, IRON_DARK)
    scene.strut((0, mast_v, 4.1 - drop), (0.2, 0, 4.25 - drop), 0.04, IRON_DARK)
    # Insulators: ceramic bells with brass caps, a wire on each cap.
    for u, v, z in INSULATORS.values():
        z -= drop
        scene.cylinder(u, v, 0.07, z - 0.25, z - 0.05, CERAMIC, sides=10)
        scene.cylinder(u, v, 0.05, z - 0.05, z, BRASS, sides=10)


def arrow(scene, face, tip, base, tail, half):
    """A dark arrow on a face south at `face`, from `tail` to `tip` (heights)."""
    ink = (16, 40, 72)
    scene.quad((-half, face, base), (half, face, base), (0, face, tip), (0, face, tip), ink, glow=True)
    scene.quad((-half / 3, face, base), (half / 3, face, base), (half / 3, face, tail), (-half / 3, face, tail),
               ink, glow=True)


def standing_pole(drop):
    """The top pole, standing on its floor, the arrow on its indicator
    pointing down to the floor below. `drop`: how much shorter than the
    tall mast (3 brass-banded sections) it is, in tiles; 2 leaves one."""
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
    arrow(scene, 0.412, 0.12, 0.23, 0.34, 0.12)
    scene.cylinder(0.24, 0.22, 0.07, 0, 0.42, COPPER, sides=10)
    # The mast, brass-banded, and the crossarm.
    scene.cylinder(0, 0, 0.09, 0.48, 4.1 - drop, IRON, sides=12)
    for z in (1.2, 2.2, 3.2):
        if z + 0.06 < 3.3 - drop:
            scene.cylinder(0, 0, 0.11, z, z + 0.06, BRASS, sides=12)
    crossarm(scene, drop, 3.3 - drop)
    return scene


# The hanging mast: a short stub down from the ceiling to a junction box just
# under the crossarm, set back behind the insulators so the wires run in
# front of it.
HANG_TOP, BOX_BOTTOM, BOX_TOP, MAST_V = 4.9, 2.6, 3.1, -0.3


def hanging_pole():
    """The bottom pole, hanging from the ceiling of its floor: nothing reaches
    the ground. Its wires are where the tall mast's are; the arrow on the
    junction box under it points up to the floor above."""
    scene = render3d.Scene()
    m = MAST_V
    scene.cylinder(0, m, 0.09, BOX_TOP, HANG_TOP, IRON, sides=12)
    # A brass cap rounding off its top.
    scene.cylinder(0, m, 0.11, HANG_TOP - 0.06, HANG_TOP + 0.02, BRASS, sides=12)
    scene.cylinder(0, m, 0.07, HANG_TOP + 0.02, HANG_TOP + 0.06, BRASS, sides=12)
    scene.box(-0.17, 0.17, m - 0.17, m + 0.17, BOX_BOTTOM, BOX_TOP, IRON_PLATE)
    scene.box(-0.19, 0.19, m - 0.19, m + 0.19, BOX_BOTTOM, BOX_BOTTOM + 0.03, BRASS_DARK)
    # A sloped lid up to the mast, catching the light under its shade.
    low, high = [(-0.17, -0.17), (0.17, -0.17), (0.17, 0.17), (-0.17, 0.17)], 0.08
    for i in range(4):
        (u0, v0), (u1, v1) = low[i], low[(i + 1) % 4]
        scene.quad((u0, m + v0, BOX_TOP), (u1, m + v1, BOX_TOP),
                   (u1 / 0.17 * high, m + v1 / 0.17 * high, BOX_TOP + 0.12),
                   (u0 / 0.17 * high, m + v0 / 0.17 * high, BOX_TOP + 0.12), BRASS_DARK)
    scene.box(-0.11, 0.11, m + 0.17, m + 0.19, BOX_BOTTOM + 0.06, BOX_TOP - 0.08, (120, 200, 255), glow=True)
    arrow(scene, m + 0.192, 2.98, 2.86, 2.72, 0.08)
    crossarm(scene, 0, 3.3, m)
    return scene


STANDING_DROP = 2.0
top_pole, bottom_pole = standing_pole(STANDING_DROP), hanging_pole()
render3d.render(top_pole, POLE_W, POLE_H, POLE_GROUND).save(f"{out}/power-connector-top.png", optimize=True)
render3d.render(bottom_pole, POLE_W, POLE_H, POLE_GROUND).save(f"{out}/power-connector-bottom.png", optimize=True)
render3d.shadow(top_pole, SHADOW_W, SHADOW_H, SHADOW_GROUND).save(f"{out}/power-connector-top-shadow.png",
                                                                  optimize=True)
render3d.shadow(bottom_pole, SHADOW_W, SHADOW_H, SHADOW_GROUND).save(
    f"{out}/power-connector-bottom-shadow.png", optimize=True)
# The icon keeps the tall mast.
render3d.icon(render3d.render(standing_pole(0), POLE_W, POLE_H, POLE_GROUND)).save(
    f"{out}/power-connector-icon.png", optimize=True)
east, south = -render3d.SUN[0] / render3d.SUN[2], -render3d.SUN[1] / render3d.SUN[2]
for name, drop in (("top", STANDING_DROP), ("bottom", 0)):
    print(name)
    for colour, (u, v, z) in INSULATORS.items():
        z -= drop
        print(f"  {colour}: wire {{{u:.3f}, {v - z * render3d.RISE:.3f}}}, shadow "
              f"{{{u + east * z:.3f}, {v + south * z:.3f}}}")
