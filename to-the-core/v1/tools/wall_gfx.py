"""Renders the rock wall tileset for the underground floors.

Rock is a height field: solid rock stands `HEIGHT` tiles tall and drops to the
floor in a rough, steep face wherever it meets open ground. Each rock tile
that touches open ground (also only at a corner) gets one picture, chosen by
which of its eight neighbours are open: the 47 "blob" shapes of
shared/tunnel.lua, `VARIANTS` of each. A tile's height field depends only on
those neighbours and on noise that repeats every tile, so neighbouring
pictures meet without seams.

Seen with render3d.py's camera and sun: height slides things up the screen,
so a picture is the tile plus the rock rising above it. The rock's top fades
to black away from the open ground, into the solid rock (the black void).
The rock's foot reaches `MARGIN` px onto open ground, but no further: where
the ground lies north of a rock tile, the rock may not rise further up the
screen than that, and a picture never covers another rock tile's ground but
the one straight north, which its rising rock stands in front of. How far the
ground lies north of each point blends smoothly between directions, so
neighbouring pictures meet.

Styled after the base game's cliffs: brown rock in angular, flat-lit facets
cracked apart on top, and faces split into vertical columns.

The frame size, margin, columns and variants are repeated in
shared/tunnel.lua (`rock_wall`); change them together.

Usage: python3 wall_gfx.py [out dir]   (default ../src/graphics/entities)
Also writes wall-preview.png there, a sample layout for looking at: give an
out dir outside the mod, or delete it after.
"""
import math
import os
import sys

import numpy as np
from PIL import Image

from render3d import AMBIENT, DIRECT, RISE, SUN

PX = 128  # pixels per tile in the sheet (scale 0.25 in game: 32 px a tile at scale 1)
SS = 2  # supersampling
HEIGHT = 0.8  # tiles
BEVEL = 0.32  # how far into a tile the face reaches before the top
VARIANTS = 4
COLUMNS = 8  # frames per sheet row

# Bits for open neighbours, clockwise from north, as in shared/tunnel.lua.
OFFSETS = [(0, -1), (1, -1), (1, 0), (1, 1), (0, 1), (-1, 1), (-1, 0), (-1, -1)]


def normalise(mask):
    """A diagonal only matters when both sides next to it are rock."""
    for diagonal in (1, 3, 5, 7):
        a, b = (diagonal - 1) % 8, (diagonal + 1) % 8
        if mask & (1 << a) or mask & (1 << b):
            mask &= ~(1 << diagonal)
    return mask


def shapes():
    """The distinct masks, in the order shared/tunnel.lua lists them."""
    seen, order = set(), []
    for mask in range(1, 256):
        shape = normalise(mask)
        if shape not in seen:
            seen.add(shape)
            order.append(shape)
    return order


TOP = math.ceil(RISE * (HEIGHT + 0.12) * PX)  # pixels of rock above the tile
# The rock's foot reaches `FOOT` px onto open ground, rubble a little
# further, so the frame has `MARGIN` px more on the sides and the bottom.
FOOT = 6
MARGIN = 10
FRAME_W, FRAME_H = PX + 2 * MARGIN, TOP + PX + MARGIN


def periodic_noise(rng, cells, n):
    """Smooth noise over one tile, repeating every tile: `cells` lattice
    cells across, sampled n x n."""
    grid = rng.random((cells, cells))
    t = np.arange(n) / n * cells
    i0 = np.floor(t).astype(int)
    f = t - i0
    f = f * f * (3 - 2 * f)
    i1 = (i0 + 1) % cells
    i0 %= cells
    a = grid[i0][:, i0] * (1 - f)[None, :] + grid[i0][:, i1] * f[None, :]
    b = grid[i1][:, i0] * (1 - f)[None, :] + grid[i1][:, i1] * f[None, :]
    return a * (1 - f)[:, None] + b * f[:, None]


def fractal(rng, n, octaves=((4, 0.5), (8, 0.3), (16, 0.2))):
    return sum(weight * periodic_noise(rng, cells, n) for cells, weight in octaves)


N = PX * SS
# Each variant has noise of its own, blending near the tile's edges into
# noise every tile shares (repeating every tile), so edges match.
_t = (np.arange(N) + 0.5) / N
_edge = np.clip(np.minimum(_t, 1 - _t) / 0.18, 0, 1)
_edge = _edge * _edge * (3 - 2 * _edge)
WINDOW = np.outer(_edge, _edge)
SIDES = _edge[None, :]


def blended(shared, own, window):
    return shared * (1 - window) + own * window


SHARED = fractal(np.random.default_rng(1), N)
SHARED_FINE = fractal(np.random.default_rng(2), N, ((16, 0.5), (32, 0.5)))
OWN = [blended(SHARED, fractal(np.random.default_rng(10 + v), N), WINDOW) for v in range(VARIANTS)]
OWN_FINE = [blended(SHARED_FINE, fractal(np.random.default_rng(40 + v), N, ((16, 0.5), (32, 0.5))), WINDOW)
            for v in range(VARIANTS)]

# Face texture: rows are height, columns position along the face; only the
# tile's sides have to match.
FACE_OCTAVES = ((4, 0.3), (8, 0.3), (16, 0.25), (32, 0.15))
FACE_SHARED = fractal(np.random.default_rng(20), N, FACE_OCTAVES)
FACE_OWN = [blended(FACE_SHARED, fractal(np.random.default_rng(21 + v), N, FACE_OCTAVES), SIDES)
            for v in range(VARIANTS)]

ROCK = np.array((0.68, 0.55, 0.40))
ROCK_DARK = np.array((0.30, 0.22, 0.15))


def worley(rng, cells, n):
    """Cellular noise over one tile, repeating every tile: for each sample the
    distance to the nearest and second-nearest of `cells` x `cells` points,
    and the nearest one's index."""
    grid = (np.stack(np.meshgrid(np.arange(cells), np.arange(cells), indexing="ij"), -1)
            + rng.uniform(0.15, 0.85, (cells, cells, 2))).reshape(-1, 2) / cells
    t = (np.arange(n) + 0.5) / n
    py, px = np.meshgrid(t, t, indexing="ij")
    best = np.full((2, n, n), 9.0)
    index = np.zeros((n, n), int)
    for i, (gx, gy) in enumerate(grid):
        dx = np.abs(px - gx)
        dy = np.abs(py - gy)
        dist = np.hypot(np.minimum(dx, 1 - dx), np.minimum(dy, 1 - dy))
        nearer = dist < best[0]
        best[1] = np.where(nearer, best[0], np.minimum(best[1], dist))
        index = np.where(nearer, i, index)
        best[0] = np.where(nearer, dist, best[0])
    return best[0], best[1], index


# Facets: a cell pattern of the variant's own, the shared one near the
# tile's edges, so edges match. Each facet leans its own way.
FACET_CELLS = 7


def facets(seed):
    rng = np.random.default_rng(seed)
    f1, f2, index = worley(rng, FACET_CELLS, N)
    tilt = rng.normal(0, 0.45, (FACET_CELLS * FACET_CELLS, 2))
    shade = rng.uniform(-1, 1, FACET_CELLS * FACET_CELLS)
    return f2 - f1, tilt[index], shade[index]


SHARED_FACETS = facets(30)
OWN_FACETS = []
for _v in range(VARIANTS):
    own = facets(31 + _v)
    inside = WINDOW > 0.5
    OWN_FACETS.append(tuple(np.where(inside[..., None] if a.ndim == 3 else inside, a, b)
                            for a, b in zip(own, SHARED_FACETS)))

# Columns down the faces: `COLUMNS_ACROSS` to a tile, each sticking out its
# own way, with its own shade.
COLUMNS_ACROSS = 9
COLUMN_OUT = [np.random.default_rng(50 + v).uniform(-1, 1, COLUMNS_ACROSS) for v in range(VARIANTS)]
COLUMN_SHADE = [np.random.default_rng(60 + v).uniform(-1, 1, COLUMNS_ACROSS) for v in range(VARIANTS)]
# How high each column stands before the top: crumbled ones stop short.
COLUMN_TOP = [np.random.default_rng(90 + v).choice([1.0, 0.88, 0.72, 0.55], COLUMNS_ACROSS)
              for v in range(VARIANTS)]
# Where each column is broken across, as a share of the rock's height.
COLUMN_BREAK = [np.random.default_rng(70 + v).uniform(0.25, 0.8, COLUMNS_ACROSS) for v in range(VARIANTS)]
# Columns of uneven widths: their edges wander, the same at both tile edges.
WANDER = [0.05 * (periodic_noise(np.random.default_rng(80 + v), 3, N)[0] - 0.5) for v in range(VARIANTS)]


MS = MARGIN * SS
M = MARGIN / PX  # the frame's margin in tiles
M_FOOT = FOOT / PX

# Rubble: stones fallen to the foot of the rock, in a pattern that repeats
# every tile. Each cell of it may hold one, of its own size and shade.
RUBBLE_CELLS = 18
_rubble_rng = np.random.default_rng(100)
_r1, _, _rubble_index = worley(_rubble_rng, RUBBLE_CELLS, N)
_sizes = _rubble_rng.uniform(0.018, 0.045, RUBBLE_CELLS ** 2) * (_rubble_rng.random(RUBBLE_CELLS ** 2) < 0.8)
RUBBLE = np.sqrt(np.clip(_sizes[_rubble_index] ** 2 - _r1 ** 2, 0, None)) * 1.8
RUBBLE_SHADE = _rubble_rng.uniform(-1, 1, RUBBLE_CELLS ** 2)[_rubble_index]
# Chips knocked out of the faces: darker, rougher patches.
CHIPS = fractal(np.random.default_rng(110), N, ((6, 0.5), (12, 0.3), (24, 0.2)))
# The ragged edge where open ground lies north.
RAGGED = periodic_noise(np.random.default_rng(120), 10, N)[0]
# Samples over the tile and the margin around it, in tiles from the tile's
# north-west corner; noise is looked up wrapped, as it repeats every tile.
_xs = (np.arange(N + 2 * MS) - MS + 0.5) / N
PY, PXS = np.meshgrid(_xs, _xs, indexing="ij")
_wrap = (np.arange(N + 2 * MS) - MS) % N
WRAP = np.ix_(_wrap, _wrap)


def square_distance(dx, dy):
    """Distance from each sample to the unit square [dx, dx+1] x [dy, dy+1],
    and its gaps across (x) and up the screen (y: the square's bottom edge
    above the sample)."""
    ex = np.maximum(np.maximum(dx - PXS, PXS - (dx + 1)), 0)
    ey = np.maximum(np.maximum(dy - PY, PY - (dy + 1)), 0)
    return np.hypot(ex, ey), ex, PY - (dy + 1)


def smooth_min(a, b, k=0.12):
    """min(a, b), rounded where they're within k of each other: rock corners
    that stick out into open ground come out rounded, not creased."""
    blend = np.clip(k - np.abs(a - b), 0, None) / k
    return np.minimum(a, b) - blend * blend * k / 4


def render_tile(mask, variant):
    # The ground: which samples stand on which square, and how far into the
    # rock (or, in the margin, how far onto the floor) each one is.
    square_x, square_y = np.floor(PXS).astype(int), np.floor(PY).astype(int)
    own_square = (square_x == 0) & (square_y == 0)
    on_open = np.zeros(PY.shape, bool)
    d_open = np.full(PY.shape, 9.0)
    # How far the rock shows on screen from open ground: open ground to the
    # north sees its top from the far edge, the rising part hidden behind it.
    lip = HEIGHT * RISE - BEVEL
    seen_open = np.full(PY.shape, 9.0)
    cap = np.full(PY.shape, 9.0)
    for bit, (dx, dy) in enumerate(OFFSETS):
        if not mask & (1 << bit):
            continue
        on_open |= (square_x == dx) & (square_y == dy)
        dist, across, up = square_distance(dx, dy)
        north = np.clip(up / np.maximum(dist, 1e-6), 0, 1) if dy == -1 else 0
        d_open = smooth_min(d_open, dist)
        seen_open = smooth_min(seen_open, dist - lip * north)
        if dy == -1:
            # Open ground to the north: the rock may rise only as far up the
            # screen as that ground's edge (and its foot), straight north;
            # beside it, freely. The edge is ragged.
            ragged = 0.035 * (RAGGED[_wrap][None, :] - 0.5)
            cap = np.minimum(cap, (up + M_FOOT + ragged) / RISE + 10 * across)
    d_own, _, _ = square_distance(0, 0)
    d = d_open + M_FOOT - d_own
    d_frame = d_open + M - d_own
    # Drawn only on its own tile and the open ground around it, as far as
    # the frame's margin, and tapering rubble to nothing at its edge.
    ground = (own_square | on_open) & (d_frame > 0)

    # Along the face: x where it runs east-west, y where it runs north-south,
    # from which way the distance to open ground grows, turning smoothly
    # round corners.
    gy, gx = np.gradient(d)
    east_west = gy * gy / np.maximum(gx * gx + gy * gy, 1e-12)
    east_west = np.clip((east_west - 0.5) / 0.3 + 0.5, 0, 1)
    wander = WANDER[variant][_wrap]
    along = east_west * (PXS + wander[None, :]) + (1 - east_west) * (PY + wander[:, None])
    column = np.floor(along * COLUMNS_ACROSS).astype(int) % COLUMNS_ACROSS
    seam = np.abs(along * COLUMNS_ACROSS - np.round(along * COLUMNS_ACROSS))

    own_noise, own_fine = OWN[variant][WRAP], OWN_FINE[variant][WRAP]
    rough = 1.3 * (own_noise - 0.5)
    # Chips knocked out of the faces: set back into the rock, darker.
    chips = np.clip((CHIPS[WRAP] - 0.55) / 0.06, 0, 1)
    # Jagged faces: columns stand out by turns and the noise moves the rest,
    # but the rock always meets the floor at its foot.
    jag = (rough * 0.12 + COLUMN_OUT[variant][column] * 0.07 - chips * 0.06) * np.clip(d / 0.12, 0, 1)
    reach = np.clip((d + jag) / BEVEL, 0, 1)
    crack_lines, tilt, facet_shade = (a[WRAP] for a in OWN_FACETS[variant])
    # Bumps on the top only: on the steep faces they'd catch the light in
    # streaks that repeat every tile.
    # Crumbled columns stop short of the top and step up to it at the back.
    column_top = COLUMN_TOP[variant][column]
    profile = reach ** 0.6 * (column_top + (1 - column_top) * reach ** 10)
    h = HEIGHT * profile + (0.06 * (own_fine - 0.5) + 0.05 * rough) * reach ** 6
    # Rubble at the foot, on the floor and against the face.
    near_foot = np.clip(1 - d / 0.25, 0, 1) * np.clip(d_frame / (M - M_FOOT), 0, 1)
    rubble = RUBBLE[WRAP] * near_foot
    h = np.maximum(h, rubble)
    h = np.clip(np.minimum(h, cap), 0, None)
    ground &= (d > 0) | (rubble > 0.002)

    # Shading from the height field's slope, each facet of the top leaning
    # its own way.
    step = 1 / N
    hy, hx = np.gradient(h, step)
    top = reach ** 3
    hx = hx + tilt[..., 0] * top
    hy = hy + tilt[..., 1] * top
    normal = np.stack([-hx, -hy, np.ones_like(h)], axis=-1)
    normal /= np.linalg.norm(normal, axis=-1, keepdims=True)
    light = AMBIENT + DIRECT * np.clip(normal @ SUN, 0, None)

    # Rock colour. The faces are textured by height and position along the
    # face, and split into columns; the top by its facets and ground position.
    face = 1 - reach ** 4
    texture_rows = np.clip((h / (HEIGHT + 0.1)) * (N - 1), 0, N - 1).astype(int)
    texture_columns = np.broadcast_to(_wrap[None, :], texture_rows.shape)
    face_grain = 0.5 + 1.4 * (FACE_OWN[variant][texture_rows, texture_columns] - 0.5)
    column_shade = COLUMN_SHADE[variant][column]
    grain = 0.5 + 0.6 * (own_fine - 0.5) + 0.8 * (own_noise - 0.5)
    texture = (face * (0.25 * column_shade + 0.5 * (face_grain - 0.5) - 0.4 * chips)
               + (1 - face) * (0.5 * (grain - 0.5) + 0.18 * facet_shade - 0.15 * chips))
    on_rubble = (rubble > 0.002) & (rubble >= h - 1e-6)
    texture = np.where(on_rubble, 0.3 * RUBBLE_SHADE[WRAP] - 0.05, texture)
    mix = np.clip(0.5 + texture, 0, 1)
    colour = ROCK_DARK[None, None, :] * (1 - mix[..., None]) + ROCK[None, None, :] * mix[..., None]
    colour *= light[..., None]
    # Cracks: between the top's facets and between the face's columns.
    cracks = np.clip(1 - crack_lines / 0.03, 0, 1) * (1 - face) * ~on_rubble
    cracks = np.maximum(cracks, np.clip(1 - seam / 0.06, 0, 1) * face * np.clip(d / 0.05, 0, 1))
    broken = np.abs(h / HEIGHT - COLUMN_BREAK[variant][column])
    cracks = np.maximum(cracks, np.clip(1 - broken / 0.025, 0, 1) * face * np.clip(d / 0.05, 0, 1))
    colour *= (1 - 0.55 * cracks)[..., None]
    # Into the rock, the top fades to the void's black, by how far it shows on
    # screen from the open ground.
    seen = seen_open + M_FOOT - d_own
    inner = np.clip((seen - BEVEL) / 0.1, 0, 1)
    colour *= (1 - 0.5 * inner)[..., None]
    fade = np.clip(1 - (seen - BEVEL) / 0.45, 0, 1) ** 1.4
    colour *= fade[..., None]

    # Each screen pixel shows the nearest (southmost) sample whose rock, from
    # its foot up to its top, reaches it.
    height_px, width_px = FRAME_H * SS, FRAME_W * SS
    foot = PY * N + TOP * SS  # screen row of each sample's ground
    projected = np.where(ground, foot - RISE * h * N, np.inf)
    rows = np.arange(height_px)[:, None, None] + 0.5
    covers = (projected[None, :, :] <= rows) & (foot[None, :, :] + 1 >= rows)
    owner = covers.shape[1] - 1 - np.argmax(covers[:, ::-1, :], axis=1)
    covered = covers.any(axis=1)
    # Only over its own tile, open ground, and the rock straight north.
    pixel_y = (np.arange(height_px) - TOP * SS + 0.5) / N
    pixel_square_y = np.floor(pixel_y).astype(int)[:, None]
    pixel_square_x = np.floor(_xs).astype(int)[None, :]
    allowed = (pixel_square_x == 0) & (pixel_square_y >= -1)
    for bit, (dx, dy) in enumerate(OFFSETS):
        if mask & (1 << bit):
            allowed |= (pixel_square_x == dx) & (pixel_square_y == dy)
            if (dx, dy) == (0, -1):
                allowed &= ~((pixel_square_x == 0) & (pixel_y[:, None] < -M))
    covered &= allowed
    image = np.zeros((height_px, width_px, 4))
    image_columns = np.broadcast_to(np.arange(width_px)[None, :], owner.shape)
    image[..., :3] = colour[owner, image_columns]
    image[..., 3] = covered
    image[..., :3] *= image[..., 3:4]
    # Down to the sheet's resolution, premultiplied.
    image = image.reshape(FRAME_H, SS, FRAME_W, SS, 4).mean(axis=(1, 3))
    alpha = image[..., 3:4]
    image[..., :3] = np.where(alpha > 0, image[..., :3] / np.maximum(alpha, 1e-6), 0)
    return Image.fromarray((np.clip(image, 0, 1) * 255).astype(np.uint8), "RGBA")


def preview(frames, order, path):
    """A sample of tunnels: '#' rock, '.' open."""
    layout = [
        "####################",
        "####################",
        "###......###########",
        "###......###########",
        "###..##..######..###",
        "###..##.........####",
        "###..##.........####",
        "###......###.#######",
        "########.###.#######",
        "########.....#######",
        "####################",
        "####################",
    ]
    rows, cols = len(layout), len(layout[0])

    def is_open(x, y):
        return 0 <= y < rows and 0 <= x < cols and layout[y][x] == "."

    canvas = Image.new("RGBA", (cols * PX, rows * PX + TOP), (0, 0, 0, 255))
    floor = Image.new("RGBA", (PX, PX), (92, 76, 58, 255))
    for y in range(rows):
        for x in range(cols):
            if is_open(x, y):
                canvas.paste(floor, (x * PX, y * PX + TOP))
    for y in range(rows):
        for x in range(cols):
            if is_open(x, y):
                continue
            mask = 0
            for bit, (dx, dy) in enumerate(OFFSETS):
                if is_open(x + dx, y + dy):
                    mask |= 1 << bit
            mask = normalise(mask)
            if mask:
                frame = frames[order.index(mask) * VARIANTS + (x * 7 + y * 3) % VARIANTS]
                canvas.alpha_composite(frame, (x * PX - MARGIN, y * PX))
    canvas.convert("RGB").resize((cols * PX // 2, (rows * PX + TOP) // 2)).save(path)


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), "../src/graphics/entities")
    order = shapes()
    frames = [render_tile(mask, variant) for mask in order for variant in range(VARIANTS)]
    count = len(frames)
    sheet = Image.new("RGBA", (COLUMNS * FRAME_W, math.ceil(count / COLUMNS) * FRAME_H))
    for index, frame in enumerate(frames):
        sheet.paste(frame, (index % COLUMNS * FRAME_W, index // COLUMNS * FRAME_H))
    sheet.save(os.path.join(out, "rock-wall.png"), optimize=True)
    preview(frames, order, os.path.join(out, "wall-preview.png"))
    print(f"{len(order)} shapes x {VARIANTS}: {count} frames of {FRAME_W}x{FRAME_H} ({TOP} px above the tile), "
          f"sheet {sheet.size}")


if __name__ == "__main__":
    main()
