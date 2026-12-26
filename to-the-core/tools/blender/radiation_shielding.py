"""Radiation shielding equipment (prototypes/shielding_equipment.lua), in the
base game's equipment look: a rusty steel case seen from above.

  passive: a low density core (the copper honeycomb of a low density
           structure) in a steel frame, a radiation trefoil on top.
  active:  the same case around a glowing green emitter, in a field bubble
           like the energy shields'.

Outputs into <graphics> (the mod's graphics directory):
  equipment/passive-radiation-shielding.png  2x2 tiles (128 px, scale 0.5)
  equipment/active-radiation-shielding.png
  icons/passive-radiation-shielding.png      the same, 64 px
  icons/active-radiation-shielding.png

Run: python3 tools/blender_render.py radiation_shielding src/graphics
"""
import math
import os

import bpy
import bmesh
from mathutils import Euler, Matrix

import factorio as f

FRAME = (2, 2, 1.08)            # width, height, ground (tiles)
CASE_X, CASE_Y, CASE_H = 0.62, 0.48, 0.34   # half width, half depth, height
FRAME_W, CORE_H = 0.07, 0.06    # the steel frame round the core, the core's rise
TOP = CASE_H + CORE_H

METAL, RUST = (140, 135, 112), (92, 62, 38)
STEEL, COPPER = (128, 124, 116), (196, 112, 58)
YELLOW, BLACK = (226, 168, 18), (10, 9, 8)
GLOW = (130, 255, 90)

LIGHT = f.BASE_LIGHT
# Degrees the case is turned (anticlockwise seen from above).
TURN = 22
# The field: how sharply its near and far halves fade from the rim inwards.
FIELD_NEAR, FIELD_FAR = 8.0, 1.0


def materials():
    return {
        "case": f.material("case", METAL, metallic=0.35, roughness=0.35, grain=0.3, grain_scale=25, bump=0.12,
                           tint=RUST, tint_amount=0.8, tint_scale=5),
        "steel": f.material("steel", STEEL, metallic=0.6, roughness=0.3, grain=0.15, grain_scale=30, bump=0.05,
                            tint=RUST, tint_amount=0.45, tint_scale=8),
        "copper": f.material("copper", COPPER, metallic=0.7, roughness=0.3, grain=0.15, grain_scale=30),
        "dark": f.material("dark", (44, 40, 34), metallic=0.3, roughness=0.6),
        "yellow": f.material("yellow", YELLOW, roughness=0.45, grain=0.1, grain_scale=30),
        "black": f.material("black", BLACK, roughness=0.9, specular=0.1),
        "glow": f.material("glow", (70, 200, 50), roughness=0.15, emission=1.1),
        "lamp": f.material("lamp", GLOW, roughness=0.2, emission=1.2),
    }


def solid(name, rings, mat, smooth=False):
    """A closed solid from loops of game points stacked bottom to top, each
    loop the same number of points (a prism, a sector, a lens)."""
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    verts = [[bm.verts.new(f.to_blender(*p)) for p in ring] for ring in rings]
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
    return f._object(name, mesh, mat, smooth)


def sector(name, cx, cy, r0, r1, a0, a1, z0, z1, mat, steps=12):
    """An annulus sector about (cx, cy), angles in radians (0 east, y south)."""
    arc = [a0 + (a1 - a0) * i / steps for i in range(steps + 1)]
    outline = [(cx + r1 * math.cos(a), cy + r1 * math.sin(a)) for a in arc] + \
              [(cx + r0 * math.cos(a), cy + r0 * math.sin(a)) for a in reversed(arc)]
    return solid(name, [[(x, y, z0) for x, y in outline], [(x, y, z1) for x, y in outline]], mat)


def trefoil(cx, cy, z, radius, m):
    """The radiation sign on a raised yellow disc: three blades and a hub,
    in the standard proportions (hub 1, blades 1.5 to 5)."""
    f.cylinder("trefoil boss", (cx, cy, z), radius * 1.08, 0.03, m["steel"])
    f.cylinder("trefoil disc", (cx, cy, z + 0.03), radius, 0.012, m["yellow"])
    unit = radius * 0.88 / 5
    top = z + 0.042
    f.cylinder("trefoil hub", (cx, cy, top), unit, 0.006, m["black"])
    for k in range(3):
        # One blade pointing up the screen (north), the others 120 degrees on.
        middle = -math.pi / 2 + k * 2 * math.pi / 3
        sector(f"trefoil blade {k}", cx, cy, unit * 1.5, unit * 5, middle - math.pi / 6, middle + math.pi / 6,
               top, top + 0.006, m["black"])


def case(m):
    """The case, its frame, latches and bolts; the core's well inside."""
    f.box("case", -CASE_X, CASE_X, -CASE_Y, CASE_Y, 0, CASE_H, m["case"], bevel=0.035)
    inner_x, inner_y = CASE_X - FRAME_W, CASE_Y - FRAME_W
    for name, x0, x1, y0, y1 in (("frame n", -CASE_X + 0.03, CASE_X - 0.03, -CASE_Y + 0.03, -inner_y),
                                 ("frame s", -CASE_X + 0.03, CASE_X - 0.03, inner_y, CASE_Y - 0.03),
                                 ("frame w", -CASE_X + 0.03, -inner_x, -inner_y, inner_y),
                                 ("frame e", inner_x, CASE_X - 0.03, -inner_y, inner_y)):
        f.box(name, x0, x1, y0, y1, CASE_H - 0.01, TOP + 0.02, m["steel"], bevel=0.012)
    for sx in (-1, 1):
        for sy in (-1, 1):
            f.cylinder(f"bolt {sx} {sy}", (sx * (CASE_X - 0.065), sy * (CASE_Y - 0.065), TOP + 0.02), 0.022, 0.012,
                       m["dark"], sides=6)
    # A latch on the front, a grip ring on the east side, as the base game's.
    f.box("latch", -0.16, 0.16, CASE_Y - 0.005, CASE_Y + 0.025, 0.06, 0.18, m["dark"], bevel=0.01)
    f.cylinder("grip", (CASE_X + 0.005, 0.18, CASE_H * 0.5), 0.07, 0.05, m["steel"], axis="x", inner=0.045,
               sides=24)
    return inner_x, inner_y


def honeycomb(inner_x, inner_y, m, skip=lambda x, y: False):
    """The low density core: copper hexagon tubes filling the frame."""
    r = 0.085
    wall = 0.016
    f.box("core floor", -inner_x, inner_x, -inner_y, inner_y, CASE_H - 0.02, CASE_H - 0.005, m["dark"])
    col = 0
    x = -inner_x + r * 0.6
    while x < inner_x:
        y = -inner_y + (r * math.sqrt(3) / 2 if col % 2 else 0) + r * 0.4
        while y < inner_y:
            if not skip(x, y):
                f.cylinder(f"cell {col} {y:.2f}", (x, y, CASE_H - 0.01), r, CORE_H + 0.01, m["copper"], sides=6,
                           inner=r - wall, smooth=False)
            y += r * math.sqrt(3)
        x += r * 1.5
        col += 1
    # Cells cut off at the frame are hidden under it: the frame is drawn
    # over them, a little higher.


def bubble(m_colour, radius, centre_z):
    """The shield's field: a sphere glowing at its rim, clear in the middle,
    squashed so it's round on screen (the camera stretches up and down).
    Its near half glows only at the very rim, so the case shows through."""
    mat = bpy.data.materials.new("field")
    mat.use_nodes = True
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    nodes.remove(nodes["Principled BSDF"])
    weight = nodes.new("ShaderNodeLayerWeight")
    weight.inputs["Blend"].default_value = 0.3
    rims = []
    for power in (FIELD_NEAR, FIELD_FAR):
        rim = nodes.new("ShaderNodeMath")
        rim.operation = "POWER"
        rim.inputs[1].default_value = power
        links.new(weight.outputs["Facing"], rim.inputs[0])
        rims.append(rim)
    side = nodes.new("ShaderNodeNewGeometry")
    pick = nodes.new("ShaderNodeMix")
    pick.data_type = "FLOAT"
    links.new(side.outputs["Backfacing"], pick.inputs["Factor"])
    links.new(rims[0].outputs[0], pick.inputs["A"])
    links.new(rims[1].outputs[0], pick.inputs["B"])
    amount = nodes.new("ShaderNodeMapRange")
    amount.inputs["To Min"].default_value = 0.0
    amount.inputs["To Max"].default_value = 0.95
    links.new(pick.outputs["Result"], amount.inputs["Value"])
    glow = nodes.new("ShaderNodeEmission")
    glow.inputs["Color"].default_value = f.srgb(m_colour)
    glow.inputs["Strength"].default_value = 2.6
    clear = nodes.new("ShaderNodeBsdfTransparent")
    mix = nodes.new("ShaderNodeMixShader")
    links.new(amount.outputs["Result"], mix.inputs["Fac"])
    links.new(clear.outputs[0], mix.inputs[1])
    links.new(glow.outputs[0], mix.inputs[2])
    links.new(mix.outputs[0], nodes["Material Output"].inputs["Surface"])

    mesh = bpy.data.meshes.new("field")
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=64, v_segments=32, radius=radius)
    bm.to_mesh(mesh)
    bm.free()
    ob = f._object("field", mesh, mat, smooth=True)
    turn = Euler((math.atan(f.RISE), 0, 0)).to_matrix().to_4x4()
    squash = Matrix.Diagonal((1, 1 / f.STRETCH, 1, 1))
    ob.matrix_world = Matrix.Translation(f.to_blender(0, 0, centre_z)) @ turn @ squash @ turn.inverted()
    # Seen, but lighting nothing: the case isn't tinted by it.
    ob.visible_shadow = ob.visible_diffuse = ob.visible_glossy = False
    ob.visible_transmission = ob.visible_volume_scatter = False
    return ob


def passive(m):
    inner_x, inner_y = case(m)
    honeycomb(inner_x, inner_y, m)
    trefoil(0, 0, TOP - 0.01, 0.27, m)


def active(m):
    inner_x, inner_y = case(m)
    honeycomb(inner_x, inner_y, m, skip=lambda x, y: math.hypot(x, y) < 0.3)
    # The emitter: a steel collar round a glowing green dome.
    f.cylinder("collar", (0, 0, CASE_H - 0.01), 0.3, CORE_H + 0.06, m["steel"], inner=0.2)
    f.cylinder("collar base", (0, 0, CASE_H - 0.01), 0.21, 0.05, m["dark"])
    dome = bpy.data.meshes.new("dome")
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=48, v_segments=24, radius=0.2)
    bm.to_mesh(dome)
    bm.free()
    ob = f._object("dome", dome, m["glow"])
    ob.matrix_world = Matrix.Translation(f.to_blender(0, 0, TOP + 0.02)) @ Matrix.Diagonal((1, 1, 0.75, 1))
    # Status lamps in the frame's corners, and a small trefoil plate.
    for sx in (-1, 1):
        f.cylinder(f"lamp {sx}", (sx * (CASE_X - 0.2), -(CASE_Y - 0.035), TOP + 0.02), 0.026, 0.014, m["lamp"],
                   sides=16)
    trefoil(CASE_X - 0.2, CASE_Y - 0.17, TOP + 0.01, 0.1, m)
    bubble(GLOW, 0.86, CASE_H * 0.6)


def turn_model(angle):
    """Turn what's built (not the field) about the footprint's middle, so
    the case shows two sides, as the base game's equipment does."""
    spin = Matrix.Rotation(math.radians(angle), 4, "Z")
    # Boxes are placed by location: bring matrix_world up to date first.
    bpy.context.view_layer.update()
    for ob in f.models(bpy.context.scene):
        if ob.name != "field":
            ob.matrix_world = spin @ ob.matrix_world


def shoot(scene, path, scale):
    """The sprite at `scale` of 64 px a tile."""
    f.camera(scene, *FRAME)
    scene.render.resolution_percentage = round(scale * 100)
    catcher = bpy.data.objects.get("shadow catcher")
    if catcher:
        catcher.hide_render = True
    f._lights(sprite=True)
    scene.render.filepath = os.path.abspath(path)
    bpy.ops.render.render(write_still=True)


def main():
    out = f.args()[0]
    for name, build in (("passive", passive), ("active", active)):
        scene = f.new_scene(samples=128, **LIGHT)
        build(materials())
        turn_model(TURN)
        shoot(scene, f"{out}/equipment/{name}-radiation-shielding.png", 1)
        shoot(scene, f"{out}/icons/{name}-radiation-shielding.png", 0.5)
        print(f"rendered {name} radiation shielding")


main()
