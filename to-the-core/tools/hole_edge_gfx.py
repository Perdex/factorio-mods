"""Render the edges the ground draws over a hole: the base game's own edge
into the void (out-of-map-transition.png, "transition_4_4_8_1_1" layout),
made roomier, for prototypes/void_edges.lua.

The base edge hangs a cliff two tiles down from the ground north of a hole,
and leaves a lone or one-wide hole only a small dark blot. Here each cell
keeps the base art, moved:
  sides and outer corners  the cliff hanging from a north edge is squashed
                     up towards that edge, and every edge's lip of ground (the
                     mask) is pulled in towards its edge;
  inner corners, ends (u) and lone tiles (o)  made of those sides, put
                     together: each edge's strip runs the whole cell, and a
                     lone hole is a small hole with all four edges, not the
                     base's blot of dark in the ground; where two edges meet
                     the hole's corner is rounded (ROUND).
Which edges each cell has is read from the base masks.

Output: hole-edges.png (3200x2368), into the given directory.

Usage: python3 hole_edge_gfx.py <base out-of-map-transition.png> <output-dir>
"""
import sys

import numpy as np
from PIL import Image

base_path, out = sys.argv[1], sys.argv[2]
base = np.asarray(Image.open(base_path).convert("RGBA")).astype(float) / 255

T = 64                       # a tile, in pixels
MASK_X, BACK_X = 2176, 1088  # the layout's mask and background columns
# Row: (y, variants, rotations, background cell height in tiles).
ROWS = {
    "side": (1152, 8, 4, 2),
    "inner": (0, 4, 4, 2),
    "outer": (576, 4, 4, 2),
    "u": (1728, 1, 4, 2),
    "o": (2304, 1, 1, 1),
}
CLIFF = 0.25   # a north cliff's height, as a share of the base's
LIP = 0.55     # an edge's lip of ground, as a share of the base's
ROUND = 0.17   # the hole's corners' radius, as a share of a tile


def ground_sides(mask):
    """Which edges and corners of a base mask cell are ground (white)."""
    white = mask > 0.5
    strip = 6
    edges = {
        "n": white[:strip, :].mean() > 0.8,
        "s": white[-strip:, :].mean() > 0.8,
        "w": white[:, :strip].mean() > 0.8,
        "e": white[:, -strip:].mean() > 0.8,
    }
    patch = 10
    corners = {
        "nw": white[:patch, :patch].mean() > 0.6 and not (edges["n"] or edges["w"]),
        "ne": white[:patch, -patch:].mean() > 0.6 and not (edges["n"] or edges["e"]),
        "sw": white[-patch:, :patch].mean() > 0.6 and not (edges["s"] or edges["w"]),
        "se": white[-patch:, -patch:].mean() > 0.6 and not (edges["s"] or edges["e"]),
    }
    return edges, corners


def resample(cell, ys, xs, outside):
    """The cell read at (ys, xs) (fractional source pixels, nearest), `outside`
    where that's off the cell."""
    h, w = cell.shape[:2]
    yi, xi = np.round(ys - 0.5).astype(int), np.round(xs - 0.5).astype(int)
    inside = (yi >= 0) & (yi < h) & (xi >= 0) & (xi < w)
    result = np.empty(ys.shape + cell.shape[2:])
    result[...] = outside
    result[inside] = cell[yi[inside], xi[inside]]
    return result


def squash(cell, north, south, east, west, vertical, horizontal, outside):
    """Content pulled towards the cell's ground edges: towards the top by
    `vertical` if north (else the first tile's bottom if south), towards the
    side by `horizontal` if east or west."""
    h, w = cell.shape[:2]
    ys, xs = np.mgrid[0:h, 0:w] + 0.5
    sy, sx = ys.copy(), xs.copy()
    if north:
        sy = ys / vertical
    elif south:
        sy = T - (T - ys) / vertical
    if east:
        sx = w - (w - xs) / horizontal
    elif west:
        sx = xs / horizontal
    return resample(cell, sy, sx, outside)


def disk_filter(values, radius, pick):
    """Each pixel's max or min (`pick`) over a disk round it, the cell's
    edges carried on outwards."""
    padded = np.pad(values, radius, mode="edge")
    h, w = values.shape
    result = values.copy()
    for dy in range(-radius, radius + 1):
        for dx in range(-radius, radius + 1):
            if dx * dx + dy * dy <= radius * radius:
                result = pick(result, padded[radius + dy:radius + dy + h, radius + dx:radius + dx + w])
    return result


def round_corners(mask):
    """The ground closed round the hole's corners: a fillet of ROUND where
    two edges' lips meet, the straight edges as they were."""
    radius = round(ROUND * T)
    ground = disk_filter(disk_filter(mask[..., 0], radius, np.maximum), radius, np.minimum)
    rounded = mask.copy()
    rounded[..., :3] = ground[..., None]
    return rounded


def over(top, bottom):
    """`top` laid over `bottom` (RGBA, 0..1)."""
    a = top[..., 3:4] + bottom[..., 3:4] * (1 - top[..., 3:4])
    rgb = (top[..., :3] * top[..., 3:4] + bottom[..., :3] * bottom[..., 3:4] * (1 - top[..., 3:4])) / np.maximum(a, 1e-6)
    return np.concatenate([rgb, a], axis=-1)


black = np.array([0, 0, 0, 1.0])
clear = np.zeros(4)
sheet = base.copy()
# The sides first (rotations: ground north, east, south, west), squashed;
# what the inner corners, ends and lone tiles are made of (the same variant,
# or the first).
SIDE_OF_ROTATION = ("n", "e", "s", "w")
sides = {}
for name, (row_y, variants, rotations, back_tiles) in ROWS.items():
    for v in range(variants):
        for r in range(rotations):
            mx, my = MASK_X + v * T, row_y + r * T
            mask = base[my:my + T, mx:mx + T]
            bh = back_tiles * T
            bx, by = BACK_X + v * T, row_y + r * bh
            back = base[by:by + bh, bx:bx + T]
            edges, corners = ground_sides(mask[:, :, 0])
            if name in ("inner", "u", "o"):
                # Its edges' sides together: masks joined, the north cliff
                # over the rest.
                new_mask = np.zeros((T, T, 4))
                new_mask[:] = black
                new_back = np.zeros((bh, T, 4))
                for side in ("e", "w", "s", "n"):
                    if edges[side]:
                        side_mask, side_back = sides[(side, v)]
                        new_mask[..., :3] = np.maximum(new_mask[..., :3], side_mask[..., :3])
                        new_back = over(side_back[:bh], new_back)
                new_mask = round_corners(new_mask)
            else:
                north = edges["n"] or corners["nw"] or corners["ne"]
                south = edges["s"] or corners["sw"] or corners["se"]
                east = edges["e"] or corners["ne"] or corners["se"]
                west = edges["w"] or corners["nw"] or corners["sw"]
                new_mask = squash(mask, north, south, east, west, LIP, LIP, black)
                new_back = squash(back, north, south, east, west, CLIFF if north else LIP, LIP, clear)
            sheet[my:my + T, mx:mx + T] = new_mask
            sheet[by:by + bh, bx:bx + T] = new_back
            if name == "side":
                sides[(SIDE_OF_ROTATION[r], v)] = (new_mask, new_back)
Image.fromarray((np.clip(sheet, 0, 1) * 255).astype(np.uint8), "RGBA").save(f"{out}/hole-edges.png", optimize=True)
