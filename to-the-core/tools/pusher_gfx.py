"""Render the pushers: a small tank on treads, its wedge of a hull rising to a
tall front with a ram plate on it, burner (brown, with a chimney) and electric
(blue, with a warning stripe), with the shared 3D renderer (render3d.py).
4 frames (north, east, south, west) of 128x128 px (2 tiles at scale 0.5).

Outputs into <out>: burner-pusher.png, electric-pusher.png (the sheets), their
-shadow.png sheets, and burner-pusher-icon.png, electric-pusher-icon.png
(64x64, facing east).

Usage: python3 pusher_gfx.py <output-dir>
(the sprites belong in mobile-platforms/src/graphics)
"""
import sys

from PIL import Image

import render3d

out = sys.argv[1]
SIZE = 128
TREAD_DARK, TREAD_LIGHT = (42, 42, 44), (74, 74, 78)
# (forward, right) on the ground for each direction.
FACINGS = {
    "north": ((0, -1), (1, 0)),
    "east": ((1, 0), (0, 1)),
    "south": ((0, 1), (-1, 0)),
    "west": ((-1, 0), (0, -1)),
}


def model(facing, body, trim, chimney):
    scene = render3d.Scene(*facing)
    links = 7
    length = 0.9 / links
    for left, right in ((-0.44, -0.27), (0.27, 0.44)):
        for i in range(links):
            back = -0.45 + i * length
            scene.box(back, back + length, left, right, 0, 0.17, TREAD_LIGHT if i % 2 else TREAD_DARK)
    # The wedge: low at the back, tall at the front.
    scene.block(-0.4, 0.3, -0.27, 0.27, 0.05, 0.2, 0.52, body)
    # Hatch on the slope, and the ram plate across the front.
    scene.block(-0.06, 0.12, -0.11, 0.11, 0.33, 0.39, 0.46, trim)
    scene.box(0.3, 0.41, -0.33, 0.33, 0.06, 0.4, (150, 154, 160))
    if chimney:
        scene.box(-0.33, -0.2, 0.08, 0.2, 0.18, 0.42, (58, 56, 54))
    else:
        scene.block(-0.36, -0.2, -0.23, 0.23, 0.2, 0.27, 0.32, trim)
    return scene


for name, body, trim, chimney in (("burner", (128, 88, 56), (84, 58, 38), True),
                                  ("electric", (72, 96, 132), (236, 196, 60), False)):
    sheet = Image.new("RGBA", (4 * SIZE, SIZE), (0, 0, 0, 0))
    shadows = Image.new("LA", (4 * SIZE, SIZE), (0, 0))
    for column, direction in enumerate(("north", "east", "south", "west")):
        scene = model(FACINGS[direction], body, trim, chimney)
        frame = render3d.render(scene, 2, 2, 1)
        sheet.paste(frame, (column * SIZE, 0))
        shadows.paste(render3d.shadow(scene, 2, 2, 1), (column * SIZE, 0))
        if direction == "east":
            render3d.icon(frame).save(f"{out}/{name}-pusher-icon.png", optimize=True)
    sheet.save(f"{out}/{name}-pusher.png", optimize=True)
    shadows.save(f"{out}/{name}-pusher-shadow.png", optimize=True)
