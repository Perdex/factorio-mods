"""Render a tools/render3d.py scene in Blender: render3d's Blender backend
runs this with the scene's triangles saved to a file.

Usage (from render3d): blender ... --python render3d_scene.py -- <scene.npz> <scene.json> <out.png>

scene.npz: `points` (N, 3, 3) triangle corners in game axes (tiles, y south),
`normals` (N, 3, 3) corner normals where `smooth` (N) says so, `material` (N)
an index into the JSON's materials.
scene.json: `mode` ("sprite" or "shadow"), `width`, `height`, `ground` (the
frame, as render3d's), `look`, `outline` and `materials`, each
{"colour": [r, g, b], "glow": bool, "material": null or render3d.Material's
numbers}.

Lit as render3d lights it, in its numbers, worked out on the sRGB values
as render3d does (Raw colour management), so colours tuned for render3d come
out as before, but with real shadows and occlusion:
  plain colours   a sky of AMBIENT all round and the west sun giving
                  DIRECT at full facing; Lambert only.
  Materials       (the base pipe look, tools/pipe_parts.py) the same sky,
                  but lit by the material's own sun at its diffuse strength
                  (light linking), its shine a white gloss added on top.
The game's west sun alone casts the shadow layer.
"""
import json
import math

import bpy
import numpy as np

import factorio as f

AMBIENT, DIRECT = 0.55, 0.6
# How strong a Material's shine is as a white gloss (fitted to render3d's
# low pipes: the same mean colour and highlights).
SHEEN = 0.45


def weld(points):
    """Shared corners merged, so outlines see solid parts, not every
    triangle's edge: (vertices, faces as indices)."""
    flat = points.reshape(-1, 3)
    keys = np.round(flat / 1e-5).astype(np.int64)
    _, first, inverse = np.unique(keys, axis=0, return_index=True, return_inverse=True)
    return flat[first], inverse.reshape(-1, 3)


def plain_material(spec):
    """A render3d colour: Lambert only; glow lit from within."""
    rgba = (*(c / 255 for c in spec["colour"]), 1.0)
    mat = bpy.data.materials.new("plain")
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    if spec["glow"]:
        bsdf.inputs["Base Color"].default_value = (0, 0, 0, 1)
        bsdf.inputs["Emission Color"].default_value = rgba
        bsdf.inputs["Emission Strength"].default_value = 1.0
        bsdf.inputs["Specular IOR Level"].default_value = 0
        return mat
    bsdf.inputs["Base Color"].default_value = rgba
    bsdf.inputs["Roughness"].default_value = 1.0
    bsdf.inputs["Specular IOR Level"].default_value = 0.0
    return mat


def fitted_material(spec):
    """A render3d.Material: diffuse with its grain, and its shine added as a
    white gloss on top, as render3d added it (Principled's own specular is
    far weaker)."""
    m = spec["material"]
    mat = f.material("fitted", spec["colour"], roughness=1.0, grain=m["grain"] * 2, grain_scale=25,
                     specular=0.0, raw=True)
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    gloss = nodes.new("ShaderNodeBsdfGlossy")
    gloss.inputs["Roughness"].default_value = math.sqrt(2 / (m["exponent"] + 2))
    level = SHEEN * m["shine"]
    gloss.inputs["Color"].default_value = (level, level, level, 1)
    add = nodes.new("ShaderNodeAddShader")
    output = nodes["Material Output"]
    links.new(nodes["Principled BSDF"].outputs[0], add.inputs[0])
    links.new(gloss.outputs[0], add.inputs[1])
    links.new(add.outputs[0], output.inputs["Surface"])
    return mat


def build(name, points, normals, smooth, material, specs):
    vertices, faces = weld(points)
    # render3d's triangles from quads with a corner twice, and faces given
    # twice, aren't faces.
    keep = (faces[:, 0] != faces[:, 1]) & (faces[:, 1] != faces[:, 2]) & (faces[:, 0] != faces[:, 2])
    _, once = np.unique(np.sort(faces, axis=1), axis=0, return_index=True)
    first = np.zeros(len(faces), dtype=bool)
    first[once] = True
    keep &= first
    faces, normals, smooth, material = faces[keep], normals[keep], smooth[keep], material[keep]
    # Blender's y points north.
    vertices = vertices * np.array((1, -1, 1))
    normals = normals * np.array((1, -1, 1))
    # Smooth faces wound so their own normal agrees with their corners'.
    a, b, c = (vertices[faces[:, i]] for i in range(3))
    geometric = np.cross(b - a, c - a)
    flip = smooth & (np.einsum("ij,ij->i", geometric, normals.mean(axis=1)) < 0)
    faces[flip] = faces[flip][:, [0, 2, 1]]
    normals[flip] = normals[flip][:, [0, 2, 1]]
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(vertices.tolist(), [], faces.tolist())
    mesh.update()
    for spec in specs:
        mesh.materials.append(fitted_material(spec) if spec["material"] else plain_material(spec))
    mesh.polygons.foreach_set("material_index", material.astype(np.int32))
    mesh.polygons.foreach_set("use_smooth", smooth.astype(bool))
    # Corner normals: render3d's where it gave them, the face's elsewhere.
    face_normals = np.zeros((len(faces), 3))
    mesh.polygons.foreach_get("normal", face_normals.ravel())
    loops = np.where(smooth[:, None, None], normals, face_normals[:, None, :]).reshape(-1, 3)
    loops /= np.maximum(np.linalg.norm(loops, axis=1, keepdims=True), 1e-9)
    mesh.normals_split_custom_set(loops.tolist())
    ob = bpy.data.objects.new(name, mesh)
    collection = bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(collection)
    collection.objects.link(ob)
    return ob


def outlines(scene):
    """Dark lines round parts where render3d drew them: the outside and
    where one part stands in front of another."""
    scene.render.use_freestyle = True
    scene.render.line_thickness_mode = "ABSOLUTE"
    scene.render.line_thickness = 1.0
    settings = bpy.context.view_layer.freestyle_settings
    lineset = settings.linesets[0] if settings.linesets else settings.linesets.new("outline")
    for kind in ("silhouette", "border", "external_contour", "contour"):
        setattr(lineset, "select_" + kind, True)
    for kind in ("crease", "material_boundary", "edge_mark", "suggestive_contour", "ridge_valley"):
        setattr(lineset, "select_" + kind, False)
    style = lineset.linestyle or bpy.data.linestyles.new("outline")
    lineset.linestyle = style
    style.color = (0, 0, 0)
    # render3d halved an edge's colour; a 1 px line, anti-aliased, needs a
    # little more to read as strongly.
    style.alpha = 0.6
    style.thickness = 1.0
    style.thickness_position = "INSIDE"


def main():
    npz_path, json_path, out = f.args()[:3]
    data = np.load(npz_path)
    with open(json_path) as handle:
        spec = json.load(handle)
    scene = f.new_scene(ambient=AMBIENT, sun_strength=DIRECT * math.pi, sun_angle=2.0)
    scene.view_settings.view_transform = "Raw"
    scene.cycles.max_bounces = 2
    # Crisp as render3d's supersampling: each pixel the average of its own
    # area, and enough samples that flat colours come out flat.
    scene.cycles.samples = 128
    scene.cycles.pixel_filter_type = "BOX"
    scene.cycles.filter_width = 1.0
    # Plain colours and Materials apart, each lit by its own sun (light
    # linking): plain by the game's, Materials by the one they were fitted
    # with (one per scene: the first's).
    specs = spec["materials"]
    is_fitted = np.array([bool(m["material"]) for m in specs])[data["material"]]
    parts = {}
    for name, which in (("plain", ~is_fitted), ("fitted", is_fitted)):
        if which.any():
            parts[name] = build(name, data["points"][which], data["normals"][which].astype(float),
                                data["smooth"][which].astype(bool), data["material"][which], specs)
    sun = bpy.data.objects["sun"]
    fitted_sun = None
    if "fitted" in parts:
        m = next(m["material"] for m in specs if m["material"])
        lamp = bpy.data.lights.new("fitted sun", "SUN")
        lamp.energy = m["diffuse"] * math.pi
        lamp.angle = math.radians(2.0)
        fitted_sun = bpy.data.objects.new("fitted sun", lamp)
        fitted_sun.rotation_euler = f.to_blender(*m["sun"]).normalized().to_track_quat("Z", "Y").to_euler()
        scene.collection.objects.link(fitted_sun)
        fitted_sun.light_linking.receiver_collection = bpy.data.collections["fitted"]
        if "plain" in parts:
            sun.light_linking.receiver_collection = bpy.data.collections["plain"]
    width, height, ground = spec["width"], spec["height"], spec["ground"]
    if spec["mode"] == "shadow":
        # Only the sun: shadow is where it's blocked, fully.
        if fitted_sun is not None:
            fitted_sun.hide_render = True
        sun.light_linking.receiver_collection = None
        scene.world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0
        for link in list(scene.world.node_tree.links):
            if link.to_node.name == "Background":
                scene.world.node_tree.links.remove(link)
        f.shadow(scene, out, width, height, ground)
    else:
        if spec["outline"]:
            outlines(scene)
        f.render(scene, out, width, height, ground)


main()
