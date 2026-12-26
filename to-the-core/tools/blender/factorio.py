"""Blender scene helpers for rendering Factorio sprites, run inside Blender
(tools/blender_render.py starts it; see README.md here).

The conventions are render3d.py's, so the two pipelines' sprites sit side by
side: positions are in tiles with x east, y SOUTH and z up, (0, 0, 0) on the
ground at the middle of the footprint; 64 pixels a tile (scale = 0.5 in the
prototypes); a frame is `width` x `height` tiles with the footprint's middle
`ground` tiles down from its top; the sun stands to the west.

The game's camera is oblique: a tile on the ground is a square on the screen
and height slides things RISE tiles up it per tile. That's exactly an
orthographic camera looking down along (0, RISE, 1), with the picture then
stretched up-and-down by sqrt(1 + RISE^2); the render does the stretch itself
with non-square pixels. So lighting, reflections and shadows are true 3D.

Geometry is built with the helpers below (or anything bpy can do), in game
coordinates: `to_blender` flips y (Blender's y points north).
"""
import math
import os
import sys
import tempfile

import bpy
import bmesh
from mathutils import Matrix, Vector

TILE = 64
RISE = 0.7
# Towards the sun, game axes: west and up, as render3d.SUN.
SUN = (-0.5, 0.0, 0.77)
STRETCH = math.sqrt(1 + RISE * RISE)
# Lighting fitted to the base game's pipes (floor_pipe.py calibrate): the
# key light nearly overhead, a low fill from the west for upright walls, a
# dim sky. Pass to new_scene(**BASE_LIGHT).
BASE_LIGHT = {"sun_strength": 8, "ambient": 0.2, "ground": 0.02, "key": (-0.3, -0.3, 1),
              "fill": ((-0.8, 0.3, 0.3), 3)}


def args():
    """The script's own arguments: those after `--`."""
    return sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []


def to_blender(x, y, z):
    return Vector((x, -y, z))


# --- the scene ------------------------------------------------------------------

def new_scene(samples=64, sun_strength=4.0, sun_angle=4.0, ambient=0.35, ground=None, key=None, fill=None):
    """An empty scene: Cycles, a sun where the game's stands, a grey sky for
    the light in shade (`ambient` overhead, fading to `ground` below the
    horizon, for what shiny surfaces reflect), colours as given (no filmic
    tone mapping).

    `key`: light the sprite from there instead (a direction toward it, game
    axes), as the base game's art is lit from above; the sun still casts the
    shadow layer. `fill`: (direction, strength) of a second light on the
    sprite, for walls the key only grazes."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = samples
    scene.cycles.use_denoising = False
    scene.cycles.pixel_filter_type = "BLACKMAN_HARRIS"
    scene.cycles.filter_width = 1.2
    scene.cycles.device = "CPU"
    scene.render.film_transparent = True
    scene.view_settings.view_transform = "Standard"
    scene.view_settings.look = "None"
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.color_depth = "8"
    scene.render.image_settings.compression = 100
    world = bpy.data.worlds.new("sky")
    world.use_nodes = True
    background = world.node_tree.nodes["Background"]
    background.inputs["Color"].default_value = (ambient, ambient, ambient, 1)
    if ground is not None:
        nodes, links = world.node_tree.nodes, world.node_tree.links
        coords = nodes.new("ShaderNodeTexCoord")
        split = nodes.new("ShaderNodeSeparateXYZ")
        links.new(coords.outputs["Generated"], split.inputs[0])
        ramp = nodes.new("ShaderNodeMapRange")
        ramp.inputs["From Min"].default_value = -0.3
        ramp.inputs["From Max"].default_value = 0.6
        ramp.inputs["To Min"].default_value = ground
        ramp.inputs["To Max"].default_value = ambient
        links.new(split.outputs["Z"], ramp.inputs["Value"])
        links.new(ramp.outputs["Result"], background.inputs["Strength"])
        background.inputs["Color"].default_value = (1, 1, 1, 1)
    scene.world = world
    light = bpy.data.lights.new("sun", "SUN")
    light.energy = sun_strength
    light.angle = math.radians(sun_angle)
    sun = bpy.data.objects.new("sun", light)
    sun.rotation_euler = to_blender(*SUN).normalized().to_track_quat("Z", "Y").to_euler()
    scene.collection.objects.link(sun)
    for name, toward, energy in (("key", key, sun_strength), ("fill", *(fill or (None, 0)))):
        if toward is None:
            continue
        lamp = bpy.data.lights.new(name, "SUN")
        lamp.energy = energy
        lamp.angle = math.radians(sun_angle)
        ob = bpy.data.objects.new(name, lamp)
        ob.rotation_euler = to_blender(*toward).normalized().to_track_quat("Z", "Y").to_euler()
        scene.collection.objects.link(ob)
    return scene


def _lights(sprite):
    """The key light for the sprite, if there is one, else the sun; the sun
    for the shadow."""
    key, fill, sun = bpy.data.objects.get("key"), bpy.data.objects.get("fill"), bpy.data.objects["sun"]
    if fill is not None:
        fill.hide_render = not sprite
    if key is not None:
        key.hide_render = not sprite
        sun.hide_render = sprite


def camera(scene, width, height, ground, x=0.0):
    """The game's camera over a frame `width` x `height` tiles, the
    footprint's middle `ground` tiles down from its top; the frame's middle
    is over game x = `x` (frames are centred on the footprint unless moved)."""
    data = bpy.data.cameras.get("camera") or bpy.data.cameras.new("camera")
    data.type = "ORTHO"
    data.sensor_fit = "HORIZONTAL"
    data.ortho_scale = width
    data.clip_start, data.clip_end = 0.01, 200
    cam = bpy.data.objects.get("camera") or bpy.data.objects.new("camera", data)
    if cam.name not in scene.collection.objects:
        scene.collection.objects.link(cam)
    tilt = math.atan(RISE)
    cam.rotation_euler = (tilt, 0, 0)
    # The frame's middle, on the ground, then back along the view.
    middle = to_blender(x, height / 2 - ground, 0)
    view = Vector((0, -math.sin(tilt), math.cos(tilt)))
    cam.location = middle + view * 50
    scene.camera = cam
    scene.render.resolution_x, scene.render.resolution_y = round(width * TILE), round(height * TILE)
    scene.render.resolution_percentage = 100
    scene.render.pixel_aspect_x, scene.render.pixel_aspect_y = STRETCH, 1.0
    return cam


def _visible(objects, camera_rays, shadow_rays=True):
    for ob in objects:
        ob.visible_camera = camera_rays
        ob.visible_shadow = shadow_rays


def render(scene, path, width, height, ground, x=0.0):
    """The sprite: what's built, lit, on a transparent background."""
    camera(scene, width, height, ground, x)
    catcher = bpy.data.objects.get("shadow catcher")
    if catcher:
        catcher.hide_render = True
    _lights(sprite=True)
    _visible(models(scene), True)
    scene.render.filepath = os.path.abspath(path)
    bpy.ops.render.render(write_still=True)


def shadow(scene, path, width, height, ground, x=0.0):
    """The shadow layer: what's built casts onto the ground, unseen itself;
    black, its darkness in the alpha (draw_as_shadow). `x`: as render()'s,
    for a frame moved toward where the shadow falls."""
    camera(scene, width, height, ground, x)
    catcher = bpy.data.objects.get("shadow catcher")
    if catcher is None:
        bpy.ops.mesh.primitive_plane_add(size=400, location=(0, 0, 0))
        catcher = bpy.context.object
        catcher.name = "shadow catcher"
        catcher.is_shadow_catcher = True
    catcher.hide_render = False
    _lights(sprite=False)
    _visible(models(scene), False)
    scene.render.filepath = os.path.abspath(path)
    bpy.ops.render.render(write_still=True)
    _visible(models(scene), True)


def models(scene):
    return [ob for ob in scene.objects if ob.type == "MESH" and ob.name != "shadow catcher"]


# --- materials ------------------------------------------------------------------

def srgb(colour):
    """A 0-255 sRGB colour as Blender's linear RGBA."""
    def lin(c):
        c /= 255
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return (*(lin(float(c)) for c in colour), 1.0)


def material(name, colour, metallic=0.0, roughness=0.5, grain=0.0, grain_scale=40.0, bump=0.0, tint=None,
             tint_amount=0.0, tint_scale=6.0, emission=0.0, specular=0.5, raw=False):
    """A Principled surface: `colour` (0-255 sRGB); `grain` mottles it (a
    fraction of brightness), `tint` blotches a second colour in (rust on
    metal), `bump` roughens the surface; `emission` makes it glow its colour.
    `raw`: the sRGB numbers as they are, for Raw colour management."""
    def rgba(c):
        return (*(v / 255 for v in c), 1.0) if raw else srgb(c)

    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    bsdf = nodes["Principled BSDF"]
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Specular IOR Level"].default_value = specular
    base = nodes.new("ShaderNodeRGB")
    base.outputs[0].default_value = rgba(colour)
    out = base.outputs[0]
    coords = nodes.new("ShaderNodeTexCoord")
    if tint is not None and tint_amount > 0:
        blotch = nodes.new("ShaderNodeTexNoise")
        blotch.inputs["Scale"].default_value = tint_scale
        blotch.inputs["Detail"].default_value = 6
        links.new(coords.outputs["Object"], blotch.inputs["Vector"])
        ramp = nodes.new("ShaderNodeMapRange")
        ramp.inputs["From Min"].default_value = 0.55 - tint_amount * 0.3
        ramp.inputs["From Max"].default_value = 0.75 - tint_amount * 0.3
        links.new(blotch.outputs["Fac"], ramp.inputs["Value"])
        other = nodes.new("ShaderNodeRGB")
        other.outputs[0].default_value = rgba(tint)
        mix = nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        links.new(ramp.outputs["Result"], mix.inputs["Factor"])
        links.new(out, mix.inputs["A"])
        links.new(other.outputs[0], mix.inputs["B"])
        out = mix.outputs["Result"]
    if grain > 0:
        noise = nodes.new("ShaderNodeTexNoise")
        noise.inputs["Scale"].default_value = grain_scale
        noise.inputs["Detail"].default_value = 4
        links.new(coords.outputs["Object"], noise.inputs["Vector"])
        shade = nodes.new("ShaderNodeMapRange")
        shade.inputs["To Min"].default_value = 1 - grain
        shade.inputs["To Max"].default_value = 1 + grain
        links.new(noise.outputs["Fac"], shade.inputs["Value"])
        times = nodes.new("ShaderNodeMix")
        times.data_type = "RGBA"
        times.blend_type = "MULTIPLY"
        times.inputs["Factor"].default_value = 1.0
        links.new(out, times.inputs["A"])
        gray = nodes.new("ShaderNodeCombineColor")
        for channel in ("Red", "Green", "Blue"):
            links.new(shade.outputs["Result"], gray.inputs[channel])
        links.new(gray.outputs["Color"], times.inputs["B"])
        out = times.outputs["Result"]
    links.new(out, bsdf.inputs["Base Color"])
    if bump > 0:
        rough = nodes.new("ShaderNodeTexNoise")
        rough.inputs["Scale"].default_value = grain_scale * 2
        links.new(coords.outputs["Object"], rough.inputs["Vector"])
        bumped = nodes.new("ShaderNodeBump")
        bumped.inputs["Strength"].default_value = bump
        links.new(rough.outputs["Fac"], bumped.inputs["Height"])
        links.new(bumped.outputs["Normal"], bsdf.inputs["Normal"])
    if emission > 0:
        links.new(out, bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = emission
    return mat


def surface(name, colour, metallic=0.0, roughness=0.5, mottle=0.08, mottle_scale=4.0, grain=0.05,
            grain_scale=300.0, stain=None, stain_amount=0.0, stain_scale=3.0, edge=None, edge_width=0.012,
            dirt=None, dirt_amount=0.0, dirt_distance=0.12, bump=0.0, bump_scale=None, emission=0.0,
            specular=0.5):
    """A Principled surface for close, realistic detail that still reads
    smooth at 64 px a tile (material() mottles at a pixel or two, which
    comes out as speckle). Detail sits either well under a pixel, where it
    averages into a sheen (`grain`, `bump`), or well over many pixels, where
    it reads as weathering (`mottle`, `stain`), never in between:

      mottle     broad brightness variation, a fraction (low, a few tiles)
      grain      fine texture, a fraction, at `grain_scale` (sub-pixel)
      stain      a second colour in soft broad patches (rust, soot, grime)
      edge       a colour on worn edges and corners (Bevel node), the paint
                 or the dirt rubbed off
      dirt       a colour in crevices and where parts meet (ambient
                 occlusion within `dirt_distance` tiles)
      bump       sub-pixel roughness of the surface, its strength

    `colour` and the others are 0-255 sRGB."""
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    bsdf = nodes["Principled BSDF"]
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Specular IOR Level"].default_value = specular
    coords = nodes.new("ShaderNodeTexCoord").outputs["Object"]

    def noise(scale, detail=3.0, roughness_=0.5):
        node = nodes.new("ShaderNodeTexNoise")
        node.inputs["Scale"].default_value = scale
        node.inputs["Detail"].default_value = detail
        node.inputs["Roughness"].default_value = roughness_
        links.new(coords, node.inputs["Vector"])
        return node.outputs["Fac"]

    def remap(value, lo, hi, out_lo=0.0, out_hi=1.0):
        node = nodes.new("ShaderNodeMapRange")
        node.inputs["From Min"].default_value = lo
        node.inputs["From Max"].default_value = hi
        node.inputs["To Min"].default_value = out_lo
        node.inputs["To Max"].default_value = out_hi
        links.new(value, node.inputs["Value"])
        return node.outputs["Result"]

    def mix(a, b, factor, blend="MIX"):
        node = nodes.new("ShaderNodeMix")
        node.data_type = "RGBA"
        node.blend_type = blend
        if isinstance(factor, float):
            node.inputs["Factor"].default_value = factor
        else:
            links.new(factor, node.inputs["Factor"])
        for socket, value in (("A", a), ("B", b)):
            if isinstance(value, tuple):
                node.inputs[socket].default_value = srgb(value)
            else:
                links.new(value, node.inputs[socket])
        return node.outputs["Result"]

    def times(a, b):
        node = nodes.new("ShaderNodeMath")
        node.operation = "MULTIPLY"
        links.new(a, node.inputs[0])
        links.new(b, node.inputs[1])
        return node.outputs[0]

    def gray(value):
        node = nodes.new("ShaderNodeCombineColor")
        for channel in ("Red", "Green", "Blue"):
            links.new(value, node.inputs[channel])
        return node.outputs["Color"]

    base = nodes.new("ShaderNodeRGB")
    base.outputs[0].default_value = srgb(colour)
    out = base.outputs[0]
    if stain is not None and stain_amount > 0:
        patches = remap(noise(stain_scale, 5.0, 0.55), 0.62 - stain_amount * 0.25, 0.78 - stain_amount * 0.25)
        out = mix(out, stain, patches)
    if dirt is not None and dirt_amount > 0:
        ao = nodes.new("ShaderNodeAmbientOcclusion")
        ao.inputs["Distance"].default_value = dirt_distance
        ao.samples = 8
        out = mix(out, dirt, remap(ao.outputs["AO"], 1.0, 0.35, 0.0, dirt_amount))
    if edge is not None:
        bevel = nodes.new("ShaderNodeBevel")
        bevel.samples = 8
        bevel.inputs["Radius"].default_value = edge_width
        geometry = nodes.new("ShaderNodeNewGeometry")
        dot = nodes.new("ShaderNodeVectorMath")
        dot.operation = "DOT_PRODUCT"
        links.new(bevel.outputs["Normal"], dot.inputs[0])
        links.new(geometry.outputs["Normal"], dot.inputs[1])
        worn = remap(dot.outputs["Value"], 0.985, 0.9)
        # Worn in places, not a drawn line.
        out = mix(out, edge, times(worn, remap(noise(12.0, 4.0), 0.35, 0.6)))
    if mottle > 0:
        out = mix(out, gray(remap(noise(mottle_scale, 4.0), 0.3, 0.7, 1 - mottle, 1 + mottle)), 1.0, "MULTIPLY")
    if grain > 0:
        out = mix(out, gray(remap(noise(grain_scale, 2.0), 0.35, 0.65, 1 - grain, 1 + grain)), 1.0, "MULTIPLY")
    links.new(out, bsdf.inputs["Base Color"])
    # Roughness varies with the broad mottling: polished where worn.
    bsdf.inputs["Roughness"].default_value = roughness
    if mottle > 0:
        links.new(remap(noise(mottle_scale * 1.7, 3.0), 0.3, 0.7, roughness * 0.85, min(1.0, roughness * 1.15)),
                  bsdf.inputs["Roughness"])
    if bump > 0:
        bumped = nodes.new("ShaderNodeBump")
        bumped.inputs["Strength"].default_value = bump
        bumped.inputs["Distance"].default_value = 0.01
        links.new(noise(bump_scale or grain_scale, 4.0, 0.6), bumped.inputs["Height"])
        links.new(bumped.outputs["Normal"], bsdf.inputs["Normal"])
    if emission > 0:
        links.new(out, bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = emission
    return mat


def _shader_only(name, kind):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    nodes.remove(nodes["Principled BSDF"])
    shader = nodes.new(kind)
    mat.node_tree.links.new(shader.outputs[0], nodes["Material Output"].inputs["Surface"])
    return mat


def holdout_material():
    """Cuts a see-through hole in the picture, hiding what's behind too."""
    return _shader_only("holdout", "ShaderNodeHoldout")


def see_through_material():
    """Invisible: what's behind shows."""
    return _shader_only("see-through", "ShaderNodeBsdfTransparent")


# --- geometry, in game coordinates ------------------------------------------

def _object(name, mesh, mat, smooth=True):
    ob = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(ob)
    if mat is not None:
        ob.data.materials.append(mat)
    for poly in mesh.polygons:
        poly.use_smooth = smooth
    return ob


def _place(ob, at, axis="z"):
    """Stand a z-axis primitive at game point `at`, its axis along game
    `axis` ("x", "y" or "z")."""
    turn = {"z": Matrix.Identity(4), "x": Matrix.Rotation(math.pi / 2, 4, "Y"),
            "y": Matrix.Rotation(math.pi / 2, 4, "X")}[axis]
    ob.matrix_world = Matrix.Translation(to_blender(*at)) @ turn
    return ob


def cylinder(name, at, radius, length, mat, axis="z", sides=48, inner=0.0, smooth=True):
    """A cylinder (a tube with `inner`) whose base is centred at game point
    `at`, `length` along `axis` (for z, upwards; for x/y, toward +x / NORTH,
    so pass the south end and a negative length to go south)."""
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    if inner <= 0:
        bmesh.ops.create_cone(bm, cap_ends=True, segments=sides, radius1=radius, radius2=radius, depth=length)
        bmesh.ops.translate(bm, vec=(0, 0, length / 2), verts=bm.verts)
    else:
        def loop(r, z):
            return [bm.verts.new((r * math.cos(2 * math.pi * i / sides), r * math.sin(2 * math.pi * i / sides), z))
                    for i in range(sides)]
        ob_, ot, ib, it = loop(radius, 0), loop(radius, length), loop(inner, 0), loop(inner, length)
        for i in range(sides):
            j = (i + 1) % sides
            bm.faces.new((ob_[i], ob_[j], ot[j], ot[i]))   # outside
            bm.faces.new((it[i], it[j], ib[j], ib[i]))     # inside
            bm.faces.new((ot[i], ot[j], it[j], it[i]))     # top
            bm.faces.new((ib[i], ib[j], ob_[j], ob_[i]))   # bottom
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    ob = _object(name, mesh, mat, smooth)
    _flat_caps(ob)
    return _place(ob, at, axis)


def _flat_caps(ob):
    """Caps flat-shaded, sides smooth: the crisp rim of a machined part."""
    for poly in ob.data.polygons:
        if abs(poly.normal.z) > 0.9:
            poly.use_smooth = False


def box(name, x0, x1, y0, y1, z0, z1, mat, bevel=0.0):
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1)
    bmesh.ops.scale(bm, vec=(x1 - x0, y1 - y0, z1 - z0), verts=bm.verts)
    bm.to_mesh(mesh)
    bm.free()
    ob = _object(name, mesh, mat, smooth=False)
    ob.location = to_blender((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)
    if bevel > 0:
        mod = ob.modifiers.new("bevel", "BEVEL")
        mod.width = bevel
        mod.segments = 2
    return ob


def solid(name, rings, mat, smooth=False):
    """A closed solid from loops of game points stacked bottom to top, each
    loop the same number of points (a hopper, a frustum)."""
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    verts = [[bm.verts.new(to_blender(*p)) for p in ring] for ring in rings]
    n = len(rings[0])
    for low, high in zip(verts, verts[1:]):
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((low[i], low[j], high[j], high[i]))
    bm.faces.new(list(reversed(verts[0])))
    bm.faces.new(verts[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    return _object(name, mesh, mat, smooth)


def ring_of(name, centre, radius, count, make):
    """`make(name, x, y)` at `count` points round a circle in the ground
    plane about game point `centre` (bolts round a flange)."""
    cx, cy = centre
    return [make(f"{name}{i}", cx + radius * math.cos(2 * math.pi * (i + 0.5) / count),
                 cy + radius * math.sin(2 * math.pi * (i + 0.5) / count)) for i in range(count)]


def rod(name, start, end, radius, mat, sides=24):
    """A cylinder from game point `start` to `end` (a shaft, a stay)."""
    a, b = to_blender(*start), to_blender(*end)
    ob = cylinder(name, (0, 0, 0), radius, (b - a).length, mat, sides=sides)
    ob.matrix_world = Matrix.Translation(a) @ (b - a).to_track_quat("Z", "Y").to_matrix().to_4x4()
    return ob


def pivot(name, parts):
    """An empty that `parts` (built about the origin, in game coordinates)
    hang from: move or turn it, and they go with it, for animation frames.
    Set its matrix_world in Blender coordinates."""
    bpy.context.view_layer.update()
    empty = bpy.data.objects.new(name, None)
    bpy.context.scene.collection.objects.link(empty)
    for part in parts:
        local = part.matrix_world.copy()
        part.parent = empty
        part.matrix_parent_inverse = Matrix.Identity(4)
        part.matrix_basis = local
    return empty


# --- animation sheets -------------------------------------------------------

def sheet(paths, out, columns):
    """The frames at `paths` (same size), left to right and top to bottom,
    `columns` a row, as one PNG at `out` (an animation's sprite sheet)."""
    import numpy as np
    images = [bpy.data.images.load(os.path.abspath(path)) for path in paths]
    width, height = images[0].size
    rows = -(-len(images) // columns)
    pixels = np.zeros((rows * height, columns * width, 4), dtype=np.float32)
    for index, image in enumerate(images):
        frame = np.empty(width * height * 4, dtype=np.float32)
        image.pixels.foreach_get(frame)
        row, column = divmod(index, columns)
        # Blender's rows run bottom to top.
        top = (rows - 1 - row) * height
        pixels[top:top + height, column * width:(column + 1) * width] = frame.reshape(height, width, 4)
    result = bpy.data.images.new("sheet", columns * width, rows * height, alpha=True)
    result.pixels.foreach_set(pixels.ravel())
    result.filepath_raw = os.path.abspath(out)
    result.file_format = "PNG"
    result.save()
    for image in images:
        bpy.data.images.remove(image)
    bpy.data.images.remove(result)


# The game's four directions, and the turn (Blender's, about z) that faces a
# model built facing east (+x) that way.
FACINGS = (("north", math.pi / 2), ("east", 0.0), ("south", -math.pi / 2), ("west", math.pi))


def facing(local, direction):
    """Game point `local` (x forward, y to the right, z up) of a model built
    facing east, in game coordinates once it faces `direction`."""
    x, y, z = local
    forward, right = {"north": ((0, -1), (1, 0)), "east": ((1, 0), (0, 1)),
                      "south": ((0, 1), (-1, 0)), "west": ((-1, 0), (0, -1))}[direction]
    return (x * forward[0] + y * right[0], x * forward[1] + y * right[1], z)


def four_ways(scene, root, out, width, height, ground):
    """Render a model built facing east, hung from `root` (pivot()), facing
    each of the game's four ways: `out`.png with a column each, north, east,
    south, west, and `out`-shadow.png the same; the model is left facing
    east."""
    with tempfile.TemporaryDirectory() as frames:
        sprites, shadows = [], []
        for name, turn in FACINGS:
            root.matrix_world = Matrix.Rotation(turn, 4, "Z")
            sprites.append(os.path.join(frames, name + ".png"))
            shadows.append(os.path.join(frames, name + "-shadow.png"))
            render(scene, sprites[-1], width, height, ground)
            shadow(scene, shadows[-1], width, height, ground)
        sheet(sprites, out + ".png", 4)
        sheet(shadows, out + "-shadow.png", 4)
    root.matrix_world = Matrix.Identity(4)


def icon(scene, path, size, ground, x=0.0):
    """A 64 px icon: the sprite over a `size` x `size` tile frame, the
    footprint's middle `ground` tiles down from its top (and the frame's
    middle over game x = `x`)."""
    camera(scene, size, size, ground, x)
    scene.render.resolution_x = scene.render.resolution_y = TILE
    catcher = bpy.data.objects.get("shadow catcher")
    if catcher:
        catcher.hide_render = True
    _lights(sprite=True)
    _visible(models(scene), True)
    scene.render.filepath = os.path.abspath(path)
    bpy.ops.render.render(write_still=True)


def icon_of(scene, path, hide=(), margin=0.04):
    """A 64 px icon of the working part alone: the parts whose names start
    with any of `hide` left out (a base, a chimney), the rest filling the
    frame, `margin` of it clear round the edge."""
    hidden = [ob for ob in models(scene) if ob.name.startswith(tuple(hide))] if hide else []
    for ob in hidden:
        ob.hide_render = True
    bpy.context.view_layer.update()
    xs, ys = [], []
    for ob in models(scene):
        if ob.hide_render:
            continue
        for corner in ob.bound_box:
            p = ob.matrix_world @ Vector(corner)
            # On the screen, in tiles: game y is Blender's -y, and height
            # moves a point RISE up.
            xs.append(p.x)
            ys.append(-p.y - RISE * p.z)
    size = max(max(xs) - min(xs), max(ys) - min(ys)) / (1 - 2 * margin)
    middle_x, middle_y = (min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2
    icon(scene, path, size, size / 2 - middle_y, middle_x)
    for ob in hidden:
        ob.hide_render = False
