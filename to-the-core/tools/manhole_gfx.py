"""Render the manhole: a ragged 2x2 hole in the ground, rimmed with broken
stone, dark all the way down, an iron ladder going down its far side.

Modelled with the shared 3D renderer (render3d.py). The renderer has no
ground to hide what's below it, so only what the camera sees of a hole goes
in: its far (north) wall, going down into the opening on screen and darkening
with depth, and the ladder on it; under them the opening is painted black,
and broken stones lie on the rim.

Outputs into <out>:
  manhole.png         192x192 (3 tiles, the hole's middle in the middle;
                      scale 0.5)
  manhole-icon.png    64x64

Usage: python3 manhole_gfx.py <output-dir>
"""
import math
import random
import sys

from PIL import Image, ImageDraw

import render3d

SIZE = 3  # tiles
TILE = render3d.TILE
ROCK = (110, 96, 78)
IRON = (62, 60, 58)
SIDES = 48
DEPTH = 1.9  # tiles the far wall shows going down


def rim_radius():
    """The hole's ragged edge: its radius by angle, repeatable."""
    rng = random.Random(5)
    bumps = [(rng.uniform(0.02, 0.06), rng.randint(3, 9), rng.uniform(0, 2 * math.pi)) for _ in range(5)]

    def radius(angle):
        return 0.82 + sum(a * math.sin(k * angle + p) for a, k, p in bumps)

    return radius


def model():
    """The hole's wall and ladder, and the stones on its rim, as two scenes:
    the wall shows only inside the opening."""
    scene = render3d.Scene()
    radius = rim_radius()
    # The far wall: the half of the hole's side facing the camera, in bands
    # darkening to black with depth.
    bands = 8
    for i in range(SIDES):
        a0, a1 = math.pi + math.pi * i / SIDES, math.pi + math.pi * (i + 1) / SIDES
        r0, r1 = radius(a0), radius(a1)
        for b in range(bands):
            z0, z1 = -DEPTH * b / bands, -DEPTH * (b + 1) / bands
            shade = 1 - (b + 0.5) / bands
            colour = tuple(c * shade * shade for c in ROCK)
            scene.quad((r0 * math.cos(a0), r0 * math.sin(a0), z0), (r1 * math.cos(a1), r1 * math.sin(a1), z0),
                       (r1 * math.cos(a1), r1 * math.sin(a1), z1), (r0 * math.cos(a0), r0 * math.sin(a0), z1), colour)
    # An iron ladder down the far wall.
    for u in (-0.16, 0.16):
        scene.strut((u, -radius(1.5 * math.pi) + 0.06, 0.12), (u, -radius(1.5 * math.pi) + 0.06, -1.3), 0.025, IRON)
    for k in range(7):
        z = 0.02 - k * 0.2
        scene.strut((-0.16, -radius(1.5 * math.pi) + 0.06, z), (0.16, -radius(1.5 * math.pi) + 0.06, z), 0.018, IRON)
    # Broken stones round the rim.
    stones = render3d.Scene()
    rng = random.Random(11)
    for k in range(26):
        a = 2 * math.pi * k / 26 + rng.uniform(-0.08, 0.08)
        r = radius(a) + rng.uniform(0.02, 0.18)
        size = rng.uniform(0.05, 0.11)
        shade = rng.uniform(0.85, 1.15)
        stones.cylinder(r * math.cos(a), r * math.sin(a), size, 0, size * rng.uniform(0.6, 1.1),
                        tuple(min(255, c * shade) for c in ROCK), sides=rng.choice((5, 6, 7)), turn=rng.uniform(0, 1))
    return scene, stones, radius


def main():
    out = sys.argv[1]
    wall, stones, radius = model()
    centre = SIZE * TILE / 2
    opening = Image.new("L", (SIZE * TILE, SIZE * TILE), 0)
    ImageDraw.Draw(opening).polygon([(centre + radius(a) * math.cos(a) * TILE, centre + radius(a) * math.sin(a) * TILE)
                                     for a in (2 * math.pi * i / 96 for i in range(96))], fill=255)
    image = Image.new("RGBA", (SIZE * TILE, SIZE * TILE), (8, 7, 6, 255))
    image.putalpha(opening)
    inside = render3d.render(wall, SIZE, SIZE, SIZE / 2)
    clipped = Image.new("RGBA", inside.size, (0, 0, 0, 0))
    clipped.paste(inside, (0, 0), Image.composite(inside.split()[3], Image.new("L", inside.size, 0), opening))
    image.alpha_composite(clipped)
    image.alpha_composite(render3d.render(stones, SIZE, SIZE, SIZE / 2))
    image.save(f"{out}/manhole.png", optimize=True)
    render3d.icon(image).save(f"{out}/manhole-icon.png", optimize=True)


if __name__ == "__main__":
    main()
