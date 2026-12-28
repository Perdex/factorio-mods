"""Shared by the tiles drawn into concrete's masks (mobile_floor_gfx.py,
scaffolding_gfx.py): each overlay cell is drawn from the signed distance to
the edge of the mask in that cell (inside, the tile's side, positive).
"""
import os

import numpy as np
from PIL import Image

CELL = 64
DATA = "/mnt/games/SteamLibrary/steamapps/common/Factorio/data"

# Concrete's overlay sheets: name -> variants a row (4 rows: the
# orientations, except o: one row).
SHEETS = {"side": 16, "inner-corner": 16, "outer-corner": 8, "u": 4, "o": 4}


def signed_distance(inside):
    """Each pixel's distance to the edge between inside and outside (pixel
    centres to the midpoints between neighbours), positive inside, and the
    way that edge faces; None if the cell has no edge."""
    h, w = inside.shape
    edges = []
    for dy, dx in ((0, 1), (1, 0)):
        a = inside[:h - dy, :w - dx]
        b = inside[dy:, dx:]
        ys, xs = np.nonzero(a != b)
        edges.append(np.stack([ys + dy / 2, xs + dx / 2], axis=1))
    edges = np.concatenate(edges)
    if len(edges) == 0:
        return None
    yy, xx = np.mgrid[0:h, 0:w]
    points = np.stack([yy.ravel(), xx.ravel()], axis=1).astype(float)
    nearest = np.full(len(points), np.inf)
    south = np.zeros(len(points))
    for chunk in range(0, len(edges), 256):
        part = edges[chunk:chunk + 256]
        dist = np.sqrt(((points[:, None, :] - part[None, :, :]) ** 2).sum(axis=2))
        which = dist.argmin(axis=1)
        dist = dist.min(axis=1)
        closer = dist < nearest
        nearest = np.where(closer, dist, nearest)
        south = np.where(closer, (points[:, 0] - part[which, 0]) / np.maximum(dist, 1e-6), south)
    nearest = nearest.reshape(h, w)
    # How far the nearest edge faces south (1) or north (-1): from the edge
    # out to a pixel outside, from a pixel inside out to the edge.
    south = south.reshape(h, w)
    south = np.where(inside, -south, south)
    return np.where(inside, nearest, -nearest), south


def ramp(value, start, end):
    """0 at `start`, 1 at `end`, clamped (an anti-aliased edge)."""
    return np.clip((value - start) / (end - start), 0, 1)


def inner_corner_mask(band):
    """The inner corner (an empty tile with the tile on two sides): the two
    sides' bands, joined by a diagonal from half way along each, so the empty
    tile's own corner shows. Concrete's runs nearly corner to corner. `band`:
    how far (px) the tile reaches into the empty one, by the side it's on
    ("n", "e", "s", "w"). Rows as concrete's: north and east, east and south,
    south and west, west and north; 16 variants each, alike."""
    k = 4
    n = CELL * k
    c = (np.arange(n) + 0.5) / k
    yy, xx = np.meshgrid(c, c, indexing="ij")
    rows = []
    for vert, horiz in (("e", "n"), ("e", "s"), ("w", "s"), ("w", "n")):
        # u, v: distance in from the tile's vertical and horizontal sides.
        u = CELL - xx if vert == "e" else xx
        v = yy if horiz == "n" else CELL - yy
        bu, bv = band[vert], band[horiz]
        # The diagonal from (u, v) = (half, bv) to (bu, half); the tile's
        # corner (0, 0) side of it is in.
        half = CELL / 2
        side = (bu - half) * (v - bv) - (half - bv) * (u - half)
        origin = (bu - half) * (0 - bv) - (half - bv) * (0 - half)
        inside = (u < bu) | (v < bv) | (np.sign(side) == np.sign(origin))
        cell = inside.reshape(CELL, k, CELL, k).mean(axis=(1, 3))
        rows.append(np.tile(cell, (1, 16)))
    return np.concatenate(rows)


def overlays(data, band, draw_cell):
    """Every overlay sheet, laid out as concrete's: draw_cell(inside, name)
    gives a cell's RGBA (0-255 floats) from its mask (True inside)."""
    concrete = os.path.join(data, "base/graphics/terrain/concrete")
    sheets = {}
    for name in SHEETS:
        if name == "inner-corner":
            inside_all = inner_corner_mask(band) > 0.5
        else:
            mask = Image.open(os.path.join(concrete, f"concrete-{name}-mask.png")).convert("L")
            inside_all = np.asarray(mask, dtype=float) > 127
        height, width = inside_all.shape
        sheet = np.zeros((height, width, 4))
        for row in range(height // CELL):
            for col in range(width // CELL):
                y0, x0 = row * CELL, col * CELL
                sheet[y0:y0 + CELL, x0:x0 + CELL] = draw_cell(inside_all[y0:y0 + CELL, x0:x0 + CELL], name)
        sheets[name] = Image.fromarray(np.clip(sheet, 0, 255).astype(np.uint8), "RGBA")
    return sheets


def save_inner_corner_mask(band, path):
    mask = Image.fromarray((inner_corner_mask(band) * 255).round().astype(np.uint8), "L")
    mask.save(path, optimize=True)
