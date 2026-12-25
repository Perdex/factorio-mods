"""The gas in the floor pipe's window (prototypes/transfer.lua, gas_flow):
the base game's steam animation, each frame cut to the window's size and
laid on an opaque fill, so the window is solid with gas (tinted its colour)
and the ground doesn't show through the glass. The base animation is a
tile and a half wide and half see-through; a storage tank draws it at its
own size, and only the riser covers it.

Outputs <out>/floor-pipe-bottom-gas.png: 60 frames, 10 a row, each WIDTH x
HEIGHT tiles at 64 px a tile (scale 0.5).

Usage: python3 gas_window_gfx.py <output-dir> [base steam.png]
"""
import sys

from PIL import Image

out = sys.argv[1]
steam_file = sys.argv[2] if len(sys.argv) > 2 else \
    "/mnt/games/SteamLibrary/steamapps/common/Factorio/data/base/graphics/entity/pipe/steam.png"

# The window's size (tiles): fluid_width in prototypes/transfer.lua, and
# the window's height there.
WIDTH, HEIGHT = 0.28, 0.68
FRAMES, PER_ROW = 60, 10
# The base frames: 48 x 30 px at 32 px a tile.
BASE_W, BASE_H = 48, 30
FILL = (176, 176, 176, 255)

steam = Image.open(steam_file).convert("RGBA")
w, h = round(WIDTH * 64), round(HEIGHT * 64)
# The middle of each base frame, as much as the window holds at its size,
# then doubled to 64 px a tile.
cut_w, cut_h = round(WIDTH * 32), min(BASE_H, round(HEIGHT * 32))
sheet = Image.new("RGBA", (w * PER_ROW, h * (FRAMES // PER_ROW)))
for i in range(FRAMES):
    fx, fy = (i % PER_ROW) * BASE_W, (i // PER_ROW) * BASE_H
    left, top = fx + (BASE_W - cut_w) // 2, fy + (BASE_H - cut_h) // 2
    swirl = steam.crop((left, top, left + cut_w, top + cut_h)).resize((w, h), Image.BICUBIC)
    frame = Image.new("RGBA", (w, h), FILL)
    frame.alpha_composite(swirl)
    sheet.paste(frame, ((i % PER_ROW) * w, (i // PER_ROW) * h))
sheet.save(f"{out}/floor-pipe-bottom-gas.png", optimize=True)
print(f"frames {w} x {h}")
