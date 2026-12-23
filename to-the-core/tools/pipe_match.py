"""Fit tools/pipe_parts.py's pipe to the base game's, by eye made numbers.

Renders the straight pipe both ways with its shadow under it, as the base
game bakes its in, and scores it against pipe-straight-horizontal.png and
pipe-straight-vertical.png, as an eye would: the mean difference, 0-255, of
the two blurred (shading and shape), plus how far apart their fine texture
is in strength (grain doesn't have to land on the same pixels, only be as
strong). Then hill-climbs PIPE's numbers to lower
that, and prints the best (paste them into pipe_parts.py) and writes a
side-by-side picture: base, ours, and the difference, both ways.

Usage: python3 tools/pipe_match.py <factorio data dir> <comparison.png> [rounds]
"""
import random
import sys

import numpy as np
from PIL import Image, ImageFilter

import pipe_parts
import render3d

data, out = sys.argv[1], sys.argv[2]
rounds = int(sys.argv[3]) if len(sys.argv) > 3 else 0
GROUND = (88, 80, 66)
SHADOW = 0.6


def load(name):
    return np.array(Image.open(f"{data}/base/graphics/entity/pipe/{name}.png").convert("RGBA")).astype(float)


BASE = {"ew": load("pipe-straight-horizontal"), "ns": load("pipe-straight-vertical")}
FACING = {"ew": ((1, 0), (0, 1)), "ns": ((0, -1), (1, 0))}


def ours(look, way):
    scene = render3d.Scene(*FACING[way])
    pipe_parts.straight(scene, way, look)
    picture = np.array(render3d.render(scene, 2, 2, 1)).astype(float)
    shade = np.array(render3d.shadow(scene, 2, 2, 1).convert("LA")).astype(float)[..., 1] * SHADOW
    # The shadow under the picture, as one image.
    alpha = picture[..., 3] / 255
    shadow_alpha = shade / 255 * (1 - alpha)
    total = alpha + shadow_alpha
    rgb = picture[..., :3] * alpha[..., None] / np.maximum(total, 1e-9)[..., None]
    return np.dstack((rgb, total * 255))


def on_ground(image):
    alpha = image[..., 3:4] / 255
    return image[..., :3] * alpha + np.array(GROUND) * (1 - alpha)


def blurred(rgb, radius):
    image = Image.fromarray(rgb.clip(0, 255).astype(np.uint8), "RGB")
    return np.array(image.filter(ImageFilter.GaussianBlur(radius)), dtype=float)


def texture(rgb, mask):
    """How strong the fine texture is where `mask` is: the spread of what a
    light blur takes away."""
    fine = rgb.mean(axis=2) - blurred(rgb, 1.5).mean(axis=2)
    return fine[mask].std()


def score(look):
    total = 0
    for way, base in BASE.items():
        mine = ours(look, way)
        covered = (base[..., 3] > 8) | (mine[..., 3] > 8)
        a, b = on_ground(base), on_ground(mine)
        shading = np.abs(blurred(a, 2) - blurred(b, 2))[covered].mean()
        body = (base[..., 3] > 250) & (mine[..., 3] > 250)
        grain = abs(texture(a, body) - texture(b, body)) * 2
        total += shading + grain
    return total / len(BASE)


def picture(look, path):
    rows = []
    for way, base in BASE.items():
        mine = ours(look, way)
        a, b = on_ground(base), on_ground(mine)
        diff = np.abs(a - b) * 2
        rows.append(np.hstack((a, b, diff.clip(0, 255))))
    sheet = Image.fromarray(np.vstack(rows).astype(np.uint8), "RGB")
    sheet.resize((sheet.width * 3, sheet.height * 3), Image.NEAREST).save(path)


# What to try, and how far a step goes. The shape is measured (pipe_parts.py);
# only the look is fitted, or the search bends the shape to make up for it.
STEPS = {"ambient": 0.03, "diffuse": 0.05, "shine": 0.05, "exponent": 1.5, "grain": 0.02}
COLOURS = ("metal", "rust", "bolt")
VECTORS = {"sun": 0.1}

look = dict(pipe_parts.PIPE)
best = score(look)
print(f"start: {best:.2f}")
rng = random.Random(1)
for i in range(rounds):
    trial = dict(look)
    key = rng.choice(list(STEPS) + list(COLOURS) + list(VECTORS))
    if key in VECTORS:
        vector = list(trial[key])
        axis = rng.randrange(3)
        vector[axis] = round(vector[axis] + rng.choice((-1, 1)) * VECTORS[key], 3)
        trial[key] = tuple(vector)
    elif key in COLOURS:
        channel = rng.randrange(3)
        colour = list(trial[key])
        colour[channel] = int(min(255, max(0, colour[channel] + rng.choice((-12, -6, 6, 12)))))
        trial[key] = tuple(colour)
    else:
        trial[key] = max(0.0, trial[key] + rng.choice((-1, 1)) * STEPS[key] * rng.choice((1, 2)))
    value = score(trial)
    if value < best:
        best, look = value, trial
        print(f"round {i}: {best:.2f} ({key})", flush=True)
print(f"best: {best:.2f}")
print("PIPE = {")
for key, value in look.items():
    print(f'    "{key}": {round(value, 3) if isinstance(value, float) else value},')
print("}")
picture(look, out)
