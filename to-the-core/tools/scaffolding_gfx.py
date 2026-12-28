"""Scaffolding (prototypes/holes.lua) graphics: steel bar grating laid over a
hole, the pit's dark showing between the bars. Its outline is the base
game's concrete's (the tile keeps concrete's masks), so the edges are drawn
into those shapes (tile_edges.py):

  material  one grating panel a tile: a flat steel frame round it, bearing
            bars running north-south with cross rods through them, the pit
            (hole_tile_gfx.py's colour) between; panels a little lighter or
            darker, some rusting
  overlays  round the edge, a bolted steel channel, its dark side under it
            (tall at the front, none at the back, as mobile floor's) and a
            short shadow

Outputs into <out> (to-the-core/src/graphics):
  terrain/scaffolding.png                     material, 8 variants of 8x8 tiles
  terrain/scaffolding-{side,inner-corner,outer-corner,u,o}.png
                                              overlays, laid out as concrete's
  terrain/scaffolding-inner-corner-mask.png   its own inner corner (the other
                                              masks are concrete's)
  icons/scaffolding.png                       64x64

Usage: python3 scaffolding_gfx.py <out> [factorio data dir]
"""
import os
import random
import sys

import numpy as np
from PIL import Image, ImageDraw

import tile_edges
from tile_edges import CELL, DATA, ramp, signed_distance

out = sys.argv[1]
data = sys.argv[2] if len(sys.argv) > 2 else DATA

STEEL = np.array((132, 134, 132), dtype=float)
RUST = np.array((122, 74, 42), dtype=float)
PIT = np.array((11, 9, 8), dtype=float)
CHANNEL = np.array((112, 114, 114), dtype=float)
SIDE = np.array((52, 52, 54), dtype=float)
ICON_STEEL = np.array((150, 152, 150), dtype=float)

K = 4             # supersampling for the material
FRAME = 4         # px of flat frame round each panel
BAR_PITCH = 7     # px between bearing bars
BAR_W = 2.4       # px a bearing bar's top
ROD_PITCH = 14    # px between cross rods
ROD_W = 1.6       # px a cross rod's top

CHANNEL_W = 6     # px of channel inside the edge
FACE_FRONT, FACE_SIDE = 5.0, 2.0   # px of its side face outside it
SHADOW = 8        # px the shadow fades over, beyond the face
BOLT_PITCH = 16   # px between bolts along the channel

# How far (px) the tile reaches into an empty one, by the side it's on (as
# mobile floor's: concrete's side masks).
BAND = {"n": 16, "e": 11, "s": 8, "w": 11}


# --- the grating ----------------------------------------------------------------

def panel():
    """One panel, drawn K times over: (height map 0 pit .. 1 top, shade)."""
    n = CELL * K
    c = (np.arange(n) + 0.5) / K
    yy, xx = np.meshgrid(c, c, indexing="ij")
    inner = (xx > FRAME) & (xx < CELL - FRAME) & (yy > FRAME) & (yy < CELL - FRAME)
    # Bearing bars, centred in the space inside the frame.
    span = CELL - 2 * FRAME
    bars = int(span // BAR_PITCH)
    first = FRAME + (span - (bars - 1) * BAR_PITCH) / 2
    bar_x = (xx - first + BAR_PITCH / 2) % BAR_PITCH - BAR_PITCH / 2
    bar = (np.abs(bar_x) < BAR_W / 2) & (xx > FRAME - 1) & (xx < CELL - FRAME + 1)
    rods = int(span // ROD_PITCH)
    first_rod = FRAME + (span - (rods - 1) * ROD_PITCH) / 2
    rod_y = (yy - first_rod + ROD_PITCH / 2) % ROD_PITCH - ROD_PITCH / 2
    rod = np.abs(rod_y) < ROD_W / 2
    # A cross rod's south face shows below it (the view looks north).
    rod_face = (rod_y >= ROD_W / 2) & (rod_y < ROD_W / 2 + 1.0)
    shade = np.zeros((n, n))
    solid = np.zeros((n, n), dtype=bool)
    # Bars: lit on their west half.
    shade = np.where(bar, np.where(bar_x < 0, 1.08, 0.92), shade)
    solid |= bar
    shade = np.where(rod & inner, 1.12, shade)
    shade = np.where(rod_face & inner & ~bar, 0.55, shade)
    solid |= (rod | rod_face) & inner
    # The frame: flat bar, a light line along its inner edge on the north
    # and west, dark on the south and east; a dark seam between panels.
    frame = ~inner
    frame_shade = np.full((n, n), 1.0)
    frame_shade = np.where((xx < 1) | (yy < 1), 0.6, frame_shade)
    frame_shade = np.where((xx > CELL - 1) | (yy > CELL - 1), 0.45, frame_shade)
    frame_shade = np.where((np.abs(xx - FRAME) < 0.6) & (yy > FRAME) & (yy < CELL - FRAME), 0.7, frame_shade)
    frame_shade = np.where((np.abs(yy - FRAME) < 0.6) & (xx > FRAME) & (xx < CELL - FRAME), 0.7, frame_shade)
    frame_shade = np.where((np.abs(yy - (CELL - FRAME)) < 0.8) & (xx > FRAME) & (xx < CELL - FRAME), 1.2, frame_shade)
    frame_shade = np.where((np.abs(xx - (CELL - FRAME)) < 0.6) & (yy > FRAME) & (yy < CELL - FRAME), 1.15, frame_shade)
    shade = np.where(frame, frame_shade, shade)
    solid |= frame
    return solid.astype(float), shade


def down(a):
    """Supersampled to tile pixels (box filter)."""
    return a.reshape(CELL, K, CELL, K, *a.shape[2:]).mean(axis=(1, 3))


def rust_map(rng):
    """Blotches of rust over a panel (0..1), mostly none."""
    coarse = rng.standard_normal((5, 5))
    img = Image.fromarray(((coarse + 3) * 40).clip(0, 255).astype(np.uint8), "L")
    smooth = np.asarray(img.resize((CELL, CELL), Image.BICUBIC), dtype=float) / 40 - 3
    fine = rng.standard_normal((CELL, CELL)) * 0.25
    return ramp(smooth + fine, 0.2, 2.0)


def material():
    rng = random.Random(5)
    noise = np.random.default_rng(9)
    solid_k, shade_k = panel()
    solid = down(solid_k)
    # Shade averaged over solid pixels only, so the edges keep their tone.
    shade = down(shade_k * solid_k) / np.maximum(solid, 1e-6)
    sheet = np.zeros((8 * CELL, 8 * 8 * CELL, 3))
    for variant in range(8):
        for ty in range(8):
            for tx in range(8):
                tone = 1 + rng.uniform(-0.06, 0.06)
                warm = rng.uniform(-3, 3)
                steel = STEEL * tone + np.array((warm, 0, -warm))
                rust = rust_map(noise) * rng.choice((0, 0.2, 0.35, 0.5))
                metal = steel[None, None, :] * (1 - rust[..., None]) + RUST[None, None, :] * rust[..., None]
                metal = metal * shade[..., None]
                # The pit below: dark, a faint grain.
                pit = PIT * (1 + 0.12 * noise.standard_normal((CELL, CELL)))[..., None]
                x0, y0 = (variant * 8 + tx) * CELL, ty * CELL
                sheet[y0:y0 + CELL, x0:x0 + CELL] = metal * solid[..., None] + pit * (1 - solid[..., None])
    sheet += noise.normal(0, 3, sheet.shape[:2])[..., None]
    return Image.fromarray(np.clip(sheet, 0, 255).astype(np.uint8), "RGB").convert("RGBA")


# --- the edges ------------------------------------------------------------------

def face_width(south):
    """The side face's width at each pixel, by the way the nearest edge
    faces: tall at the front, thin at the sides, none at the back."""
    south = np.clip(south, -1, 1)
    return np.where(south >= 0, FACE_SIDE + (FACE_FRONT - FACE_SIDE) * south, FACE_SIDE * (1 + south))


def overlay_cell(inside, name):
    rgba = np.zeros((CELL, CELL, 4))
    found = signed_distance(inside)
    if found is None:
        return rgba
    d, south = found
    yy, xx = np.mgrid[0:CELL, 0:CELL]
    face_w = face_width(south)
    shadow = (1 - ramp(-d - face_w, 0, SHADOW)) * (d < -face_w + 0.5) * 110
    rgba[..., 3] = shadow
    # The side face, darker toward its foot.
    face = np.clip(d + face_w + 0.5, 0, 1) * (1 - ramp(d, -0.5, 0.5))
    face_colour = SIDE * (0.7 + 0.3 * np.clip(1 + d / np.maximum(face_w, 1), 0, 1))[..., None]
    # The channel: a dark line at the edge, a lit lip, its flange dipping in
    # the middle, a dark line along its inner edge.
    channel = ramp(d, -0.5, 0.5) * (1 - ramp(d, CHANNEL_W - 0.5, CHANNEL_W + 0.5))
    profile = (0.6 + 0.65 * ramp(d, 0, 1.2) - 0.25 * (1 - np.clip(np.abs(d - CHANNEL_W / 2) / 1.5, 0, 1))
               - 0.35 * ramp(d, CHANNEL_W - 1.2, CHANNEL_W - 0.2))
    channel_colour = CHANNEL * profile[..., None]
    # Bolts along it: along x for an edge running east-west, y otherwise.
    along = np.where(np.abs(south) > 0.7, xx, yy) + 0.5
    r = np.hypot((along % BOLT_PITCH) - BOLT_PITCH / 2, d - CHANNEL_W / 2)
    bolt = 1 - ramp(r, 1.2, 2.0)
    lit = np.clip(((BOLT_PITCH / 2 - (along % BOLT_PITCH)) + (CHANNEL_W / 2 - d)) / 2.5, -1, 1)
    bolt_colour = CHANNEL * (1.15 + 0.25 * lit)[..., None]
    channel_colour = channel_colour * (1 - bolt[..., None]) + bolt_colour * bolt[..., None]
    for amount, colour in ((face, face_colour), (channel, channel_colour)):
        rgba[..., :3] = rgba[..., :3] * (1 - amount[..., None]) + colour * amount[..., None]
        rgba[..., 3] = np.maximum(rgba[..., 3], amount * 255)
    return rgba


# --- the icon -------------------------------------------------------------------

def icon_panel(size, k, tone):
    """A grating panel for the icon, chunkier than the tile's so it reads at
    64 px: a dark outline, a frame, five bars and three rods."""
    img = Image.new("RGBA", (size * k, size * k), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    steel = tuple(int(c) for c in np.clip(ICON_STEEL * tone, 0, 255))
    light = tuple(int(c) for c in np.clip(ICON_STEEL * tone * 1.2, 0, 255))
    dark = tuple(int(c) for c in np.clip(ICON_STEEL * tone * 0.45, 0, 255))
    s, f = size * k, 4 * k
    d.rectangle([0, 0, s - 1, s - 1], fill=dark + (255,))
    d.rectangle([k, k, s - k - 1, s - k - 1], fill=steel + (255,))
    d.rectangle([k, k, s - k - 1, 2 * k], fill=light + (255,))
    d.rectangle([k, k, 2 * k, s - k - 1], fill=light + (255,))
    # The openings, then the bars and rods across them.
    d.rectangle([f, f, s - f - 1, s - f - 1], fill=(0, 0, 0, 0))
    d.rectangle([f, f, s - f - 1, s - f - 1], outline=dark + (255,), width=k)
    inner = s - 2 * f
    for i in range(1, 5):
        x = f + inner * i / 5
        d.rectangle([x - 1.5 * k, f, x + 1.5 * k, s - f], fill=steel + (255,))
        d.rectangle([x - 1.5 * k, f, x - 0.5 * k, s - f], fill=light + (255,))
        d.rectangle([x + 1.5 * k, f, x + 2.3 * k, s - f], fill=dark + (255,))
    for i in range(1, 4):
        y = f + inner * i / 4
        d.rectangle([f, y - k, s - f, y + k], fill=light + (255,))
        d.rectangle([f, y + k, s - f, y + 1.8 * k], fill=dark + (255,))
    return img


def icon():
    """Two grating panels, one behind the other."""
    k = 4
    img = Image.new("RGBA", (64 * k, 64 * k), (0, 0, 0, 0))
    img.alpha_composite(icon_panel(44, k, 0.72), (18 * k, 2 * k))
    img.alpha_composite(icon_panel(44, k, 1.0), (2 * k, 18 * k))
    return img.resize((64, 64), Image.LANCZOS)


def main():
    os.makedirs(os.path.join(out, "terrain"), exist_ok=True)
    os.makedirs(os.path.join(out, "icons"), exist_ok=True)
    material().save(os.path.join(out, "terrain/scaffolding.png"), optimize=True)
    for name, sheet in tile_edges.overlays(data, BAND, overlay_cell).items():
        sheet.save(os.path.join(out, f"terrain/scaffolding-{name}.png"), optimize=True)
    tile_edges.save_inner_corner_mask(BAND, os.path.join(out, "terrain/scaffolding-inner-corner-mask.png"))
    icon().save(os.path.join(out, "icons/scaffolding.png"), optimize=True)
    print("rendered the scaffolding")


main()
