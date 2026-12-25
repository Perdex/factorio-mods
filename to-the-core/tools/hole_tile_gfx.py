"""Render the hole tiles' textures, each 4 variants of one tile, 64 px each
(drawn at scale 0.5), tiling without seams:
  hole.png        a drop to the floor below: nearly black with a faint grain
                  so it reads as depth, not paint
  stairwell.png   the stairwell under stairs: the stairs' own stone, nearly
                  even, so they look built into it

Usage: python3 hole_tile_gfx.py <output-dir>
"""
import sys

import numpy as np
from PIL import Image

out = sys.argv[1]
SIZE, COUNT = 64, 4


def texture(base, coarse_amount, fine_amount, seed):
    rng = np.random.default_rng(seed)
    sheet = np.zeros((SIZE, SIZE * COUNT, 3))
    for i in range(COUNT):
        # Coarse blotches and a fine grain; tiled so neighbours join without
        # seams.
        coarse = rng.standard_normal((5, 5))
        coarse = np.kron(coarse, np.ones((16, 16)))[:SIZE, :SIZE]
        coarse = (coarse + np.roll(coarse, 8, 0) + np.roll(coarse, 8, 1) + np.roll(np.roll(coarse, 8, 0), 8, 1)) / 4
        fine = rng.standard_normal((SIZE, SIZE))
        shade = 1 + coarse_amount * coarse + fine_amount * fine
        sheet[:, i * SIZE:(i + 1) * SIZE] = np.array(base, dtype=float)[None, None, :] * shade[:, :, None]
    return Image.fromarray(np.clip(sheet, 0, 255).astype(np.uint8), "RGB")


texture((11, 9, 8), 0.22, 0.1, 11).save(f"{out}/hole.png", optimize=True)
# The stairs' stone (core_drill_gfx.py's STONE), a little shaded.
texture((106, 96, 82), 0.05, 0.035, 12).save(f"{out}/stairwell.png", optimize=True)
