"""Render the rotator with the shared 3D renderer (render3d.py), in the
tunnel bores' brass-and-copper style: a riveted iron base with a brass rim,
a copper turntable with brass arrows running round it both ways, a glowing
hub and a gauge. One frame of 128x128 px (2 tiles at scale 0.5): it looks
the same whichever way it's turned.

Outputs into <out>: rotator.png, rotator-shadow.png and rotator-icon.png
(64x64).

Usage: python3 rotator_gfx.py <output-dir>
(the sprites belong in mobile-platforms/src/graphics)
"""
import math
import sys

import render3d

IRON, IRON_DARK = (96, 94, 92), (62, 60, 58)
BRASS, BRASS_DARK = (206, 166, 72), (150, 116, 46)
COPPER, COPPER_DARK = (186, 112, 58), (140, 80, 40)


def model():
    scene = render3d.Scene()
    # Base: an iron plate with a brass rim and brass rivets at its corners.
    scene.box(-0.46, 0.46, -0.46, 0.46, 0, 0.12, IRON)
    for u0, u1, v0, v1 in ((-0.46, 0.46, -0.46, -0.4), (-0.46, 0.46, 0.4, 0.46),
                           (-0.46, -0.4, -0.4, 0.4), (0.4, 0.46, -0.4, 0.4)):
        scene.box(u0, u1, v0, v1, 0.12, 0.15, BRASS_DARK)
    for u in (-0.43, 0.43):
        for v in (-0.43, 0.43):
            scene.box(u - 0.02, u + 0.02, v - 0.02, v + 0.02, 0.15, 0.17, BRASS)
    # The turntable, copper with a darker rim.
    scene.cylinder(0, 0, 0.36, 0.12, 0.2, COPPER_DARK, sides=28)
    scene.cylinder(0, 0, 0.32, 0.2, 0.24, COPPER, sides=28)
    # Arrows round it: an arc each way, with a head.
    for start, sign in ((0.2, 1), (math.pi + 0.2, 1)):
        for k in range(6):
            a = start + sign * k * 0.32
            scene.beam(0, 0, a, 0.2, 0.27, 0.035, 0.24, 0.26, BRASS)
        head = start + sign * 6 * 0.32
        scene.beam(0, 0, head, 0.17, 0.3, 0.06, 0.24, 0.265, BRASS)
    # Hub and gauge.
    scene.cylinder(0, 0, 0.08, 0.24, 0.32, BRASS_DARK, sides=14)
    scene.cylinder(0, 0, 0.045, 0.32, 0.36, (120, 230, 255), sides=12, glow=True)
    scene.cylinder(0.33, -0.33, 0.07, 0.15, 0.22, BRASS_DARK, sides=12, top=(236, 230, 206))
    return scene


def main():
    out = sys.argv[1]
    scene = model()
    image = render3d.render(scene, 2, 2, 1)
    image.save(f"{out}/rotator.png", optimize=True)
    render3d.shadow(scene, 2, 2, 1).save(f"{out}/rotator-shadow.png", optimize=True)
    render3d.icon(image).save(f"{out}/rotator-icon.png", optimize=True)


if __name__ == "__main__":
    main()
