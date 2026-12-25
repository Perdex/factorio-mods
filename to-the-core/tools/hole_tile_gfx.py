"""Render the hole tile: a drop to the floor below, nearly black with a
faint grain so it reads as depth, not paint.

Outputs into the given directory:
  hole.png   256x64: 4 variants of one tile, 64 px each (drawn at scale 0.5)

Usage: python3 hole_tile_gfx.py <output-dir>
"""
import sys

import numpy as np
from PIL import Image

out = sys.argv[1]
SIZE, COUNT = 64, 4
BASE = np.array([11, 9, 8], dtype=float)

rng = np.random.default_rng(11)
sheet = np.zeros((SIZE, SIZE * COUNT, 3))
for i in range(COUNT):
    # Coarse blotches (a hint of the floor far below) and a fine grain; tiled
    # so neighbouring holes join without seams.
    coarse = rng.standard_normal((5, 5))
    coarse = np.kron(coarse, np.ones((16, 16)))[:SIZE, :SIZE]
    coarse = (coarse + np.roll(coarse, 8, 0) + np.roll(coarse, 8, 1) + np.roll(np.roll(coarse, 8, 0), 8, 1)) / 4
    fine = rng.standard_normal((SIZE, SIZE))
    shade = 1 + 0.22 * coarse + 0.1 * fine
    sheet[:, i * SIZE:(i + 1) * SIZE] = BASE[None, None, :] * shade[:, :, None]
Image.fromarray(np.clip(sheet, 0, 255).astype(np.uint8), "RGB").save(f"{out}/hole.png", optimize=True)
