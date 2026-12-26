"""The floor belts' bottom ends (prototypes/transfer.lua): one wide steel
duct over both lanes, rising from a plinth on the far half of the tile to the
ceiling (fading out on the way up). The belt runs into a hooded mouth at its
foot, where the items go out of sight (the structure is drawn over them). A
band round the duct shows the belt's tier (a separate mask layer, tinted in
the prototype). Up and down ends look the same.

The structure's four frames are the base game's underground belts': the
duct on the side the end faces (north, east, south, west).

Outputs into <graphics>/entities (64 px a tile, scale 0.5):
  floor-belt-bottom.png         4 frames of FRAME tiles, N E S W
  floor-belt-bottom-band.png    the tier band alone, white, to tint
  floor-belt-bottom-shadow.png  4 frames of SHADOW_FRAME tiles

Run: python3 tools/blender_render.py floor_belt src/graphics
"""
import math
import os
import tempfile

import bmesh
from mathutils import Matrix

import factorio as f

# The sprite: 3 tiles wide, tall for the duct; the prototype's shift is
# {0, FRAME[1] / 2 - FRAME[2]}. The shadow's frame reaches east, where it
# falls: shift {SHADOW_X, SHADOW_FRAME[1] / 2 - SHADOW_FRAME[2]}.
FRAME = (3, 4.5, 3.0)
SHADOW_FRAME, SHADOW_X = (6, 3, 1.5), 1.5
SAMPLES = 64
LIGHT = dict(f.BASE_LIGHT, sun_strength=4.5)

STEEL, DARK, PLINTH = (176, 180, 186), (70, 72, 76), (110, 113, 118)

# The duct, in x, y (north negative) and z.
X, Y0, Y1 = 0.42, -0.47, -0.09
PLINTH_TOP = 0.08
TOP, FADE_FROM, FADE_TO = 3.0, 2.55, 2.9      # it fades out up there
SEAMS = (0.95, 1.75)                          # its panels' joints
BAND = (0.42, 0.56)
MOUTH = (0.36, 0.24)                          # half width, height


def materials():
    duct = f.material("duct", STEEL, metallic=0.1, roughness=0.5, grain=0.025, grain_scale=12)
    fade_out(duct)
    trim = f.material("trim", DARK, metallic=0.3, roughness=0.45, grain=0.02, grain_scale=20)
    fade_out(trim)
    return {
        "duct": duct,
        "trim": trim,
        "plinth": f.material("plinth", PLINTH, metallic=0.2, roughness=0.5, grain=0.03, grain_scale=16),
        "mouth": f.material("mouth", (12, 12, 12), roughness=0.95),
        "band": f.material("band", (255, 255, 255), roughness=0.5),
    }


def fade_out(mat):
    """See-through above FADE_FROM, gone by FADE_TO (below the top, whose
    edges would show): the duct disappears up into the dark toward the
    ceiling."""
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    where = nodes.new("ShaderNodeNewGeometry")
    split = nodes.new("ShaderNodeSeparateXYZ")
    links.new(where.outputs["Position"], split.inputs[0])
    alpha = nodes.new("ShaderNodeMapRange")
    alpha.inputs["From Min"].default_value = FADE_FROM
    alpha.inputs["From Max"].default_value = FADE_TO
    alpha.inputs["To Min"].default_value = 1.0
    alpha.inputs["To Max"].default_value = 0.0
    links.new(split.outputs["Z"], alpha.inputs["Value"])
    # Its inside never shows through the faded part.
    front = nodes.new("ShaderNodeMath")
    front.operation = "SUBTRACT"
    front.use_clamp = True
    links.new(alpha.outputs["Result"], front.inputs[0])
    links.new(where.outputs["Backfacing"], front.inputs[1])
    links.new(front.outputs["Value"], nodes["Principled BSDF"].inputs["Alpha"])


def collar(name, z, height, grow, mat):
    """A frame round the duct at height z, standing `grow` proud of it:
    four strips on its faces, open on the side against it: the duct is
    see-through where it fades out, and nothing may show inside it."""
    x0, x1, y0, y1 = -X - grow, X + grow, Y0 - grow, Y1 + grow
    strips = [
        (f.box(name + " s", x0, x1, Y1, y1, z, z + height, mat), f.to_blender(0, 1, 0)),
        (f.box(name + " n", x0, x1, y0, Y0, z, z + height, mat), f.to_blender(0, -1, 0)),
        (f.box(name + " w", x0, -X, Y0, Y1, z, z + height, mat), f.to_blender(-1, 0, 0)),
        (f.box(name + " e", X, x1, Y0, Y1, z, z + height, mat), f.to_blender(1, 0, 0)),
    ]
    for strip, out in strips:
        bm = bmesh.new()
        bm.from_mesh(strip.data)
        bmesh.ops.delete(bm, geom=[face for face in bm.faces if face.normal.dot(out) < -0.9], context="FACES")
        bm.to_mesh(strip.data)
        bm.free()
    return [strip for strip, _ in strips]


def model(m):
    parts = [
        f.box("plinth", -X - 0.05, X + 0.05, Y0 - 0.04, Y1 + 0.03, 0, PLINTH_TOP, m["plinth"], bevel=0.02),
        f.box("duct", -X, X, Y0, Y1, PLINTH_TOP, TOP, m["duct"], bevel=0.025),
    ]
    parts += collar("foot", PLINTH_TOP, 0.05, 0.02, m["trim"])
    # The band and the panel joints all but flush: proud ones' tops would
    # show as lines up the duct's sides, into its faded part.
    parts += collar("band", BAND[0], BAND[1] - BAND[0], 0.003, m["band"])
    for i, z in enumerate(SEAMS):
        parts += collar(f"seam {i}", z, 0.03, 0.002, m["trim"])
    # The mouth: a dark opening in the duct's face down to the belt, under a
    # hood, between two cheeks.
    half, height = MOUTH
    parts.append(f.box("mouth", -half, half, Y1 - 0.01, Y1 + 0.005, 0.0, height, m["mouth"]))
    parts.append(f.box("hood", -half - 0.04, half + 0.04, Y1 - 0.01, Y1 + 0.1, height, height + 0.05, m["trim"],
                       bevel=0.012))
    for side in (-1, 1):
        x = side * (half + 0.02)
        parts.append(f.box(f"cheek {side}", x - 0.02, x + 0.02, Y1 - 0.01, Y1 + 0.1, 0.0, height, m["trim"],
                           bevel=0.006))
    return parts


def render(out):
    scene = f.new_scene(samples=SAMPLES, **LIGHT)
    m = materials()
    turn = f.pivot("turn", model(m))
    holdout = f.holdout_material()
    passes = {"": [], "-band": [], "-shadow": []}
    with tempfile.TemporaryDirectory() as frames:
        for k, facing in enumerate(("north", "east", "south", "west")):
            # North's model turned clockwise (seen from above) a quarter a step.
            turn.matrix_world = Matrix.Rotation(-k * math.pi / 2, 4, "Z")
            sprite = os.path.join(frames, f"{facing}.png")
            f.render(scene, sprite, *FRAME)
            passes[""].append(sprite)
            shadow = os.path.join(frames, f"{facing}-shadow.png")
            f.shadow(scene, shadow, *SHADOW_FRAME, x=SHADOW_X)
            passes["-shadow"].append(shadow)
            # The band alone: everything else cut out where it hides it.
            kept = {}
            for ob in f.models(scene):
                if ob.material_slots and ob.material_slots[0].material is not m["band"]:
                    kept[ob] = ob.material_slots[0].material
                    ob.material_slots[0].material = holdout
            band = os.path.join(frames, f"{facing}-band.png")
            f.render(scene, band, *FRAME)
            passes["-band"].append(band)
            for ob, mat in kept.items():
                ob.material_slots[0].material = mat
        for suffix, paths in passes.items():
            f.sheet(paths, f"{out}/entities/floor-belt-bottom{suffix}.png", 4)
    print("rendered the floor belt's bottom end")


def main():
    render(f.args()[0])


main()
