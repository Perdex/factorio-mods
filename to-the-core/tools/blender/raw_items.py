"""Icons of the loose materials, in the base game's style for raw resources:
separate pieces spread over the frame, lit from the top left, no outline and
no shadow (as iron ore, stone or calcite). Each has VARIANTS pictures, which
the prototype gives the item for how it looks on belts and on the ground
(prototypes/items.lua); the first is also its icon.

  dust             one soft clump of powder, the winnower's plume colour
  sand             low spills of fine golden sand
  oil-sand         sand soaked dark and glossy with oil, sticking in clumps
  gravel           small angular stones in mixed greys
  iron-granules    a loose scatter of small iron pellets
  copper-granules  the same in copper
  rare-earth-concentrate  ochre clumps
  rare-earth-oxide        low spills of a fine lilac powder

Outputs into <icons>: <name>.png and <name>-1.png .. <name>-3.png, each 64 px
with mipmaps (64, 32, 16 and 8 side by side, as the base game's icons).

Run: python3 tools/blender_render.py raw_items src/graphics/icons [name ...]
"""
import math
import os
import random
import tempfile

import bmesh
import bpy
import numpy as np
from mathutils import Vector, noise

import factorio as f

VARIANTS = 4
SAMPLES = 96
MIPMAPS = (64, 32, 16, 8)
# The base game's light, harder: dark undersides, as its ores have.
LIGHT = dict(f.BASE_LIGHT, sun_strength=6.5, ambient=0.05, ground=0.0, key=(-0.55, -0.5, 0.7),
             fill=((-0.8, 0.3, 0.3), 0.6))
# The frame: one tile, its middle half a tile down; pieces lie within it.
HALF = 0.5


def lump(name, at, size, mat, detail=3, rough=0.25, freq=2.5, flat=False, squash=0.7, seed=0, turn=0.0):
    """A stone or clump: a sphere `size` (rx, ry, rz) pushed in and out by
    noise. `flat`: faceted, for broken stone (few faces, sharp)."""
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=detail, radius=1.0)
    offset = Vector((seed * 7.3, seed * 3.1, seed * 5.7))
    rx, ry, rz = size
    for v in bm.verts:
        n = v.co.normalized()
        k = 1 + rough * noise.noise(n * freq + offset) + rough * 0.4 * noise.noise(n * freq * 3 + offset)
        x, y, z = n.x * k * rx, n.y * k * ry, n.z * k * rz * squash
        c, s = math.cos(turn), math.sin(turn)
        v.co = Vector((x * c - y * s, x * s + y * c, max(z, -0.2 * rz)))
    bm.to_mesh(mesh)
    bm.free()
    ob = f._object(name, mesh, mat, smooth=not flat)
    ob.location = f.to_blender(at[0], at[1], 0.0) + Vector((0, 0, 0.2 * rz))
    return ob


def scatter(rng, count, radius, spread=0.36, gap=1.0, tries=400, round_=False):
    """Where `count` pieces of about `radius` go: apart from each other
    (`gap` x their radii), within the frame (`round_`: within a circle of
    `spread`, not a square). Each is (x, y, r)."""
    placed = []
    for _ in range(tries):
        if len(placed) == count:
            break
        r = radius * rng.uniform(0.75, 1.2)
        x, y = rng.uniform(-spread, spread), rng.uniform(-spread, spread)
        if round_ and math.hypot(x, y) > spread:
            continue
        y += 0.04
        if all(math.hypot(x - px, y - py) > (r + pr) * gap for px, py, pr in placed):
            placed.append((x, y, r))
    return placed


def sheen(mat, weight=1.0, tint=1.0):
    """A velvety look, for powder."""
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Sheen Weight"].default_value = weight
    bsdf.inputs["Sheen Tint"].default_value = (tint, tint, tint, 1)
    return mat


def dust(rng, k):
    mat = sheen(f.material(f"dust {k}", (176, 158, 120), roughness=1.0, grain=0.18, grain_scale=30, bump=1.0),
                0.6)
    # One big soft clod of powder, lumpy all over, crumbs fallen off it.
    lump("dust", (0.0, 0.02), (0.36, 0.32, 0.32), mat, detail=5, rough=0.16, freq=3.5, seed=k, squash=0.7,
         turn=rng.uniform(0, math.pi))
    for i, (x, y, r) in enumerate(scatter(rng, 12, 0.045, spread=0.44, gap=1.0)):
        if math.hypot(x, (y - 0.02) * 1.1) > 0.4:
            lump(f"crumb {i}", (x, y), (r, r, r * 0.8), mat, detail=2, rough=0.25, seed=k * 10 + i)


def centred(spots):
    """The spots moved so their middle is the frame's, for balance."""
    if not spots:
        return spots
    mx = sum(x for x, _, _ in spots) / len(spots)
    my = sum(y for _, y, _ in spots) / len(spots) - 0.04
    return [(x - mx, y - my, r) for x, y, r in spots]


def clumps(rng, k, colour, name, roughness, grain_col=None):
    mat = f.material(f"{name} {k}", colour, roughness=roughness, grain=0.35, grain_scale=140, bump=0.9,
                     tint=grain_col, tint_amount=0.4 if grain_col else 0, tint_scale=40)
    for i, (x, y, r) in enumerate(centred(scatter(rng, 4, 0.2, spread=0.3, gap=0.85))):
        lump(f"{name} {i}", (x, y), (r * 1.1, r * 0.95, r * 0.8), mat, detail=3, rough=0.3, freq=3.0,
             seed=k * 10 + i, turn=rng.uniform(0, math.pi))
    # Loose grains about them.
    for i, (x, y, r) in enumerate(scatter(rng, 6, 0.025, spread=0.44, gap=1.0)):
        lump(f"grain {i}", (x, y), (r, r, r), mat, detail=1, rough=0.2, seed=k * 20 + i)


def sand(rng, k):
    """Not lumps (which look like stones) but low, smooth spills of fine
    grains run together, more grains strewn about them."""
    mat = f.material(f"sand {k}", (226, 186, 110), roughness=0.95, grain=0.45, grain_scale=260, bump=1.2,
                     tint=(176, 132, 70), tint_amount=0.4, tint_scale=60)
    for i, (x, y, r) in enumerate(centred(scatter(rng, 4, 0.17, spread=0.2, gap=0.6, tries=2000))):
        lump(f"sand {i}", (x, y), (r * 1.4, r * 1.2, r * 0.5), mat, detail=4, rough=0.22, freq=2.6,
             squash=0.45, seed=k * 10 + i, turn=rng.uniform(0, math.pi))
    # Grains strewn about, thickest at the spill's edge.
    for i, (x, y, r) in enumerate(scatter(rng, 30, 0.016, spread=0.44, gap=1.0, tries=3000, round_=True)):
        lump(f"grain {i}", (x, y), (r, r, r), mat, detail=1, rough=0.2, seed=k * 20 + i)


def oil_sand(rng, k):
    clumps(rng, k, (54, 42, 30), "oil sand", 0.22, grain_col=(24, 18, 12))


def rare_earth_concentrate(rng, k):
    clumps(rng, k, (176, 140, 70), "rare-earth concentrate", 0.85, grain_col=(116, 86, 44))


def rare_earth_oxide(rng, k):
    """As sand, but a pale lilac powder, the spills lower and smoother."""
    mat = f.material(f"oxide {k}", (186, 168, 208), roughness=0.98, grain=0.3, grain_scale=300, bump=0.8,
                     tint=(150, 132, 178), tint_amount=0.35, tint_scale=60)
    for i, (x, y, r) in enumerate(centred(scatter(rng, 4, 0.17, spread=0.2, gap=0.6, tries=2000))):
        lump(f"oxide {i}", (x, y), (r * 1.4, r * 1.2, r * 0.42), mat, detail=4, rough=0.15, freq=2.2,
             squash=0.4, seed=k * 10 + i, turn=rng.uniform(0, math.pi))
    for i, (x, y, r) in enumerate(scatter(rng, 20, 0.014, spread=0.44, gap=1.0, tries=3000, round_=True)):
        lump(f"grain {i}", (x, y), (r, r, r), mat, detail=1, rough=0.2, seed=k * 20 + i)


def gravel(rng, k):
    greys = [(120, 116, 110), (96, 98, 106), (128, 116, 100), (108, 104, 98), (84, 82, 78)]
    mats = [f.material(f"gravel {k} {i}", c, roughness=0.6, grain=0.45, grain_scale=35, bump=1.0,
                       tint=(60, 56, 52), tint_amount=0.35, tint_scale=18)
            for i, c in enumerate(greys)]
    for i, (x, y, r) in enumerate(scatter(rng, 7, 0.16, spread=0.3, gap=0.8, tries=2000)):
        lump(f"stone {i}", (x, y), (r * 1.15, r * 0.9, r * 0.7), mats[i % len(mats)], detail=2, rough=0.4,
             freq=1.3, flat=True, seed=k * 10 + i, turn=rng.uniform(0, math.pi))


def granules(colour, rust):
    def make(rng, k):
        mat = f.material(f"granule {k}", colour, metallic=0.75, roughness=0.38, grain=0.15, grain_scale=40,
                         bump=0.15, tint=rust, tint_amount=0.3, tint_scale=12)
        # Pellets packed close, filling the frame as the base game's ores do.
        # A clump: touching, a few resting on the others.
        spots = scatter(rng, 18, 0.088, spread=0.37, gap=0.74, tries=6000, round_=True)
        for i, (x, y, r) in enumerate(spots):
            ob = lump(f"pellet {i}", (x, y), (r, r * 0.92, r), mat, detail=2, rough=0.2, freq=2, squash=0.85,
                      seed=k * 30 + i, turn=rng.uniform(0, math.pi))
            if i % 4 == 3:
                ob.location.z += r * 0.8
    return make


ITEMS = {
    "dust": dust,
    "sand": sand,
    "oil-sand": oil_sand,
    "gravel": gravel,
    "iron-granules": granules((162, 170, 186), (128, 82, 52)),
    "copper-granules": granules((232, 116, 54), (70, 128, 100)),
    "rare-earth-concentrate": rare_earth_concentrate,
    "rare-earth-oxide": rare_earth_oxide,
}


def clear():
    for ob in f.models(bpy.context.scene):
        bpy.data.objects.remove(ob)
    for mat in list(bpy.data.materials):
        if not mat.users:
            bpy.data.materials.remove(mat)


def mipmapped(paths, out):
    """The renders at MIPMAPS sizes side by side, tops aligned, as one PNG."""
    images = [bpy.data.images.load(os.path.abspath(p)) for p in paths]
    width, height = sum(MIPMAPS), MIPMAPS[0]
    pixels = np.zeros((height, width, 4), dtype=np.float32)
    x = 0
    for image, size in zip(images, MIPMAPS):
        frame = np.empty(size * size * 4, dtype=np.float32)
        image.pixels.foreach_get(frame)
        # Blender's rows run bottom to top: the image sits at the top.
        pixels[height - size:, x:x + size] = frame.reshape(size, size, 4)
        x += size
    result = bpy.data.images.new("mipmapped", width, height, alpha=True)
    result.pixels.foreach_set(pixels.ravel())
    result.filepath_raw = os.path.abspath(out)
    result.file_format = "PNG"
    result.save()
    for image in images:
        bpy.data.images.remove(image)
    bpy.data.images.remove(result)


def main():
    out, *only = f.args()
    scene = f.new_scene(samples=SAMPLES, **LIGHT)
    f.camera(scene, 1, 1, HALF)
    with tempfile.TemporaryDirectory() as tmp:
        for name, make in ITEMS.items():
            if only and name not in only:
                continue
            for k in range(VARIANTS):
                clear()
                make(random.Random(f"{name} {k}"), k)
                paths = []
                for size in MIPMAPS:
                    path = os.path.join(tmp, f"{name}-{k}-{size}.png")
                    # f.icon renders at 64 px; the smaller sizes again, smaller.
                    if size == MIPMAPS[0]:
                        f.icon(scene, path, 1, HALF)
                    else:
                        scene.render.resolution_x = scene.render.resolution_y = size
                        scene.render.filepath = path
                        bpy.ops.render.render(write_still=True)
                    paths.append(path)
                mipmapped(paths, os.path.join(out, name + (f"-{k}" if k else "") + ".png"))
            print(f"rendered {name}: {VARIANTS} variants")


main()
