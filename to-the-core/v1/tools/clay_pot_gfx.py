"""Render the large clay pot: a round-bellied storage jar on a 1x1 footprint,
a lid with a knob on its mouth and two incised bands round its belly. Fired,
it's terracotta; unfired (an item only), pale grey clay.

Modelled with the shared 3D renderer (render3d.py), turned on a lathe: the
pot is its profile, radius against height, spun round its middle.

Outputs into <out>:
  clay-pot.png                128x192 (2x3 tiles, the footprint's middle
                              0.2 tiles above the image's; scale 0.5)
  clay-pot-shadow.png         128x192, same layout
  clay-pot-icon.png           64x64
  unfired-clay-pot-icon.png   64x64

Usage: python3 clay_pot_gfx.py <output-dir>
"""
import math
import sys

import render3d

WIDTH, HEIGHT = 2, 3  # tiles, room below for the shadow
GROUND = 1.3  # tiles from the image's top to the footprint's middle
SIDES = 40
FIRED = (176, 96, 60)
UNFIRED = (156, 146, 132)

# Every height below is multiplied by this, for a squatter pot without
# reshaping its profile.
SQUAT = 0.75
# The pot's body, from the foot up to the lip: (radius, height) in tiles,
# smoothed into a curve so it shows no ridges.
BODY = [(0.24, 0.0), (0.36, 0.07), (0.44, 0.24), (0.43, 0.42), (0.35, 0.58), (0.26, 0.68), (0.25, 0.73)]
# The lip, turned out, then the lid sitting in it, and its knob.
TOP = [(0.3, 0.76), (0.3, 0.8), (0.27, 0.81), (0.2, 0.85), (0.08, 0.88), (0.065, 0.92), (0.085, 0.96), (0.0, 0.97)]
# Incised bands round the belly, as height ranges.
BANDS = [(0.33, 0.35), (0.45, 0.47)]
BODY = [(r, z * SQUAT) for r, z in BODY]
TOP = [(r, z * SQUAT) for r, z in TOP]
BANDS = [(low * SQUAT, high * SQUAT) for low, high in BANDS]


def smooth(points, steps=6):
    """A Catmull-Rom curve through `points`."""
    padded = [points[0]] + points + [points[-1]]
    curve = []
    for k in range(1, len(padded) - 2):
        p0, p1, p2, p3 = padded[k - 1:k + 3]
        for step in range(steps):
            t = step / steps
            curve.append(tuple(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t
                                      + (3 * b - a - 3 * c + d) * t ** 3) for a, b, c, d in zip(p0, p1, p2, p3)))
    return curve + [points[-1]]


def shade(colour, factor):
    return tuple(min(255, c * factor) for c in colour)


def pot(colour):
    """The pot turned on a lathe, the lid a little darker than the body."""
    body = [(0.0, 0.0)] + smooth(BODY)
    # Cut the curve at the bands' edges, so they come out sharp.
    for z in sorted(z for band in BANDS for z in band):
        k = next(i for i in range(len(body) - 1) if body[i][1] <= z < body[i + 1][1])
        (r0, z0), (r1, z1) = body[k], body[k + 1]
        body.insert(k + 1, (r0 + (r1 - r0) * (z - z0) / (z1 - z0), z))
    profile = [(r, z, colour) for r, z in body]
    profile += [(r, z, shade(colour, 0.9)) for r, z in TOP]
    scene = render3d.Scene()
    for (r0, z0, face), (r1, z1, _) in zip(profile, profile[1:]):
        if any(low <= (z0 + z1) / 2 <= high for low, high in BANDS):
            face = shade(colour, 0.72)
        for i in range(SIDES):
            a0, a1 = 2 * math.pi * i / SIDES, 2 * math.pi * (i + 1) / SIDES
            scene.quad((r0 * math.cos(a0), r0 * math.sin(a0), z0), (r0 * math.cos(a1), r0 * math.sin(a1), z0),
                       (r1 * math.cos(a1), r1 * math.sin(a1), z1), (r1 * math.cos(a0), r1 * math.sin(a0), z1), face)
    return scene


def main():
    out = sys.argv[1]
    fired = pot(FIRED)
    image = render3d.render(fired, WIDTH, HEIGHT, GROUND)
    image.save(f"{out}/clay-pot.png", optimize=True)
    render3d.shadow(fired, WIDTH, HEIGHT, GROUND).save(f"{out}/clay-pot-shadow.png", optimize=True)
    render3d.icon(image).save(f"{out}/clay-pot-icon.png", optimize=True)
    unfired = render3d.render(pot(UNFIRED), WIDTH, HEIGHT, GROUND)
    render3d.icon(unfired).save(f"{out}/unfired-clay-pot-icon.png", optimize=True)


if __name__ == "__main__":
    main()
