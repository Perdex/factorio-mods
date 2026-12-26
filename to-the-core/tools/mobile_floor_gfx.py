"""Mobile floor (Mobile Platforms' tile) graphics: a steel deck that looks
like it could move. Its outline is the base game's concrete's (the tile keeps
concrete's masks), so the art is drawn into those shapes:

  material  riveted steel deck plates with a diamond tread, one a tile
  overlays  round the edge, a chassis rail painted in hazard stripes, its
            dark steel side, and under it caster wheels peeking out (two a
            tile along straight edges), with their shadow

Each overlay cell is drawn from the signed distance to the edge of concrete's
mask in that cell (inside the material positive).

Outputs into <out> (mobile-platforms/src/graphics):
  terrain/mobile-floor.png                      material, 8 variants of 8x8 tiles
  terrain/mobile-floor-{side,inner-corner,outer-corner,u,o}.png
                                                overlays, laid out as concrete's
  terrain/mobile-floor-inner-corner-mask.png    its own inner corner (the
                                                other masks are concrete's)
  icons/mobile-floor.png                        64x64

Usage: python3 mobile_floor_gfx.py <out> [factorio data dir]
"""
import os
import random
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

out = sys.argv[1]
data = sys.argv[2] if len(sys.argv) > 2 else "/mnt/games/SteamLibrary/steamapps/common/Factorio/data"
concrete = os.path.join(data, "base/graphics/terrain/concrete")
CELL = 64

STEEL = np.array((104, 106, 110), dtype=float)
SEAM_DARK, SEAM_LIGHT = (54, 56, 60), (138, 140, 144)
YELLOW, BLACK = np.array((214, 168, 32), dtype=float), np.array((34, 32, 30), dtype=float)
SIDE = np.array((60, 62, 66), dtype=float)
TIRE, HUB = np.array((30, 30, 32), dtype=float), np.array((150, 150, 152), dtype=float)

RAIL = 8          # px of hazard-striped rail inside the edge
# px of dark side face outside it: the view looks north, so a south (front)
# edge shows its face tall, east and west ones thin, north ones not at all.
FACE_FRONT, FACE_SIDE = 9.0, 4.0
WHEEL_R = 7.5     # caster wheel radius, px
# Their centres' distance from the edge: below the face at the front, half
# under it at the sides; the deck hides those at the back.
WHEEL_FRONT, WHEEL_SIDE = -FACE_FRONT - 4.0, -5.0
SHADOW = 14       # px the shadow fades over, beyond the side face

# How far (px) the deck reaches into an empty tile, by the side of it the
# deck is on: concrete's, whose side masks it keeps (furthest out at the
# deck's front, north of the empty tile).
BAND = {"n": 16, "e": 11, "s": 8, "w": 11}

# Concrete's overlay sheets: name -> variants a row (4 rows: the
# orientations, except o: one row).
SHEETS = {"side": 16, "inner-corner": 16, "outer-corner": 8, "u": 4, "o": 4}


# --- the deck -------------------------------------------------------------------

def tread_plate():
    """One tile of diamond plate, drawn 4x and scaled down: grey (0-255),
    to be tinted."""
    k = 4
    size = CELL * k
    img = Image.new("L", (size, size), 128)
    d = ImageDraw.Draw(img)
    step = 8 * k
    for gy in range(0, size, step):
        for gx in range(0, size, step):
            # Alternate the dash's lean, as diamond plate does.
            lean = 1 if ((gx + gy) // step) % 2 == 0 else -1
            cx, cy = gx + step / 2, gy + step / 2
            a = (cx - 2.2 * k * lean, cy - 2.2 * k)
            b = (cx + 2.2 * k * lean, cy + 2.2 * k)
            d.line([(a[0], a[1] + k), (b[0], b[1] + k)], fill=96, width=int(1.6 * k))
            d.line([a, b], fill=168, width=int(1.6 * k))
    # Plate seams: dark on the north and west edges, light on the others.
    d.rectangle([0, 0, size - 1, k - 1], fill=60)
    d.rectangle([0, 0, k - 1, size - 1], fill=60)
    d.rectangle([0, size - k, size - 1, size - 1], fill=150)
    d.rectangle([size - k, 0, size - 1, size - 1], fill=150)
    # Countersunk rivets in the corners.
    for rx in (5 * k, size - 6 * k):
        for ry in (5 * k, size - 6 * k):
            d.ellipse([rx - 2 * k, ry - 2 * k, rx + 2 * k, ry + 2 * k], fill=170)
            d.ellipse([rx - k, ry - k, rx + 2 * k, ry + 2 * k], fill=88)
    return np.asarray(img.resize((CELL, CELL), Image.LANCZOS), dtype=float) / 128.0


def material():
    rng = random.Random(7)
    plate = tread_plate()
    sheet = np.zeros((8 * CELL, 8 * 8 * CELL, 3))
    noise_rng = np.random.default_rng(3)
    for variant in range(8):
        for ty in range(8):
            for tx in range(8):
                # Each plate a little lighter or darker, warmer or cooler.
                shade = 1 + rng.uniform(-0.07, 0.07)
                warm = rng.uniform(-4, 4)
                colour = STEEL * shade + np.array((warm, 0, -warm))
                x0, y0 = (variant * 8 + tx) * CELL, ty * CELL
                sheet[y0:y0 + CELL, x0:x0 + CELL] = plate[..., None] * colour
    # Fine grime over it all.
    grime = noise_rng.normal(0, 4, sheet.shape[:2])
    sheet += grime[..., None]
    return Image.fromarray(np.clip(sheet, 0, 255).astype(np.uint8), "RGB").convert("RGBA")


# --- the edges ------------------------------------------------------------------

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


def wheel_centres(inside, d):
    """Where a straight edge's caster wheels go in a cell: two along it;
    none if the edge isn't straight across, or is the deck's north (back)
    edge, whose wheels the deck hides."""
    top, bottom, left, right = inside[0].mean(), inside[-1].mean(), inside[:, 0].mean(), inside[:, -1].mean()
    centres = []
    if top - bottom > 0.9 and min(left, right) > 0 and max(left, right) < 1:
        # The deck's south edge (the deck above it): wheels at x = 16 and 48.
        for x in (CELL // 4, 3 * CELL // 4):
            y = int(np.argmin(np.abs(d[:, x] - WHEEL_FRONT)))
            centres.append((x, y))
    elif abs(left - right) > 0.9 and min(top, bottom) > 0 and max(top, bottom) < 1:
        for y in (CELL // 4, 3 * CELL // 4):
            x = int(np.argmin(np.abs(d[y, :] - WHEEL_SIDE)))
            centres.append((x, y))
    return centres


def face_width(south):
    """The side face's width at each pixel, by the way the nearest edge
    faces: tall at the front, thin at the sides, none at the back."""
    south = np.clip(south, -1, 1)
    return np.where(south >= 0, FACE_SIDE + (FACE_FRONT - FACE_SIDE) * south, FACE_SIDE * (1 + south))


def inner_corner_mask():
    """The inner corner (an empty tile with deck on two sides): the two
    sides' bands, joined by a diagonal from half way along each, so the empty
    tile's own corner shows. Concrete's runs nearly corner to corner. Rows as
    concrete's: deck north and east, east and south, south and west, west and
    north; 16 variants each, alike."""
    k = 4
    n = CELL * k
    c = (np.arange(n) + 0.5) / k
    yy, xx = np.meshgrid(c, c, indexing="ij")
    rows = []
    for vert, horiz in (("e", "n"), ("e", "s"), ("w", "s"), ("w", "n")):
        # u, v: distance in from the deck's vertical and horizontal sides.
        u = CELL - xx if vert == "e" else xx
        v = yy if horiz == "n" else CELL - yy
        bu, bv = BAND[vert], BAND[horiz]
        # The diagonal from (u, v) = (half, bv) to (bu, half); the deck's
        # corner (0, 0) side of it is in.
        half = CELL / 2
        side = (bu - half) * (v - bv) - (half - bv) * (u - half)
        origin = (bu - half) * (0 - bv) - (half - bv) * (0 - half)
        inside = (u < bu) | (v < bv) | (np.sign(side) == np.sign(origin))
        cell = inside.reshape(CELL, k, CELL, k).mean(axis=(1, 3))
        rows.append(np.tile(cell, (1, 16)))
    return np.concatenate(rows)


def overlay_cell(inside, wheels_on):
    rgba = np.zeros((CELL, CELL, 4))
    found = signed_distance(inside)
    if found is None:
        return rgba
    d, south = found
    yy, xx = np.mgrid[0:CELL, 0:CELL]
    face_w = face_width(south)
    # Shadow first: beyond the side face, fading out.
    shadow = (1 - ramp(-d - face_w, 0, SHADOW)) * (d < -face_w + 0.5) * 120
    rgba[..., 3] = shadow
    # Caster wheels, their own shadow cast a little south-east.
    if wheels_on:
        for cx, cy in wheel_centres(inside, d):
            r = np.hypot(xx - cx - 2, yy - cy - 2)
            cast = 1 - ramp(r, WHEEL_R - 1, WHEEL_R + 2)
            rgba[..., 3] = np.maximum(rgba[..., 3], cast * 150)
            r = np.hypot(xx - cx, yy - cy)
            body = 1 - ramp(r, WHEEL_R - 0.5, WHEEL_R + 0.5)
            hub = 1 - ramp(r, 2.0, 3.0)
            colour = TIRE * (1 - hub[..., None]) + HUB * hub[..., None]
            # A rim of light on the tyre's upper left.
            shine = np.clip(((cx - xx) + (cy - yy)) / (2 * WHEEL_R), 0, 1) * (r > WHEEL_R - 2.5) * 40
            colour = colour + shine[..., None]
            rgba[..., :3] = rgba[..., :3] * (1 - body[..., None]) + colour * body[..., None]
            rgba[..., 3] = np.maximum(rgba[..., 3], body * 255)
    # The side face, dark steel, darker toward its foot.
    face = np.clip(d + face_w + 0.5, 0, 1) * (1 - ramp(d, -0.5, 0.5))
    face_colour = SIDE * (0.75 + 0.25 * np.clip(1 + d / np.maximum(face_w, 1), 0, 1))[..., None]
    # A lighter lip along its top.
    face_colour = face_colour + (18 * (1 - ramp(-d, 1, 2)))[..., None]
    # The rail: hazard stripes, slanted along x + 2y so they cross every
    # edge the masks have (a 45-degree one too: along x + y they'd run with
    # it), meeting across cells (64 px is a whole number of periods); a dark
    # line at the edge and a light one inside.
    rail = ramp(d, -0.5, 0.5) * (1 - ramp(d, RAIL - 0.5, RAIL + 0.5))
    stripe = ((xx + 2 * yy) // 8) % 2 == 0
    rail_colour = np.where(stripe[..., None], YELLOW, BLACK)
    rail_colour = rail_colour * (0.75 + 0.25 * ramp(d, 0, 2))[..., None]
    rail_colour = rail_colour + (40 * (1 - ramp(np.abs(d - (RAIL - 1)), 0, 1)))[..., None]
    for amount, colour in ((face, face_colour), (rail, rail_colour)):
        rgba[..., :3] = rgba[..., :3] * (1 - amount[..., None]) + colour * amount[..., None]
        rgba[..., 3] = np.maximum(rgba[..., 3], amount * 255)
    # Wheels show only outside the face: the rail and face cover their
    # inner half (drawn over them above).
    return rgba


def overlays():
    sheets = {}
    for name, per_row in SHEETS.items():
        if name == "inner-corner":
            inside_all = inner_corner_mask() > 0.5
        else:
            mask = Image.open(os.path.join(concrete, f"concrete-{name}-mask.png")).convert("L")
            inside_all = np.asarray(mask, dtype=float) > 127
        height, width = inside_all.shape
        sheet = np.zeros((height, width, 4))
        for row in range(height // CELL):
            for col in range(width // CELL):
                y0, x0 = row * CELL, col * CELL
                cell = overlay_cell(inside_all[y0:y0 + CELL, x0:x0 + CELL], wheels_on=(name == "side"))
                sheet[y0:y0 + CELL, x0:x0 + CELL] = cell
        sheets[name] = Image.fromarray(np.clip(sheet, 0, 255).astype(np.uint8), "RGBA")
    return sheets


# --- the icon -------------------------------------------------------------------

def icon():
    """A square of deck with its striped rail and a wheel at each corner."""
    k = 4
    size = 64 * k
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    for cx, cy in ((10, 10), (54, 10), (10, 54), (54, 54)):
        d.ellipse([(cx - 8) * k, (cy - 8) * k, (cx + 8) * k, (cy + 8) * k], fill=(30, 30, 32, 255))
        d.ellipse([(cx - 3) * k, (cy - 3) * k, (cx + 3) * k, (cy + 3) * k], fill=(150, 150, 152, 255))
    plate = Image.fromarray(np.clip(tread_plate()[..., None] * STEEL, 0, 255).astype(np.uint8), "RGB")
    deck = plate.resize((40 * k, 40 * k), Image.LANCZOS).convert("RGBA")
    # The rail: stripes round the deck.
    rail = Image.new("RGBA", (48 * k, 48 * k))
    rd = ImageDraw.Draw(rail)
    for i in range(-48, 96, 8):
        colour = tuple(int(c) for c in (YELLOW if (i // 8) % 2 == 0 else BLACK)) + (255,)
        rd.polygon([(i * k, 0), ((i + 8) * k, 0), ((i + 8 - 48) * k, 48 * k), ((i - 48) * k, 48 * k)], fill=colour)
    img.alpha_composite(rail, (8 * k, 8 * k))
    img.alpha_composite(deck, (12 * k, 12 * k))
    d.rectangle([8 * k, 8 * k, 56 * k - 1, 56 * k - 1], outline=(40, 40, 42, 255), width=k)
    return img.resize((64, 64), Image.LANCZOS)


def main():
    os.makedirs(os.path.join(out, "terrain"), exist_ok=True)
    os.makedirs(os.path.join(out, "icons"), exist_ok=True)
    material().save(os.path.join(out, "terrain/mobile-floor.png"), optimize=True)
    for name, sheet in overlays().items():
        sheet.save(os.path.join(out, f"terrain/mobile-floor-{name}.png"), optimize=True)
    mask = Image.fromarray((inner_corner_mask() * 255).round().astype(np.uint8), "L")
    mask.save(os.path.join(out, "terrain/mobile-floor-inner-corner-mask.png"), optimize=True)
    icon().save(os.path.join(out, "icons/mobile-floor.png"), optimize=True)
    print("rendered the mobile floor")


main()
