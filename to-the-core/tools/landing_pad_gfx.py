"""Render the landing pad: a 3x3 cushion seen from above, a frame of iron
sticks round a bed of sand-filled sacks under a thick layer of straw-like
biomass.

Outputs into <out>:
  landing-pad.png         192x192 (3 tiles; scale 0.5)
  landing-pad-icon.png    64x64

Usage: python3 landing_pad_gfx.py <output-dir>
"""
import math
import random
import sys

from PIL import Image, ImageDraw, ImageFilter

SS = 4
TILE = 64
SIZE = 3
S = TILE * SIZE * SS
IRON = (88, 86, 84, 255)
IRON_DARK = (46, 45, 44, 255)
SACK = (176, 150, 104, 255)
SACK_DARK = (120, 98, 62, 255)


def sack(d, x0, y0, x1, y1, rng):
    shade = rng.randint(-12, 12)
    fill = tuple(max(0, min(255, c + shade)) for c in SACK[:3]) + (255,)
    r = (y1 - y0) * 0.35
    d.rounded_rectangle((x0, y0, x1, y1), radius=r, fill=fill, outline=SACK_DARK, width=SS * 2)
    # the tied ends
    for x in (x0 + r * 0.6, x1 - r * 0.6):
        d.line((x, y0 + r * 0.5, x, y1 - r * 0.5), fill=SACK_DARK, width=SS)


def biomass(img, rng, margin):
    d = ImageDraw.Draw(img)
    for _ in range(2600):
        x = rng.uniform(margin, S - margin)
        y = rng.uniform(margin, S - margin)
        a = rng.uniform(0, math.pi)
        length = rng.uniform(4, 11) * SS
        g = rng.randint(90, 150)
        colour = (int(g * 0.75), g, int(g * 0.35), 255)
        d.line((x, y, x + length * math.cos(a), y + length * math.sin(a)), fill=colour, width=SS + 1)


def frame(d):
    inset = SS * 6
    w = SS * 7
    for (x0, y0, x1, y1) in ((inset, inset, S - inset, inset + w), (inset, S - inset - w, S - inset, S - inset),
                             (inset, inset, inset + w, S - inset), (S - inset - w, inset, S - inset, S - inset)):
        d.rectangle((x0, y0, x1, y1), fill=IRON, outline=IRON_DARK, width=SS * 2)
    # rivets where the sticks are lashed together
    for x in (inset + w / 2, S / 2, S - inset - w / 2):
        for y in (inset + w / 2, S / 2, S - inset - w / 2):
            if x == S / 2 and y == S / 2:
                continue
            if x != S / 2 or y in (inset + w / 2, S - inset - w / 2):
                d.ellipse((x - SS * 3, y - SS * 3, x + SS * 3, y + SS * 3), fill=IRON_DARK)


def render():
    rng = random.Random(7)
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # shadow under the whole pad
    d.rounded_rectangle((SS * 4, SS * 6, S - SS * 2, S - SS * 1), radius=SS * 8, fill=(0, 0, 0, 110))
    img = img.filter(ImageFilter.GaussianBlur(SS * 3))
    d = ImageDraw.Draw(img)
    # sacks round the edge, under the frame
    margin = SS * 10
    rows = 6
    h = (S - 2 * margin) / rows
    for row in range(rows):
        y0 = margin + row * h
        offset = (h * 0.8) if row % 2 else 0
        x = margin - offset
        while x < S - margin:
            x0, x1 = max(margin, x), min(S - margin, x + h * 1.6)
            if x1 - x0 > h * 0.6:
                sack(d, x0, y0 + SS, x1, y0 + h - SS, rng)
            x += h * 1.6
    # the biomass heaped in the middle
    heap = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    biomass(heap, rng, margin + h * 0.9)
    mask = Image.new("L", (S, S), 0)
    ImageDraw.Draw(mask).rounded_rectangle((margin + h * 0.8, margin + h * 0.8, S - margin - h * 0.8,
                                            S - margin - h * 0.8), radius=h, fill=255)
    mask = mask.filter(ImageFilter.GaussianBlur(SS * 4))
    img.paste(heap, (0, 0), Image.composite(heap, Image.new("RGBA", (S, S)), mask))
    frame(ImageDraw.Draw(img))
    return img


def main():
    out = sys.argv[1]
    img = render()
    img.resize((TILE * SIZE, TILE * SIZE), Image.LANCZOS).save(f"{out}/landing-pad.png", optimize=True)
    img.resize((64, 64), Image.LANCZOS).save(f"{out}/landing-pad-icon.png", optimize=True)


if __name__ == "__main__":
    main()
