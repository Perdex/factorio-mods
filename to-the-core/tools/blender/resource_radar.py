"""Resource radar icons (prototypes/radar.lua): a handheld finder for each
floor, made of what that floor's recipe takes, seen from the game's camera.

  1  a wooden box on a stone-brick foot, a glass-domed compass on top
  2  an iron case, a glass-domed compass, a big gear on top and an iron horn
  3  a steel case, a green circuit board on its face, a copper coil aerial,
     a green scope with its sweep
  5  a steel case, red circuit boards, a cyan scope, a small dish
  6  a pale low density structure case (copper honeycomb edges), a blue
     scope, a big dish on a mast

The floor's number goes over the icon in the prototype (base game's signal).

Outputs into <icons>: resource-radar-<floor>.png, 64 px.

Run: python3 tools/blender_render.py resource_radar src/graphics/icons [floor ...]
"""
import math

import bmesh
import bpy
from mathutils import Matrix

import factorio as f

SAMPLES = 512
LIGHT = f.BASE_LIGHT
# The icon's frame, in tiles: the device's middle GROUND down from the top.
FRAME, GROUND = 0.96, 0.56
# Degrees the device is turned (anticlockwise seen from above), so two
# sides show.
TURN = 24

# The case: half width, half depth, height.
CX, CY, CH = 0.36, 0.25, 0.12
# The scope or dial on top: centre x, radius.
SX, SR = -0.1, 0.21


def glass(name, colour):
    mat = f.material(name, colour, roughness=0.08, specular=0.6)
    # Mostly see-through, a gloss on top: the dial shows through.
    mat.node_tree.nodes["Principled BSDF"].inputs["Alpha"].default_value = 0.05
    return mat


def materials():
    return {
        "wood": f.material("wood", (128, 88, 50), roughness=0.75, grain=0.15, grain_scale=60,
                           tint=(100, 66, 36), tint_amount=0.25, tint_scale=3),
        "stone": f.material("stone", (128, 122, 110), roughness=0.85, grain=0.3, grain_scale=30, bump=0.2),
        "glass": glass("glass", (210, 236, 240)),
        "dial": f.material("dial", (200, 190, 156), roughness=0.6, grain=0.05, grain_scale=30),
        "gear": f.material("gear", (118, 118, 122), metallic=0.4, roughness=0.45, grain=0.1, grain_scale=30),
        "needle": f.material("needle", (140, 6, 4), roughness=0.9, specular=0.05),
        "needle tail": f.material("needle tail", (0, 0, 0), roughness=1.0, specular=0.0),
        "black": f.material("black", (22, 20, 18), roughness=0.6),
        "iron": f.material("iron", (86, 86, 90), metallic=0.35, roughness=0.5, grain=0.2, grain_scale=30,
                           bump=0.08, tint=(110, 80, 56), tint_amount=0.35, tint_scale=7),
        "dark iron": f.material("dark iron", (64, 64, 68), metallic=0.5, roughness=0.4, grain=0.15, grain_scale=30),
        "steel": f.material("steel", (86, 88, 94), metallic=0.35, roughness=0.5, grain=0.1, grain_scale=30,
                            bump=0.04),
        "dark": f.material("dark", (40, 40, 44), metallic=0.3, roughness=0.5),
        "copper": f.material("copper", (204, 116, 58), metallic=0.75, roughness=0.28),
        "gold": f.material("gold", (226, 182, 74), metallic=0.8, roughness=0.3),
        "green board": f.material("green board", (46, 118, 52), roughness=0.5, grain=0.1, grain_scale=40),
        "red board": f.material("red board", (164, 44, 36), roughness=0.5, grain=0.1, grain_scale=40),
        "blue board": f.material("blue board", (40, 84, 170), roughness=0.5, grain=0.1, grain_scale=40),
        "chip": f.material("chip", (28, 28, 30), roughness=0.4),
        "lds": f.material("lds", (124, 124, 120), metallic=0.3, roughness=0.5, grain=0.08, grain_scale=30),
        "green screen": f.material("green screen", (20, 70, 24), roughness=0.2, emission=0.6),
        "green sweep": f.material("green sweep", (120, 255, 100), roughness=0.2, emission=2.0),
        "cyan screen": f.material("cyan screen", (12, 58, 70), roughness=0.2, emission=0.6),
        "cyan sweep": f.material("cyan sweep", (110, 240, 255), roughness=0.2, emission=2.0),
        "blue screen": f.material("blue screen", (16, 34, 90), roughness=0.2, emission=0.7),
        "blue sweep": f.material("blue sweep", (150, 190, 255), roughness=0.2, emission=2.2),
        "green screen line": f.material("green screen line", (60, 170, 60), roughness=0.2, emission=1.0),
        "cyan screen line": f.material("cyan screen line", (50, 150, 170), roughness=0.2, emission=1.0),
        "blue screen line": f.material("blue screen line", (70, 100, 190), roughness=0.2, emission=1.0),
        "blip": f.material("blip", (255, 220, 90), roughness=0.2, emission=3.0),
        "lamp red": f.material("lamp red", (220, 40, 30), roughness=0.3, emission=0.6),
        "lamp green": f.material("lamp green", (90, 255, 90), roughness=0.2, emission=2.0),
    }


def sector(name, cx, cy, r0, r1, a0, a1, z0, z1, mat, steps=16):
    """An annulus sector about (cx, cy), angles in radians (0 east, y south)."""
    arc = [a0 + (a1 - a0) * i / steps for i in range(steps + 1)]
    outline = [(cx + r1 * math.cos(a), cy + r1 * math.sin(a)) for a in arc] + \
              [(cx + r0 * math.cos(a), cy + r0 * math.sin(a)) for a in reversed(arc)]
    return f.solid(name, [[(x, y, z0) for x, y in outline], [(x, y, z1) for x, y in outline]], mat)


def dome(name, centre, radius, height, mat):
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=48, v_segments=24, radius=1.0)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z < -1e-4], context="VERTS")
    bm.to_mesh(mesh)
    bm.free()
    ob = f._object(name, mesh, mat)
    ob.matrix_world = Matrix.Translation(f.to_blender(*centre)) @ Matrix.Diagonal((radius, radius, height, 1))
    return ob


def dish(name, centre, radius, depth, aim, mat, back):
    """A dish: a shallow bowl `radius` across, `depth` deep, its rim's middle
    at game point `centre`, looking along game direction `aim`."""
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    rings, sides = 8, 40
    verts = [[bm.verts.new((0, 0, 0))]]
    for k in range(1, rings + 1):
        r = radius * k / rings
        z = depth * (r / radius) ** 2
        verts.append([bm.verts.new((r * math.cos(2 * math.pi * i / sides), r * math.sin(2 * math.pi * i / sides),
                                    z - depth)) for i in range(sides)])
    for i in range(sides):
        j = (i + 1) % sides
        bm.faces.new((verts[0][0], verts[1][i], verts[1][j]))
    for k in range(1, rings):
        for i in range(sides):
            j = (i + 1) % sides
            bm.faces.new((verts[k][i], verts[k + 1][i], verts[k + 1][j], verts[k][j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    ob = f._object(name, mesh, mat)
    ob.data.materials.append(back)
    solid = ob.modifiers.new("thickness", "SOLIDIFY")
    solid.thickness = 0.012
    solid.material_offset = 1
    turn = f.to_blender(*aim).normalized().to_track_quat("Z", "Y").to_matrix().to_4x4()
    ob.matrix_world = Matrix.Translation(f.to_blender(*centre)) @ turn
    return ob


def case(m, body, trim, bevel=0.03):
    f.box("case", -CX, CX, -CY, CY, 0.0, CH, m[body], bevel=bevel)
    # A bumper band round the foot.
    f.box("bumper", -CX - 0.012, CX + 0.012, -CY - 0.012, CY + 0.012, 0.0, 0.035, m[trim], bevel=0.01)


def scope(m, screen, sweep, rim="dark"):
    """A round screen on top, a rim round it, a sweep sector and a blip."""
    top = CH
    f.cylinder("scope rim", (SX, 0, top), SR + 0.03, 0.04, m[rim], inner=SR - 0.005)
    f.cylinder("screen", (SX, 0, top), SR, 0.02, m[screen])
    sector("sweep", SX, 0, 0.0, SR * 0.94, -math.pi * 0.55, -math.pi * 0.25, top + 0.02, top + 0.024, m[sweep])
    line = m[screen + " line"]
    f.cylinder("ring", (SX, 0, top + 0.02), SR * 0.55 + 0.007, 0.003, line, inner=SR * 0.55 - 0.007)
    for a in (0, math.pi / 2):
        f.rod(f"cross {a}", (SX - SR * 0.9 * math.cos(a), -SR * 0.9 * math.sin(a), top + 0.021),
              (SX + SR * 0.9 * math.cos(a), SR * 0.9 * math.sin(a), top + 0.021), 0.007, line, sides=6)
    f.cylinder("blip", (SX + SR * 0.45, -SR * 0.35, top + 0.02), 0.032, 0.012, m["blip"], sides=16)


def board(m, name, x0, x1, chips):
    """A circuit board on the case's front face, chips on it."""
    f.box(name, x0, x1, CY - 0.002, CY + 0.012, 0.02, CH - 0.015, m[name])
    w = (x1 - x0) / chips
    for i in range(chips):
        cx = x0 + w * (i + 0.5)
        f.box(f"{name} chip {i}", cx - w * 0.32, cx + w * 0.32, CY + 0.012, CY + 0.026, 0.035, CH - 0.03, m["chip"])


def compass(m, rim, dome_height):
    """A light dial with four black ticks, a dark red needle toward the find
    and a black tail, under a glass dome."""
    f.cylinder("dial rim", (SX, 0, CH), SR + 0.025, 0.03, m[rim], inner=SR - 0.01)
    f.cylinder("dial", (SX, 0, CH), SR, 0.012, m["dial"])
    for k in range(4):
        a = math.pi * k / 2
        f.rod(f"tick {k}", (SX + SR * 0.7 * math.cos(a), SR * 0.7 * math.sin(a), CH + 0.013),
              (SX + SR * 0.92 * math.cos(a), SR * 0.92 * math.sin(a), CH + 0.013), 0.016, m["black"], sides=8)
    a = -math.pi * 0.2
    f.rod("needle", (SX, 0, CH + 0.022), (SX + SR * 0.85 * math.cos(a), SR * 0.85 * math.sin(a), CH + 0.022),
          0.04, m["needle"], sides=8)
    f.rod("needle tail", (SX, 0, CH + 0.022), (SX - SR * 0.65 * math.cos(a), -SR * 0.65 * math.sin(a), CH + 0.022),
          0.034, m["needle tail"], sides=8)
    f.cylinder("pin", (SX, 0, CH + 0.012), 0.03, 0.03, m["dark iron"], sides=16)
    dome("dome", (SX, 0, CH + 0.012), SR, dome_height, m["glass"])


def floor_1(m):
    # Stone-brick foot, a wooden box, a glass dome over a compass.
    foot = 0.04
    f.box("foot", -CX - 0.03, CX + 0.03, -CY - 0.03, CY + 0.03, 0.0, foot, m["stone"], bevel=0.01)
    for x in (-0.12, 0.12):
        f.box(f"joint {x}", x - 0.005, x + 0.005, CY + 0.029, CY + 0.032, 0.0, foot, m["black"])
    f.box("case", -CX, CX, -CY, CY, foot, CH, m["wood"], bevel=0.02)
    for x in (-0.14, 0.12):
        f.box(f"seam {x}", x - 0.006, x + 0.006, -CY + 0.01, CY - 0.01, CH - 0.004, CH + 0.002, m["black"])
    compass(m, "wood", SR * 0.6)
    # A wooden knob to wind it, on the right.
    f.cylinder("knob", (0.24, 0.02, CH), 0.07, 0.06, m["wood"], sides=12)
    f.cylinder("knob cap", (0.24, 0.02, CH + 0.06), 0.03, 0.01, m["dark iron"], sides=12)


def floor_2(m):
    case(m, "dark iron", "dark")
    compass(m, "dark", SR * 0.4)
    # One big gear lying on top, beside the dial.
    gx, gy, r, z = 0.22, 0.09, 0.105, CH
    f.cylinder("gear", (gx, gy, z), r, 0.035, m["gear"], sides=32)
    for k in range(12):
        a = 2 * math.pi * k / 12
        tx, ty = gx + (r + 0.015) * math.cos(a), gy + (r + 0.015) * math.sin(a)
        tooth = f.box(f"tooth {k}", -0.022, 0.022, -0.017, 0.017, z, z + 0.035, m["gear"])
        tooth.location = f.to_blender(tx, ty, z + 0.0175)
        tooth.rotation_euler = (0, 0, -a)
    f.cylinder("gear hub", (gx, gy, z + 0.035), 0.035, 0.015, m["dark"], sides=16)
    for k in range(4):
        a = 2 * math.pi * (k + 0.5) / 4
        f.cylinder(f"gear hole {k}", (gx + r * 0.55 * math.cos(a), gy + r * 0.55 * math.sin(a), z + 0.034),
                   0.022, 0.003, m["dark"], sides=16)
    # An iron horn behind it: a flared tube, leaning back.
    f.cylinder("horn post", (0.24, -0.15, CH), 0.03, 0.09, m["dark iron"], sides=16)
    dish("horn", (0.24, -0.15, CH + 0.17), 0.11, 0.11, (0.3, 0.6, 1.0), m["iron"], m["iron"])


def floor_3(m):
    case(m, "steel", "dark")
    board(m, "green board", -CX + 0.04, CX - 0.04, 4)
    scope(m, "green screen", "green sweep")
    # A copper coil aerial facing out: loops on a short mast.
    f.cylinder("mast", (0.24, 0, CH), 0.022, 0.06, m["dark"], sides=16)
    for k in range(4):
        loop = f.cylinder(f"coil {k}", (0, 0, 0), 0.11, 0.014, m["copper"], inner=0.093, sides=40)
        loop.matrix_world = Matrix.Translation(f.to_blender(0.24, 0.02 * (k - 1.5), CH + 0.17)) \
            @ Matrix.Rotation(math.pi / 2, 4, "X")


def floor_5(m):
    case(m, "steel", "dark")
    board(m, "red board", -CX + 0.04, 0.06, 3)
    board(m, "blue board", 0.1, CX - 0.04, 2)
    scope(m, "cyan screen", "cyan sweep")
    f.cylinder("mast", (0.24, 0, CH), 0.025, 0.06, m["dark"], sides=16)
    dish("dish", (0.24, 0, CH + 0.15), 0.16, 0.05, (0.2, 0.7, 1.0), m["steel"], m["dark"])
    f.rod("feed", (0.24, 0, CH + 0.15), (0.26, 0.09, CH + 0.28), 0.011, m["gold"], sides=8)


def floor_6(m):
    case(m, "lds", "copper", bevel=0.035)
    # Copper honeycomb along the front edge, as the low density structure.
    for i in range(8):
        x = -CX + 0.06 + i * 0.08
        f.cylinder(f"cell {i}", (x, CY, 0.065), 0.036, -0.015, m["copper"], axis="y", sides=6, inner=0.026,
                   smooth=False)
    scope(m, "blue screen", "blue sweep", rim="copper")
    f.cylinder("mast", (0.24, 0, CH), 0.026, 0.07, m["steel"], sides=16)
    dish("dish", (0.24, 0, CH + 0.19), 0.2, 0.07, (0.15, 0.7, 1.0), m["lds"], m["lds"])
    f.rod("feed", (0.24, 0, CH + 0.19), (0.26, 0.11, CH + 0.34), 0.012, m["copper"], sides=8)
    f.cylinder("tip", (0.26, 0.11, CH + 0.34), 0.028, 0.025, m["blip"], sides=16)


FLOORS = {"1": floor_1, "2": floor_2, "3": floor_3, "5": floor_5, "6": floor_6}


def turn_model(angle):
    spin = Matrix.Rotation(math.radians(angle), 4, "Z")
    bpy.context.view_layer.update()
    for ob in f.models(bpy.context.scene):
        ob.matrix_world = spin @ ob.matrix_world


def main():
    out, *only = f.args()
    for floor, build in FLOORS.items():
        if only and floor not in only:
            continue
        scene = f.new_scene(samples=SAMPLES, **LIGHT)
        build(materials())
        turn_model(TURN)
        f.icon(scene, f"{out}/resource-radar-{floor}.png", FRAME, GROUND)
        print(f"rendered resource radar {floor}")


main()
