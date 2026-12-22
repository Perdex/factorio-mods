"""Render the air handling buildings with render3d.py:

  air-pump.png (+ -shadow, -icon)       2x2: an electric fan under a
                                        grilled intake cowl, its motor
                                        beside it, the air piped out north
  air-exchanger.png (+ -shadow, -icon)  2x2: two filter drums between an
                                        inlet (north) and an outlet (south),
                                        a gauge between them
  air-discharge.png (+ -shadow, -icon)  1x1: a short stack with a rain cap

Frames are the footprint plus a tile all round (so 4x4 and 3x3 tiles), the
footprint 0.5 tiles below the frame centre; shadows a tile wider.

Usage: python3 air_gfx.py <output-dir>
"""
import math
import sys

import render3d

STEEL, STEEL_DARK = (128, 132, 138), (78, 82, 88)
BLUE, BLUE_DARK = (86, 132, 176), (52, 86, 120)
BROWN, BROWN_DARK = (128, 100, 70), (86, 66, 46)
GRILLE = (34, 34, 36)
BRASS = (206, 166, 72)
PIPE = (70, 72, 76)


def base(scene, half):
    scene.box(-half, half, -half, half, 0, 0.1, STEEL_DARK)
    for u in (-half + 0.1, half - 0.1):
        for v in (-half + 0.1, half - 0.1):
            scene.cylinder(u, v, 0.03, 0.1, 0.14, BRASS, sides=8)


def pump():
    scene = render3d.Scene()
    base(scene, 0.95)
    # The fan housing and its grilled intake, under a cowl.
    scene.cylinder(0.15, 0.15, 0.62, 0.1, 0.75, BLUE, sides=28)
    scene.cylinder(0.15, 0.15, 0.55, 0.75, 0.8, GRILLE, sides=28)
    for k in range(8):
        a = math.pi * k / 4 + 0.3
        scene.beam(0.15, 0.15, a, 0.08, 0.5, 0.03, 0.8, 0.83, STEEL)
    scene.cylinder(0.15, 0.15, 0.1, 0.8, 0.9, BRASS, sides=12)
    # The motor, and the outlet pipe north.
    scene.box(-0.9, -0.45, -0.3, 0.6, 0.1, 0.55, BLUE_DARK)
    scene.lying_cylinder("u", (-0.68, 0.15, 0.35), 0.18, 0.22, STEEL, sides=14)
    scene.strut((-0.5, -0.5, 0.35), (-0.5, -1.0, 0.35), 0.13, PIPE)
    return scene


def exchanger():
    scene = render3d.Scene()
    base(scene, 0.95)
    scene.box(-0.85, 0.85, -0.85, 0.85, 0.1, 0.3, STEEL)
    for u, colour in ((-0.4, BLUE), (0.4, BROWN)):
        scene.cylinder(u, 0, 0.32, 0.3, 1.1, colour, sides=24)
        for z in (0.5, 0.8):
            scene.cylinder(u, 0, 0.34, z, z + 0.05, STEEL_DARK, sides=24)
        scene.cylinder(u, 0, 0.26, 1.1, 1.18, STEEL_DARK, sides=24)
    scene.strut((-0.4, 0, 0.95), (0.4, 0, 0.95), 0.07, PIPE)
    scene.cylinder(0, 0.55, 0.12, 0.3, 0.42, BRASS, sides=14, top=(236, 230, 206))
    # Inlet north (west tile), outlet south (east tile).
    scene.strut((-0.5, -0.3, 0.25), (-0.5, -1.0, 0.25), 0.13, PIPE)
    scene.strut((0.5, 0.3, 0.25), (0.5, 1.0, 0.25), 0.13, PIPE)
    return scene


def discharge():
    scene = render3d.Scene()
    base(scene, 0.45)
    scene.cylinder(0, 0, 0.2, 0.1, 1.3, BROWN_DARK, sides=18)
    for z in (0.5, 0.9):
        scene.cylinder(0, 0, 0.22, z, z + 0.05, STEEL, sides=18)
    scene.cylinder(0, 0, 0.16, 1.3, 1.36, GRILLE, sides=18)
    for k in range(3):
        a = 2 * math.pi * k / 3
        scene.strut((0.15 * math.cos(a), 0.15 * math.sin(a), 1.3), (0.15 * math.cos(a), 0.15 * math.sin(a), 1.5),
                    0.02, STEEL_DARK)
    scene.cylinder(0, 0, 0.3, 1.5, 1.56, STEEL, sides=18)
    return scene


def main():
    out = sys.argv[1]
    for name, scene, tiles in (("air-pump", pump(), 4), ("air-exchanger", exchanger(), 4),
                               ("air-discharge", discharge(), 3)):
        image = render3d.render(scene, tiles, tiles, tiles / 2 + 0.5)
        image.save(f"{out}/{name}.png", optimize=True)
        render3d.shadow(scene, tiles + 1, tiles, tiles / 2 + 0.5).save(f"{out}/{name}-shadow.png", optimize=True)
        render3d.icon(image).save(f"{out}/{name}-icon.png", optimize=True)


if __name__ == "__main__":
    main()
