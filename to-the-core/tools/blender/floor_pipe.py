"""The floor pipe's bottom end (prototypes/transfer.lua): a junction on the
floor where the side pipes meet, and from it a pipe rising to the ceiling,
with a window showing what's in it. In the base game's pipe metal.

Outputs into <out> (64 px a tile, scale 0.5):
  floor-pipe-bottom.png             FRAME tiles, the sprite; its glass is
                                    see-through so the fluid drawn behind shows
  floor-pipe-bottom-window.png      WINDOW_FRAME tiles round the window's
                                    middle: the pipe's inside seen through it
                                    (window_background, which the engine
                                    centres on window_bounding_box)
  floor-pipe-bottom-shadow.png      SHADOW_FRAME tiles
and prints the window's bounding box for prototypes/transfer.lua.

Run: python3 tools/blender_render.py floor_pipe <out>
"""
import math

import bpy
import bmesh

import factorio as f

FRAME = (2, 3.5, 2.75)          # width, height, ground (tiles)
SHADOW_FRAME = (5, 2, 1)
WINDOW_FRAME = (0.5, 0.875)

# The base game's pipe: 0.58 tiles across, flanges 0.77 (tools/pipe_parts.py).
RADIUS = 0.29
FLANGE = 0.385
METAL, RUST, BOLT = (140, 135, 112), (92, 62, 38), (56, 40, 24)

# The base game's look (factorio.BASE_LIGHT); the fill a little stronger, as
# this is all upright walls.
LIGHT = dict(f.BASE_LIGHT, fill=((-0.8, 0.3, 0.3), 3.5))

HUB_RADIUS, HUB_TOP = 0.34, 0.42
TOP = 2.3
# The window: round the side facing the camera, leaning to the lit west.
WINDOW_FROM, WINDOW_TO = math.radians(82), math.radians(152)
WINDOW_LOW, WINDOW_HIGH = 1.0, 1.75


def materials():
    metal = f.material("metal", METAL, metallic=0.35, roughness=0.25, grain=0.3, grain_scale=25, bump=0.12,
                       specular=1.0)
    rust = f.material("rust", RUST, metallic=0.4, roughness=0.6, grain=0.18, grain_scale=40, bump=0.15,
                      tint=(80, 54, 32), tint_amount=0.4)
    bolt = f.material("bolt", BOLT, metallic=0.5, roughness=0.5)
    # Glass, mostly see-through, so the fluid behind (drawn under the
    # sprite) shows; a sheen of reflection on it. See-through by holding
    # out, not by transparency: what's behind it in the model (the pipe's
    # far wall) mustn't show.
    glass = bpy.data.materials.new("glass")
    glass.use_nodes = True
    nodes, links = glass.node_tree.nodes, glass.node_tree.links
    out = nodes["Material Output"]
    nodes.remove(nodes["Principled BSDF"])
    clear = nodes.new("ShaderNodeHoldout")
    shine = nodes.new("ShaderNodeBsdfGlossy")
    shine.inputs["Color"].default_value = f.srgb((40, 44, 46))
    shine.inputs["Roughness"].default_value = 0.15
    mix = nodes.new("ShaderNodeMixShader")
    mix.inputs["Fac"].default_value = 0.35
    links.new(clear.outputs[0], mix.inputs[1])
    links.new(shine.outputs[0], mix.inputs[2])
    links.new(mix.outputs[0], out.inputs["Surface"])
    # Lit as if by the window: no light gets in, in the model.
    inside = f.material("inside", (120, 116, 96), roughness=0.6, grain=0.15, emission=1.0)
    return metal, rust, bolt, glass, inside


def flange(name, z0, z1, mat, bolt, bolts_on_top=True):
    f.cylinder(name, (0, 0, z0), FLANGE, z1 - z0, mat)
    face = z1 if bolts_on_top else z0 - 0.025
    f.ring_of(name + " bolt", (0, 0), (FLANGE + RADIUS) / 2 + 0.01, 10,
              lambda n, x, y: f.cylinder(n, (x, y, face), 0.024, 0.025, bolt, sides=6))


def riser_with_window(metal, rust, glass):
    """The rising pipe as a mesh with a window cut in it: the glass set in a
    little, a rusty frame round the opening."""
    sides = 72
    inset = 0.02
    mesh = bpy.data.meshes.new("riser")
    bm = bmesh.new()

    def in_window(a):
        a %= 2 * math.pi
        return WINDOW_FROM - 1e-6 <= a <= WINDOW_TO + 1e-6

    def v(r, a, z):
        # Game coordinates to Blender's (y flipped).
        return bm.verts.new((r * math.cos(a), -r * math.sin(a), z))

    heights = [HUB_TOP, WINDOW_LOW, WINDOW_HIGH, TOP]
    # Angles: evenly round, with the window's edges exactly on it.
    angles = sorted({2 * math.pi * i / sides for i in range(sides)} | {WINDOW_FROM, WINDOW_TO})
    for k in range(3):
        z0, z1 = heights[k], heights[k + 1]
        for i, a0 in enumerate(angles):
            a1 = angles[(i + 1) % len(angles)] + (2 * math.pi if i + 1 == len(angles) else 0)
            mid = (a0 + a1) / 2
            if k == 1 and in_window(mid):
                r = RADIUS - inset
                face = bm.faces.new((v(r, a0, z0), v(r, a1, z0), v(r, a1, z1), v(r, a0, z1)))
                face.material_index = 1
                continue
            face = bm.faces.new((v(RADIUS, a0, z0), v(RADIUS, a1, z0), v(RADIUS, a1, z1), v(RADIUS, a0, z1)))
            face.material_index = 0
            face.smooth = True
    # The window's reveal: its sides, sill and lintel, from the surface in.
    r0, r1 = RADIUS, RADIUS - inset
    for a in (WINDOW_FROM, WINDOW_TO):
        face = bm.faces.new((v(r0, a, WINDOW_LOW), v(r1, a, WINDOW_LOW), v(r1, a, WINDOW_HIGH), v(r0, a, WINDOW_HIGH)))
        face.material_index = 2
    for i, a0 in enumerate(angles):
        if i + 1 == len(angles):
            break
        a1 = angles[i + 1]
        if not in_window((a0 + a1) / 2):
            continue
        for z in (WINDOW_LOW, WINDOW_HIGH):
            face = bm.faces.new((v(r0, a0, z), v(r0, a1, z), v(r1, a1, z), v(r1, a0, z)))
            face.material_index = 2
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    ob = bpy.data.objects.new("riser", mesh)
    bpy.context.scene.collection.objects.link(ob)
    for mat in (metal, glass, rust):
        mesh.materials.append(mat)
    for poly in mesh.polygons:
        poly.use_smooth = poly.material_index == 0
    return ob


def back_wall(mat):
    """The far side of the pipe's inside, facing in: what the window looks
    onto."""
    mesh = bpy.data.meshes.new("inside")
    bm = bmesh.new()
    r, steps = RADIUS - 0.02, 32
    start, end = WINDOW_FROM + math.pi - 0.8, WINDOW_TO + math.pi + 0.8
    low = [bm.verts.new((r * math.cos(a), -r * math.sin(a), WINDOW_LOW - 0.05))
           for a in (start + (end - start) * i / steps for i in range(steps + 1))]
    high = [bm.verts.new((p.co.x, p.co.y, WINDOW_HIGH + 0.05)) for p in low]
    for i in range(steps):
        bm.faces.new((low[i], high[i], high[i + 1], low[i + 1]))
    bm.to_mesh(mesh)
    bm.free()
    ob = bpy.data.objects.new("inside", mesh)
    bpy.context.scene.collection.objects.link(ob)
    mesh.materials.append(mat)
    for poly in mesh.polygons:
        poly.use_smooth = True
    return ob


def build():
    metal, rust, bolt, glass, inside = materials()
    # The junction the side pipes run into: a drum on a foot, flanged on top.
    f.cylinder("foot", (0, 0, 0), HUB_RADIUS + 0.03, 0.05, rust)
    f.cylinder("hub", (0, 0, 0.05), HUB_RADIUS, HUB_TOP - 0.05, metal)
    flange("hub flange", HUB_TOP - 0.06, HUB_TOP + 0.02, rust, bolt)
    riser = riser_with_window(metal, rust, glass)
    # A blind flange at the top, where the pipe goes into the ceiling.
    flange("top flange", TOP - 0.08, TOP, rust, bolt, bolts_on_top=False)
    f.cylinder("cap", (0, 0, TOP), FLANGE - 0.035, 0.03, rust)
    f.ring_of("cap bolt", (0, 0), FLANGE - 0.07, 10,
              lambda n, x, y: f.cylinder(n, (x, y, TOP + 0.03), 0.024, 0.025, bolt, sides=6))
    # The pipe's far wall inside, seen through the window: only in the
    # window background.
    back = back_wall(inside)
    return riser, back, glass


def window_box():
    """The window's opening on the screen, in tiles from the tile's middle."""
    xs, ys = [], []
    for i in range(41):
        a = WINDOW_FROM + (WINDOW_TO - WINDOW_FROM) * i / 40
        for z in (WINDOW_LOW, WINDOW_HIGH):
            xs.append(RADIUS * math.cos(a))
            ys.append(RADIUS * math.sin(a) - f.RISE * z)
    return (min(xs), min(ys)), (max(xs), max(ys))


def calibrate(out, overrides):
    """A lying pipe like the base game's pipe-straight-horizontal.png, in the
    same frame (2 x 2 tiles), to compare the look against. `overrides`
    (name=value) change LIGHT's numbers or the metal's colour (metal=r,g,b)
    for a try."""
    global METAL
    light = dict(LIGHT)
    for item in overrides:
        name, value = item.split("=")
        if name == "metal":
            METAL = tuple(int(c) for c in value.split(","))
        elif name in ("fill", "fill_strength"):
            numbers = [float(c) for c in value.split(",")]
            old = light.get("fill") or ((-0.7, 0.6, 0.4), 0)
            light["fill"] = (tuple(numbers), old[1]) if name == "fill" else (old[0], numbers[0])
        else:
            numbers = [float(c) for c in value.split(",")]
            light[name] = numbers[0] if len(numbers) == 1 else tuple(numbers)
    scene = f.new_scene(**light)
    metal, rust, _, _, _ = materials()
    # Raised and moved south so its middle is on the tile's, as in the base art.
    z, y = RADIUS + 0.02, 0.21
    f.cylinder("pipe", (-0.5, y, z), RADIUS, 1.0, metal, axis="x")
    for x in (-0.5, 0.42):
        f.cylinder("flange", (x, y, z), FLANGE, 0.08, rust, axis="x")
    f.render(scene, f"{out}/calibrate.png", 2, 2, 1)


def main():
    out, *rest = f.args()
    if rest and rest[0] == "calibrate":
        return calibrate(out, rest[1:])
    scene = f.new_scene(**LIGHT)
    riser, back, _ = build()
    back.hide_render = True
    f.render(scene, f"{out}/floor-pipe-bottom.png", *FRAME)
    f.shadow(scene, f"{out}/floor-pipe-bottom-shadow.png", *SHADOW_FRAME)
    # The window background: only the inside wall, seen through the window
    # with its glass gone; the rest held out.
    back.hide_render = False
    for ob in f.models(scene):
        ob.is_holdout = ob is not back and ob is not riser
    holdout = f.holdout_material()
    riser.data.materials[0] = holdout
    riser.data.materials[1] = f.see_through_material()
    riser.data.materials[2] = holdout
    (x0, y0), (x1, y1) = window_box()
    width, height = WINDOW_FRAME
    f.render(scene, f"{out}/floor-pipe-bottom-window.png", width, height, height / 2 - (y0 + y1) / 2,
             x=(x0 + x1) / 2)
    print(f"window_bounding_box = {{{{{x0:.4f}, {y0:.4f}}}, {{{x1:.4f}, {y1:.4f}}}}}")


main()
