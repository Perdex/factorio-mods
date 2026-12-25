"""A small 3D renderer, so that sprites share one camera and one sun.

Build a Scene out of boxes, wedges, cylinders and rings, then render() it to a
sprite and shadow() it to its shadow layer. x runs east, y south and z up, in
tiles, with (0, 0, 0) on the ground at the middle of the footprint.

The camera is the game's: a tile on the ground is a square on the screen, and
height slides things up it. The sun stands to the west, as the game's does, so
shadows fall straight east. Change those here and everything follows.

render() and shadow() go to Blender (tools/blender/render3d_scene.py): the
same camera, sun and colours, with real shadows and occlusion, smooth
surfaces and outlines. RENDER3D_BACKEND=numpy renders here instead, the way
it was before Blender.
"""
import json
import math
import os
import subprocess
import tempfile

import numpy as np
from PIL import Image, ImageFilter

BACKEND = os.environ.get("RENDER3D_BACKEND", "blender")

TILE = 64
SS = 4
# Tiles up the screen per tile of height.
RISE = 0.7
SUN = np.array((-0.5, 0.0, 0.77))
SUN = SUN / np.linalg.norm(SUN)
AMBIENT, DIRECT = 0.55, 0.6
# Along this, points land on the same pixel; further along is nearer the camera.
VIEW = np.array((0, RISE, 1.0))
OUTLINE = 0.5
# Towards the camera, and halfway between it and the sun: where shine is.
TO_CAMERA = VIEW / np.linalg.norm(VIEW)
HALFWAY = (SUN + TO_CAMERA) / np.linalg.norm(SUN + TO_CAMERA)


class Material:
    """A surface lit more like the base game's art than the flat default:
    darker in shade, a shine where the sun glints, and a mottled grain.
    `colour` is the surface in full light. Opt-in: pass one where a colour
    goes; plain colours render as before."""

    def __init__(self, colour, ambient=0.25, diffuse=0.8, shine=0.5, exponent=10, grain=0.0, sun=None):
        self.colour = colour
        self.ambient, self.diffuse = ambient, diffuse
        self.shine, self.exponent = shine, exponent
        self.grain = grain
        # Its own light, for shading only (shadows keep the scene's sun): the
        # base game's art is lit from the north-west.
        self.sun = SUN if sun is None else np.array(sun, dtype=float) / np.linalg.norm(sun)
        halfway = self.sun + TO_CAMERA
        self.halfway = halfway / np.linalg.norm(halfway)

    def light(self, normals):
        """Light for unit normals (n x 3): a multiplier, and an added shine."""
        facing = np.clip(normals @ self.sun, 0, None)
        glint = np.clip(normals @ self.halfway, 0, None) ** self.exponent
        return self.ambient + self.diffuse * facing, self.shine * glint * 255


class Scene:
    """`forward` and `right` say where a model's u and v axes point on the
    ground, so one model can be built facing each way."""

    def __init__(self, forward=(1, 0), right=(0, 1)):
        self.forward, self.right = forward, right
        self.triangles = []

    def point(self, u, v, z):
        return (u * self.forward[0] + v * self.right[0], u * self.forward[1] + v * self.right[1], z)

    def direction(self, u, v, z):
        """A direction (a normal) from model axes to the world's."""
        return (u * self.forward[0] + v * self.right[0], u * self.forward[1] + v * self.right[1], z)

    def quad(self, a, b, c, d, colour, glow=False, normals=None):
        """Corners in order round the edge, as (u, v, z). `colour` may be a
        Material; `normals` (one per corner, model axes) make it shade
        smoothly across, as a curved surface."""
        a, b, c, d = (self.point(*p) for p in (a, b, c, d))
        material = colour if isinstance(colour, Material) else None
        rgb = material.colour if material else colour
        n = [self.direction(*x) for x in normals] if normals else None
        self.triangles.append((a, b, c, rgb, glow, material, (n[0], n[1], n[2]) if n else None))
        self.triangles.append((a, c, d, rgb, glow, material, (n[0], n[2], n[3]) if n else None))

    def block(self, back, front, left, right, low, top_back, top_front, colour, glow=False):
        """A block whose top slopes from `top_back` to `top_front` along u."""
        lo = [(back, left, low), (back, right, low), (front, right, low), (front, left, low)]
        hi = [(back, left, top_back), (back, right, top_back), (front, right, top_front), (front, left, top_front)]
        self.quad(*hi, colour, glow)
        self.quad(*lo, colour, glow)
        for i in range(4):
            j = (i + 1) % 4
            self.quad(lo[i], lo[j], hi[j], hi[i], colour, glow)

    def box(self, u0, u1, v0, v1, z0, z1, colour, glow=False):
        self.block(u0, u1, v0, v1, z0, z1, z1, colour, glow)

    def beam(self, cu, cv, angle, inner, outer, half_width, z0, z1, colour):
        """A box reaching from `inner` to `outer` out of (cu, cv) at `angle`."""
        c, s = math.cos(angle), math.sin(angle)

        def at(along, across, z):
            return (cu + along * c - across * s, cv + along * s + across * c, z)

        lo = [at(inner, -half_width, z0), at(outer, -half_width, z0), at(outer, half_width, z0), at(inner, half_width, z0)]
        hi = [(p[0], p[1], z1) for p in lo]
        self.quad(*hi, colour)
        for i in range(4):
            j = (i + 1) % 4
            self.quad(lo[i], lo[j], hi[j], hi[i], colour)

    def ring(self, cu, cv, outer, inner, z0, z1, colour, sides=32, turn=0.0, top=None, glow=False):
        """A tube, or a solid cylinder with inner 0. `top` is its top's colour,
        or a function of the side's index for a patterned top. `glow`: lit
        from within, not by the sun."""
        for i in range(sides):
            a0 = turn + 2 * math.pi * i / sides
            a1 = turn + 2 * math.pi * (i + 1) / sides
            ca0, sa0, ca1, sa1 = math.cos(a0), math.sin(a0), math.cos(a1), math.sin(a1)

            def rim(radius, cos, sin, z):
                return (cu + radius * cos, cv + radius * sin, z)

            # Smooth round (only a Material uses these).
            out0, out1 = (ca0, sa0, 0), (ca1, sa1, 0)
            self.quad(rim(outer, ca0, sa0, z0), rim(outer, ca1, sa1, z0), rim(outer, ca1, sa1, z1), rim(outer, ca0, sa0, z1),
                      colour, glow, normals=(out0, out1, out1, out0))
            if inner > 0:
                in0, in1 = (-ca0, -sa0, 0), (-ca1, -sa1, 0)
                self.quad(rim(inner, ca0, sa0, z0), rim(inner, ca1, sa1, z0), rim(inner, ca1, sa1, z1), rim(inner, ca0, sa0, z1),
                          colour, glow, normals=(in0, in1, in1, in0))
            face = top(i) if callable(top) else (top or colour)
            self.quad(rim(inner, ca0, sa0, z1), rim(inner, ca1, sa1, z1), rim(outer, ca1, sa1, z1), rim(outer, ca0, sa0, z1),
                      face, glow)

    def cylinder(self, cu, cv, radius, z0, z1, colour, sides=32, turn=0.0, top=None, glow=False):
        self.ring(cu, cv, radius, 0, z0, z1, colour, sides, turn, top, glow)

    def lying_cylinder(self, axis, centre, radius, half_length, colour, sides=24, turn=0.0, cap=None, glow=False):
        """A cylinder on its side, along u or v (`axis`), `half_length` each
        way of `centre` (u, v, z); `cap(i)` colours the end caps' wedges."""
        cu, cv, cz = centre

        def at(along, r, angle):
            across, up = r * math.cos(angle), r * math.sin(angle)
            if axis == "u":
                return (cu + along, cv + across, cz + up)
            return (cu + across, cv + along, cz + up)

        def normal(angle):
            across, up = math.cos(angle), math.sin(angle)
            return (0, across, up) if axis == "u" else (across, 0, up)

        for i in range(sides):
            a0 = turn + 2 * math.pi * i / sides
            a1 = turn + 2 * math.pi * (i + 1) / sides
            self.quad(at(-half_length, radius, a0), at(half_length, radius, a0), at(half_length, radius, a1),
                      at(-half_length, radius, a1), colour, glow,
                      normals=(normal(a0), normal(a0), normal(a1), normal(a1)))
            face = cap(i) if cap else colour
            for end in (-half_length, half_length):
                middle, edge0, edge1 = at(end, 0, 0), at(end, radius, a0), at(end, radius, a1)
                self.quad(middle, edge0, edge1, edge1, face, glow)

    def strut(self, a, b, half, colour):
        """A square beam from point a to point b (u, v, z), `half` its half
        width: legs, braces, pipes at any slant."""
        a, b = np.array(a, dtype=float), np.array(b, dtype=float)
        along = b - a
        along /= np.linalg.norm(along)
        helper = np.array((0.0, 0.0, 1.0)) if abs(along[2]) < 0.9 else np.array((1.0, 0.0, 0.0))
        side = np.cross(along, helper)
        side /= np.linalg.norm(side)
        up = np.cross(side, along)
        corners = [side * half + up * half, -side * half + up * half, -side * half - up * half, side * half - up * half]
        for i in range(4):
            j = (i + 1) % 4
            self.quad(tuple(a + corners[i]), tuple(b + corners[i]), tuple(b + corners[j]), tuple(a + corners[j]), colour)
        self.quad(*(tuple(a + c) for c in corners), colour)
        self.quad(*(tuple(b + c) for c in corners), colour)


def fill(triangle, width, height, want_depth=False, want_weights=False):
    """The pixels of a screen triangle: indices, depth if wanted, and the
    corners' weights at each (for blending normals) if wanted."""
    (x0, y0), (x1, y1), (x2, y2) = triangle[:3]
    left, right = max(int(min(x0, x1, x2)), 0), min(int(max(x0, x1, x2)) + 2, width)
    top, bottom = max(int(min(y0, y1, y2)), 0), min(int(max(y0, y1, y2)) + 2, height)
    area = (x1 - x0) * (y2 - y0) - (x2 - x0) * (y1 - y0)
    if left >= right or top >= bottom or abs(area) < 1e-9:
        return None
    xs, ys = np.meshgrid(np.arange(left, right) + 0.5, np.arange(top, bottom) + 0.5)
    w0 = ((x1 - xs) * (y2 - ys) - (x2 - xs) * (y1 - ys)) / area
    w1 = ((x2 - xs) * (y0 - ys) - (x0 - xs) * (y2 - ys)) / area
    w2 = 1 - w0 - w1
    inside = (w0 >= 0) & (w1 >= 0) & (w2 >= 0)
    row, col = np.nonzero(inside)
    row, col = row + top, col + left
    if not want_depth:
        return row, col
    d0, d1, d2 = triangle[3:6]
    depth = (w0 * d0 + w1 * d1 + w2 * d2)[inside]
    if want_weights:
        return row, col, depth, (w0[inside], w1[inside], w2[inside])
    return row, col, depth


def _blender(scene, mode, width, height, ground, outline=True):
    """The scene rendered in Blender: the sprite, or the shadow's mask."""
    import blender_render
    here = os.path.dirname(os.path.abspath(__file__))
    keys, specs = {}, []
    points, normals, smooth, material = [], [], [], []
    for a, b, c, colour, glow, mat, corner in scene.triangles:
        key = (tuple(int(round(v)) for v in colour), bool(glow), id(mat) if mat else None)
        if key not in keys:
            keys[key] = len(specs)
            specs.append({"colour": list(key[0]), "glow": key[1], "material": None if mat is None else {
                "ambient": mat.ambient, "diffuse": mat.diffuse, "shine": mat.shine,
                "exponent": mat.exponent, "grain": mat.grain, "sun": list(mat.sun)}})
        points.append((a, b, c))
        normals.append(corner if corner else ((0, 0, 0),) * 3)
        smooth.append(corner is not None)
        material.append(keys[key])
    look = "base" if any(spec["material"] for spec in specs) else "render3d"
    with tempfile.TemporaryDirectory() as work:
        np.savez(f"{work}/scene.npz", points=np.array(points, dtype=float).reshape(-1, 3, 3),
                 normals=np.array(normals, dtype=float).reshape(-1, 3, 3), smooth=np.array(smooth),
                 material=np.array(material, dtype=np.int32))
        with open(f"{work}/scene.json", "w") as handle:
            json.dump({"mode": mode, "width": width, "height": height, "ground": ground, "look": look,
                       "outline": outline, "materials": specs}, handle)
        command = [blender_render.find_blender(), "--background", "--factory-startup", "--python-exit-code", "1",
                   "--python-expr", f"import sys; sys.path.insert(0, {os.path.join(here, 'blender')!r})",
                   "--python", os.path.join(here, "blender", "render3d_scene.py"), "--",
                   f"{work}/scene.npz", f"{work}/scene.json", f"{work}/out.png"]
        result = subprocess.run(command, capture_output=True, text=True)
        if result.returncode:
            raise RuntimeError(f"Blender failed:\n{result.stdout[-3000:]}\n{result.stderr[-3000:]}")
        image = Image.open(f"{work}/out.png").convert("RGBA")
        image.load()
    size = (round(width * TILE), round(height * TILE))
    return image if image.size == size else image.resize(size, Image.LANCZOS)


def render(scene, width, height, ground):
    """The scene as an RGBA image `width` x `height` tiles, with the middle of
    the footprint `ground` tiles down from the top."""
    if BACKEND == "blender":
        return _blender(scene, "sprite", width, height, ground)
    scale = TILE * SS
    w, h = width * scale, height * scale
    colours = np.zeros((h, w, 3))
    depth = np.full((h, w), -np.inf)
    grained = np.zeros((h, w))
    for a, b, c, colour, glow, material, normals in scene.triangles:
        points = np.array((a, b, c), dtype=float)
        normal = np.cross(points[1] - points[0], points[2] - points[0])
        size = np.linalg.norm(normal)
        if size < 1e-12:
            continue
        normal = normal / size
        if normal @ VIEW < 0:
            normal = -normal
        xs = points[:, 0] * scale + w / 2
        ys = (points[:, 1] - points[:, 2] * RISE + ground - height / 2) * scale + h / 2
        depths = points @ VIEW
        found = fill((*zip(xs, ys), *depths), w, h, True, True)
        if found is None:
            continue
        row, col, z, weights = found
        nearer = z > depth[row, col]
        row, col = row[nearer], col[nearer]
        depth[row, col] = z[nearer]
        if material is None or glow:
            light = 1.0 if glow else AMBIENT + DIRECT * max(0.0, float(normal @ SUN))
            colours[row, col] = np.minimum(np.array(colour) * light, 255)
            grained[row, col] = 0
            continue
        if normals:
            corner = np.array(normals, dtype=float)
            corner /= np.linalg.norm(corner, axis=1, keepdims=True)
            # Normals face the camera's side, as the face does.
            corner[corner @ VIEW < 0] *= -1
            blended = (weights[0][nearer, None] * corner[0] + weights[1][nearer, None] * corner[1]
                       + weights[2][nearer, None] * corner[2])
            blended /= np.maximum(np.linalg.norm(blended, axis=1, keepdims=True), 1e-9)
        else:
            blended = np.repeat(normal[None, :], len(row), axis=0)
        times, plus = material.light(blended)
        colours[row, col] = np.clip(np.array(colour)[None, :] * times[:, None] + plus[:, None], 0, 255)
        grained[row, col] = material.grain
    solid = np.isfinite(depth)
    # A mottled grain over materials that ask for it: soft blotches, the
    # same each render.
    if grained.any():
        noise = np.random.default_rng(7).standard_normal((h // SS + 2, w // SS + 2))
        noise = np.array(Image.fromarray(((noise * 40) + 128).clip(0, 255).astype(np.uint8)).resize(
            (w, h), Image.BICUBIC).filter(ImageFilter.GaussianBlur(SS * 0.3)), dtype=float)
        noise = (noise - noise.mean()) / max(noise.std(), 1e-9)
        colours *= (1 + grained * noise)[..., None]
        colours = colours.clip(0, 255)
    # Dark lines where the depth jumps, between parts and round the outside.
    filled = np.where(solid, depth, -10.0)
    edges = np.zeros((h, w), dtype=bool)
    for axis in (0, 1):
        for step in (SS, -SS):
            edges |= np.abs(filled - np.roll(filled, step, axis=axis)) > 0.03
    colours[edges & solid] *= OUTLINE
    rgba = np.dstack((colours, solid * 255.0)).astype(np.uint8)
    image = Image.fromarray(rgba, "RGBA").convert("RGBa")
    return image.resize((width * TILE, height * TILE), Image.LANCZOS).convert("RGBA")


def shadow(scene, width, height, ground, blur=1.5):
    """The scene's shadow on the ground, same size as render()'s."""
    if BACKEND == "blender":
        alpha = _blender(scene, "shadow", width, height, ground).split()[3]
        # The sun's own soft edge does most of what the blur did.
        alpha = alpha.filter(ImageFilter.GaussianBlur(blur / 2))
        result = Image.new("LA", alpha.size, (0, 0))
        result.putalpha(alpha)
        return result
    scale = TILE * SS
    w, h = width * scale, height * scale
    mask = np.zeros((h, w), dtype=bool)
    for a, b, c, *_ in scene.triangles:
        points = np.array((a, b, c), dtype=float)
        xs = (points[:, 0] - points[:, 2] * SUN[0] / SUN[2]) * scale + w / 2
        ys = (points[:, 1] - points[:, 2] * SUN[1] / SUN[2] + ground - height / 2) * scale + h / 2
        found = fill(tuple(zip(xs, ys)), w, h)
        if found is not None:
            mask[found] = True
    image = Image.fromarray(mask.astype(np.uint8) * 255, "L").resize((width * TILE, height * TILE), Image.LANCZOS)
    alpha = image.filter(ImageFilter.GaussianBlur(blur))
    result = Image.new("LA", alpha.size, (0, 0))
    result.putalpha(alpha)
    return result


def icon(image, size=64):
    """A square crop round what's drawn, scaled to an icon."""
    left, top, right, bottom = image.getbbox()
    side = max(right - left, bottom - top) + 4
    x, y = (left + right - side) // 2, (top + bottom - side) // 2
    return image.crop((x, y, x + side, y + side)).resize((size, size), Image.LANCZOS)
