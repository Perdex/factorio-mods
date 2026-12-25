"""Render the edges the ground draws over a hole: a transition spritesheet in
the base game's "transition_4_4_8_1_1" layout (the one its out-of-map edges
use), read by prototypes/void_edges.lua.

The base game's edge into the void hangs a cliff two tiles down from the
ground north of it and closes a lone or one-wide hole almost entirely. A hole
has to stay open enough to jump into, so each cell here is:
  mask        a thin ragged lip of the ground's own texture along each edge
              (and corner) the ground is on;
  background  under a north lip, a short face of the stairwell's stone going
              down into the dark (the pit wall's colours, coursed, darker
              deeper), and a soft shadow inside the other lips.
Which edges each cell has is read from the base game's own masks, so every
corner, side, end (u) and lone tile (o) means what the game expects.

Output: hole-edges.png (3200x2368), into the given directory.

Usage: python3 hole_edge_gfx.py <base out-of-map-transition.png> <output-dir>
"""
import sys

import numpy as np
from PIL import Image, ImageFilter

base_path, out = sys.argv[1], sys.argv[2]
base = np.asarray(Image.open(base_path).convert("RGBA")).astype(float) / 255

T = 64                       # a tile, in pixels
MASK_X, BACK_X = 2176, 1088  # the layout's mask and background columns
# Row: (y, variants, rotations, background cell height in tiles).
ROWS = {
    "inner": (0, 4, 4, 2),
    "outer": (576, 4, 4, 2),
    "side": (1152, 8, 4, 2),
    "u": (1728, 1, 4, 2),
    "o": (2304, 1, 1, 1),
}
LIP = 0.1        # tiles of ground over the hole's edge
FACE = 0.3       # tiles of stone face under a north lip
STONE_DARK = np.array([92, 82, 70], dtype=float)
WALL = 2.6       # the pit wall's depth, for its shading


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


def ragged(rng, length, amplitude):
    """A smooth wobble along an edge, in pixels."""
    points = rng.standard_normal(length // 8 + 3)
    xs = np.arange(length) / 8
    base_ = np.interp(xs, np.arange(len(points)), points)
    return base_ * amplitude


def cell(edges, corners, rng, back_tiles):
    """One cell's mask (T x T, 0..1) and background (T x back_tiles*T RGBA)."""
    ys, xs = np.mgrid[0:T, 0:T] + 0.5
    lip = LIP * T
    ground = np.zeros((T, T), dtype=bool)
    depth_n = None
    for side in ("n", "s", "w", "e"):
        if not edges[side]:
            continue
        wobble = ragged(rng, T, 2.0)
        reach = lip + wobble
        if side == "n":
            depth_n = reach
            ground |= ys < reach[None, :]
        elif side == "s":
            ground |= (T - ys) < reach[None, :]
        elif side == "w":
            ground |= xs < reach[:, None]
        else:
            ground |= (T - xs) < reach[:, None]
    radius = lip * 1.6
    corner_at = {"nw": (0, 0), "ne": (0, T), "sw": (T, 0), "se": (T, T)}
    for name, (cy, cx) in corner_at.items():
        if corners[name]:
            r = radius + rng.uniform(-1.5, 1.5)
            ground |= (ys - cy) ** 2 + (xs - cx) ** 2 < r * r
    mask = np.asarray(Image.fromarray((ground * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.0))) / 255

    back = np.zeros((back_tiles * T, T, 4))
    by, bx = np.mgrid[0:back_tiles * T, 0:T] + 0.5
    # The face under a north lip, or under a top corner's lip.
    tops = []
    if depth_n is not None:
        tops.append((np.full(T, True), depth_n))
    for name in ("nw", "ne"):
        if corners[name]:
            cx = 0 if name == "nw" else T
            r = radius
            span = np.abs(np.arange(T) + 0.5 - cx) < r
            top = np.sqrt(np.clip(r * r - (np.arange(T) + 0.5 - cx) ** 2, 0, None))
            tops.append((span, top))
    face = FACE * T
    course = 0.1 * T
    for span, top in tops:
        start = top[None, :] - 1.5
        inside = span[None, :] & (by >= start) & (by < start + face)
        down = (by - start) / T                      # tiles below the lip
        shade = (1 - (down + 0.05) / WALL * 3) ** 2  # darker deeper, faster than the pit's
        band = np.floor((by - start) / course).astype(int)
        shade = shade * np.where(band % 2 == 0, 1.0, 0.86)
        colour = STONE_DARK[None, None, :] * shade[:, :, None]
        # Fading into the dark at its foot.
        alpha = np.clip((start + face - by) / (0.08 * T), 0, 1)
        put = inside & (alpha > 0)
        back[put, :3] = colour[put] / 255
        back[put, 3] = np.maximum(back[put, 3], alpha[put])
    # A soft shadow inside the other lips, so the edge reads as a drop.
    shadow = np.zeros((T, T))
    for side in ("s", "w", "e"):
        if not edges[side]:
            continue
        if side == "s":
            d = T - ys
        elif side == "w":
            d = xs
        else:
            d = T - xs
        shadow = np.maximum(shadow, np.clip(1 - (d - lip) / (0.12 * T), 0, 1) * 0.6)
    top_tile = back[:T]
    free = top_tile[:, :, 3] < shadow
    top_tile[free, :3] = 0
    top_tile[free, 3] = shadow[free]
    return mask, back


sheet = np.zeros((2368, 3200, 4))
rng = np.random.default_rng(5)
for name, (row_y, variants, rotations, back_tiles) in ROWS.items():
    for v in range(variants):
        for r in range(rotations):
            mx, my = MASK_X + v * T, row_y + r * T
            base_mask = base[my:my + T, mx:mx + T, 0]
            edges, corners = ground_sides(base_mask)
            mask, back = cell(edges, corners, rng, back_tiles)
            sheet[my:my + T, mx:mx + T, :3] = mask[:, :, None]
            sheet[my:my + T, mx:mx + T, 3] = 1
            bh = back_tiles * T
            bx_, by_ = BACK_X + v * T, row_y + r * bh
            sheet[by_:by_ + bh, bx_:bx_ + T] = back
Image.fromarray((np.clip(sheet, 0, 1) * 255).astype(np.uint8), "RGBA").save(f"{out}/hole-edges.png", optimize=True)
