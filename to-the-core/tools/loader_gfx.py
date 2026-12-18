"""Render the structure of the mod's 1x1 loader (the bores' and the core
drill's): a low box over the half of the tile against the machine, a few
pixels past the middle so it meets the belt, with an arrow on top the way
items flow; the belt end shows in the other half. Modelled with render3d.py:
riveted iron, brass trim and a brass arrow.

Output: loader-structure.png, 4 frames (north, east, south, west) of
128x128 px (two tiles at scale 0.5, the tile in the middle, like the base
belts' frames) in two rows, input then output loaders. The box reaches down
as far as the belt beside it: a belt running east-west hangs its front edge
13 px below its tile, one running north-south 2 px. The game
picks an output loader's frame by the opposite of the way it faces, so in
both rows the machine is on the frame's own side: input arrows point at it,
output arrows away. The box is placed so that on screen it meets the belt
where the old flat drawing did.

Usage: python3 loader_gfx.py <output-dir>
(bore_gfx.py also imports frame() for the bores' icons.)
"""
import sys

from PIL import Image

import render3d

PX = 64.0  # pixels per tile, as the old screen-space layout was measured
PAST = 3 / PX        # how far the box reaches past the middle, over the belt
FACE = 6 / PX        # height of the box's front face where it meets the belt
MARGIN = 4 / PX      # inset from the tile's sides
# How far below its tile a belt's lowest pixels hang, by the belt's axis.
BELT_DROP = {"ew": 13 / PX, "ns": 2 / PX}

IRON_PLATE, IRON_DARK = (140, 138, 134), (46, 44, 42)
BRASS, BRASS_DARK = (206, 166, 72), (150, 116, 46)

# Frame directions as unit vectors on the ground: north, east, south, west.
VECTORS = [(0, -1), (1, 0), (0, 1), (-1, 0)]


def box_of(direction):
    """The box over the half of the tile on `direction`'s side, as u0, u1, v0,
    v1 and its height: set so that on screen its top's back edge and its
    front edge sit where the belt beside it needs them (a belt running
    east-west hangs 13 px below its tile, one north-south 2 px)."""
    dx, dy = VECTORS[direction]
    if dx == 0:
        u0, u1 = -0.5 + MARGIN, 0.5 - MARGIN
        height = FACE / render3d.RISE
        if dy < 0:
            # Screen: top from 6 px above the tile, front at the middle + PAST.
            v0, v1 = -0.5, PAST
        else:
            v0, v1 = -PAST, 0.5 + BELT_DROP["ns"]
    else:
        u0, u1 = (-0.5, PAST) if dx < 0 else (-PAST, 0.5)
        height = BELT_DROP["ew"] / render3d.RISE
        v0, v1 = -0.5 + BELT_DROP["ew"], 0.5 + BELT_DROP["ew"]
    return u0, u1, v0, v1, height


def frame(direction, toward_machine):
    """The box on the side of `direction`; the arrow towards that side, or
    away from it. 128x128: the tile in the middle of a 2x2-tile frame."""
    scene = render3d.Scene()
    u0, u1, v0, v1, height = box_of(direction)
    scene.box(u0, u1, v0, v1, 0, height, IRON_PLATE)
    scene.box(u0, u1, v0, v1, height, height + 0.015, BRASS_DARK)
    scene.box(u0 + 0.03, u1 - 0.03, v0 + 0.03, v1 - 0.03, height + 0.015, height + 0.02, IRON_PLATE)
    for u in (u0 + 0.08, u1 - 0.08):
        for v in (v0 + 0.08, v1 - 0.08):
            scene.box(u - 0.025, u + 0.025, v - 0.025, v + 0.025, height + 0.02, height + 0.03, BRASS)
    # The arrow lying on top, pointing along (ax, ay).
    dx, dy = VECTORS[direction]
    ax, ay = (dx, dy) if toward_machine else (-dx, -dy)
    px, py = -ay, ax
    cu, cv, z = (u0 + u1) / 2, (v0 + v1) / 2, height + 0.03
    size = 0.13

    def at(along, across):
        return (cu + ax * along + px * across, cv + ay * along + py * across, z)

    scene.quad(at(size, 0), at(-size * 0.6, size), at(-size * 0.1, 0), at(-size * 0.6, -size), BRASS)
    return render3d.render(scene, 2, 2, 1)


def main():
    out = sys.argv[1]
    sheet = Image.new("RGBA", (4 * 128, 2 * 128), (0, 0, 0, 0))
    for row, toward_machine in enumerate((True, False)):
        for direction in range(4):
            sheet.paste(frame(direction, toward_machine), (direction * 128, row * 128))
    sheet.save(f"{out}/loader-structure.png", optimize=True)


if __name__ == "__main__":
    main()
