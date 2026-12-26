"""The two grinders (prototypes/grinding.lua), 2x2, told apart at a glance:

  grinder           an edge-runner mill: two upright millstones roll round a
                    stone basin on arms from a turning post, driven from a
                    brick engine house with a fire door and a chimney. Stone,
                    brick and timber.
  electric-grinder  a ball mill: a steel drum lying on two bearing pedestals,
                    turned through a ring gear by a blue electric motor, fed
                    from a hopper, on a steel skid. Steel and safety yellow.

Outputs into <graphics> (the mod's graphics directory), 64 px a tile:
  entities/<name>.png         FRAMES frames of 4x4 tiles (256 px), COLUMNS a
                              row; the footprint's middle 2.5 tiles down
  entities/<name>-shadow.png  one frame, the same layout
  icons/<name>.png            64 px

Run: python3 tools/blender_render.py grinder src/graphics
"""
import math
import os
import tempfile

import bpy
import bmesh
from mathutils import Matrix

import factorio as f

FRAME = (4, 4, 2.5)             # width, height, ground (tiles)
# Icon frames: size, ground (tiles); the grinder's chimney stands tall.
ICON = {"grinder": (3.06, 2.08), "electric-grinder": (2.08, 1.06)}
FRAMES, COLUMNS = 32, 8
SAMPLES = 48
# The base game's light is fitted to its shiny pipes: these matte, mostly
# stone and painted machines take a dimmer key.
LIGHT = dict(f.BASE_LIGHT, sun_strength=3.5)

# Dark and weathered, as the base game's machines are.
STONE, BED, RUNNER = (104, 96, 84), (66, 60, 52), (128, 120, 106)
BRICK, TIMBER, IRON = (124, 64, 42), (110, 74, 44), (66, 66, 70)
FIRE = (255, 150, 50)
FOOTING, STEEL, DARK = (70, 66, 60), (124, 128, 132), (46, 48, 52)
YELLOW, BLUE = (196, 146, 26), (44, 82, 136)
GRIME, RUST = (52, 44, 36), (96, 60, 36)


def solid(name, rings, mat, smooth=False):
    """A closed solid from loops of game points stacked bottom to top, each
    loop the same number of points (a hopper, a frustum)."""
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


# --- the grinder: an edge-runner mill ------------------------------------------

BASIN_R, BASIN_IN, BASIN_TOP = 0.74, 0.62, 0.36
BED_TOP = 0.18
ORBIT, WHEEL_R, WHEEL_W = 0.4, 0.3, 0.17
AXLE_Z = BED_TOP + WHEEL_R
GEAR_Z = 0.86
# Two runners: half a turn of the post looks like a whole one. Rolling half
# a turn round the basin turns a runner ORBIT / WHEEL_R of a half turn (4/3
# pi), which its six grooves repeat after.
WHEEL_GROOVES = 6


def grinder_materials():
    return {
        "stone": f.material("stone", STONE, roughness=0.8, grain=0.25, grain_scale=18, bump=0.25,
                            tint=GRIME, tint_amount=0.4, tint_scale=16),
        "footing": f.material("footing", FOOTING, roughness=0.9, grain=0.3, grain_scale=20, bump=0.4,
                              tint=GRIME, tint_amount=0.45, tint_scale=18),
        "bed": f.material("bed", BED, roughness=0.95, grain=0.35, grain_scale=60, bump=0.6),
        "runner": f.material("runner", RUNNER, roughness=0.75, grain=0.2, grain_scale=22, bump=0.2,
                             tint=GRIME, tint_amount=0.35, tint_scale=9),
        "groove": f.material("groove", (60, 56, 50), roughness=0.9),
        "brick": f.material("brick", BRICK, roughness=0.8, grain=0.25, grain_scale=14, bump=0.3,
                            tint=(110, 58, 40), tint_amount=0.4, tint_scale=9),
        "timber": f.material("timber", TIMBER, roughness=0.7, grain=0.3, grain_scale=10, bump=0.1,
                             tint=GRIME, tint_amount=0.3),
        "iron": f.material("iron", IRON, metallic=0.6, roughness=0.45, grain=0.2, grain_scale=30,
                           tint=RUST, tint_amount=0.5),
        "soot": f.material("soot", (30, 28, 26), roughness=0.9),
        "fire": f.material("fire", FIRE, roughness=0.5, emission=2.0),
    }


def runner(name, m):
    """A millstone standing on its edge, its axle along x, about the origin;
    grooves dressed into both faces."""
    parts = [f.cylinder(name, (-WHEEL_W / 2, 0, 0), WHEEL_R, WHEEL_W, m["runner"], axis="x", sides=40)]
    parts.append(f.cylinder(name + " hub", (-WHEEL_W / 2 - 0.02, 0, 0), 0.07, WHEEL_W + 0.04, m["iron"], axis="x",
                            sides=16))
    for k in range(WHEEL_GROOVES):
        a = 2 * math.pi * k / WHEEL_GROOVES
        for side in (-1, 1):
            x = side * (WHEEL_W / 2 + 0.002)
            inner, outer = 0.1, WHEEL_R - 0.04
            ob = f.box(f"{name} groove {k} {side}", x - 0.004, x + 0.004, -0.018, 0.018, inner, outer, m["groove"])
            # Stand it out from the hub at angle a, round the axle (x).
            ob.matrix_basis = Matrix.Rotation(a, 4, "X") @ ob.matrix_basis
            parts.append(ob)
    return parts


def grinder(m):
    """The fixed parts, and a function setting the turning ones for a frame."""
    f.box("footing", -0.96, 0.96, -0.96, 0.96, 0, 0.08, m["footing"], bevel=0.02)
    f.cylinder("basin", (0, 0, 0.08), BASIN_R, BASIN_TOP - 0.08, m["stone"], inner=BASIN_IN, sides=56)
    f.cylinder("basin lip", (0, 0, BASIN_TOP), BASIN_R + 0.01, 0.03, m["iron"], inner=BASIN_R - 0.04, sides=56)
    f.cylinder("bed", (0, 0, 0.08), BASIN_IN, BED_TOP - 0.08, m["bed"], sides=56)

    # The engine house in the back corner: a fire door facing the camera, a
    # chimney, and a shaft over to the crown gear.
    hx0, hy1 = 0.54, -0.54
    f.box("engine house", hx0, 0.95, -0.95, hy1, 0.08, 0.7, m["brick"], bevel=0.015)
    f.box("engine roof", hx0 - 0.02, 0.97, -0.97, hy1 + 0.02, 0.7, 0.75, m["iron"], bevel=0.01)
    f.box("fire door frame", 0.58, 0.88, hy1, hy1 + 0.02, 0.12, 0.36, m["iron"])
    f.box("fire door", 0.62, 0.84, hy1 + 0.015, hy1 + 0.03, 0.15, 0.32, m["fire"])
    f.cylinder("chimney", (0.84, -0.84, 0.75), 0.07, 0.95, m["iron"], sides=20)
    f.cylinder("chimney cap", (0.84, -0.84, 1.66), 0.09, 0.05, m["soot"], sides=20)
    f.cylinder("drive column", (0.66, -0.66, 0.75), 0.04, GEAR_Z - 0.75 + 0.02, m["iron"], sides=16)
    f.rod("drive shaft", (0.66, -0.66, GEAR_Z + 0.02), (0.1, -0.1, GEAR_Z + 0.02), 0.03, m["iron"])

    # The turning part: post, crown gear, arms and the two runners.
    turning = [
        f.cylinder("post", (0, 0, BED_TOP), 0.07, GEAR_Z + 0.12 - BED_TOP, m["iron"], sides=20),
        f.cylinder("crown gear", (0, 0, GEAR_Z - 0.05), 0.17, 0.06, m["timber"], sides=40),
        f.rod("arm", (-ORBIT - 0.14, 0, AXLE_Z), (ORBIT + 0.14, 0, AXLE_Z), 0.035, m["iron"]),
        f.rod("brace a", (0, 0, GEAR_Z - 0.06), (ORBIT, 0, AXLE_Z + 0.03), 0.025, m["timber"]),
        f.rod("brace b", (0, 0, GEAR_Z - 0.06), (-ORBIT, 0, AXLE_Z + 0.03), 0.025, m["timber"]),
    ]
    for k in range(12):
        a = 2 * math.pi * k / 12
        tooth = f.box(f"cog {k}", 0.15, 0.21, -0.025, 0.025, GEAR_Z - 0.04, GEAR_Z + 0.0, m["timber"])
        tooth.matrix_basis = Matrix.Rotation(a, 4, "Z") @ tooth.matrix_basis
        turning.append(tooth)
    post = f.pivot("post", turning)
    wheels = []
    for side in (1, -1):
        wheel = f.pivot(f"runner {side}", runner(f"runner {side}", m))
        wheels.append((side, wheel))

    fire = m["fire"].node_tree.nodes["Principled BSDF"].inputs["Emission Strength"]

    def pose(frame):
        t = frame / FRAMES
        orbit = math.pi * t
        spin = -orbit * ORBIT / WHEEL_R
        post.matrix_world = Matrix.Rotation(orbit, 4, "Z")
        for side, wheel in wheels:
            wheel.matrix_world = (Matrix.Rotation(orbit, 4, "Z") @ Matrix.Translation((side * ORBIT, 0, AXLE_Z))
                                  @ Matrix.Rotation(spin * side, 4, "X"))
        fire.default_value = 2.0 + 0.5 * math.sin(2 * math.pi * t * 4) + 0.3 * math.sin(2 * math.pi * t * 7)
    return pose


# --- the electric grinder: a ball mill -----------------------------------------

DRUM_X0, DRUM_X1, DRUM_R, DRUM_Z = -0.58, 0.3, 0.38, 0.5
GEAR_X, GEAR_R = 0.2, 0.46
# A quarter turn a loop: the liner bolts (8 rows) and gear teeth (32) line
# up again.
DRUM_TURN = math.pi / 2


def mill_materials():
    return {
        "footing": f.material("footing", FOOTING, roughness=0.9, grain=0.3, grain_scale=20, bump=0.4,
                              tint=GRIME, tint_amount=0.45, tint_scale=18),
        "steel": f.material("steel", STEEL, metallic=0.7, roughness=0.35, grain=0.15, grain_scale=30, bump=0.03,
                            tint=GRIME, tint_amount=0.35, tint_scale=20),
        "dark": f.material("dark", DARK, metallic=0.5, roughness=0.5, grain=0.15, grain_scale=30,
                           tint=RUST, tint_amount=0.3),
        "yellow": f.material("yellow", YELLOW, roughness=0.45, grain=0.12, grain_scale=30,
                             tint=GRIME, tint_amount=0.45, tint_scale=8),
        "gravel": f.material("gravel", (62, 58, 52), roughness=0.95, grain=0.4, grain_scale=70, bump=0.8),
        "black": f.material("black", (24, 24, 24), roughness=0.5),
        "blue": f.material("blue", BLUE, metallic=0.2, roughness=0.4, grain=0.1, grain_scale=30,
                           tint=GRIME, tint_amount=0.3, tint_scale=8),
        "copper": f.material("copper", (190, 112, 58), metallic=0.8, roughness=0.3),
        "lamp": f.material("lamp", (120, 230, 255), roughness=0.3, emission=1.5),
    }


def mill(m):
    # A footing, and a steel skid on it: two beams and cross members.
    f.box("footing", -0.96, 0.96, -0.96, 0.96, 0, 0.04, m["footing"], bevel=0.015)
    for name, y in (("skid n", -0.42), ("skid s", 0.42)):
        f.box(name, -0.94, 0.94, y - 0.07, y + 0.07, 0.04, 0.1, m["dark"], bevel=0.008)
    for k, x in enumerate((-0.86, -0.3, 0.3, 0.86)):
        f.box(f"cross {k}", x - 0.04, x + 0.04, -0.5, 0.5, 0.04, 0.08, m["dark"])
    # Bearing pedestals, safety yellow, either end of the drum.
    for name, x0, x1 in (("pedestal w", -0.78, -0.62), ("pedestal e", 0.36, 0.5)):
        f.box(name, x0, x1, -0.26, 0.26, 0.08, DRUM_Z - 0.04, m["yellow"], bevel=0.015)
        f.box(name + " cap", x0 - 0.01, x1 + 0.01, -0.12, 0.12, DRUM_Z - 0.06, DRUM_Z + 0.08, m["dark"], bevel=0.01)
    # The feed hopper at the west end, over its trunnion.
    f.rod("feed trunnion", (-0.94, 0, DRUM_Z), (DRUM_X0, 0, DRUM_Z), 0.1, m["dark"])
    top, low = 0.22, 0.08
    solid("hopper", [[(-0.84 + dx * low, dy * low, DRUM_Z + 0.08) for dx, dy in ((-1, -1), (1, -1), (1, 1), (-1, 1))],
                     [(-0.84 + dx * top, dy * top, DRUM_Z + 0.52) for dx, dy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]],
          m["yellow"])
    # Open at the top: a rim, and the gravel waiting in it.
    for name, x0, x1, y0, y1 in (("rim n", -1.07, -0.61, -0.25, -0.21), ("rim s", -1.07, -0.61, 0.21, 0.25),
                                 ("rim w", -1.07, -1.03, -0.25, 0.25), ("rim e", -0.65, -0.61, -0.25, 0.25)):
        f.box(name, x0, x1, y0, y1, DRUM_Z + 0.5, DRUM_Z + 0.55, m["dark"])
    f.box("feed", -1.03, -0.65, -0.21, 0.21, DRUM_Z + 0.5, DRUM_Z + 0.535, m["gravel"])
    # The motor on the east end: blue, finned, a fan cover, a terminal box
    # with a lamp, and a coupling to the drum.
    f.rod("coupling", (0.5, 0, DRUM_Z - 0.12), (0.58, 0, DRUM_Z - 0.12), 0.06, m["dark"])
    f.box("motor foot", 0.56, 0.94, -0.2, 0.2, 0.08, 0.16, m["dark"])
    f.rod("motor", (0.58, 0, 0.36), (0.9, 0, 0.36), 0.18, m["blue"], sides=32)
    for k in range(5):
        x = 0.62 + k * 0.06
        f.rod(f"fin {k}", (x, 0, 0.36), (x + 0.015, 0, 0.36), 0.2, m["blue"], sides=32)
    f.rod("fan cover", (0.9, 0, 0.36), (0.95, 0, 0.36), 0.16, m["dark"], sides=32)
    f.box("terminal box", 0.66, 0.82, -0.08, 0.08, 0.52, 0.62, m["blue"], bevel=0.01)
    f.cylinder("lamp", (0.74, 0.06, 0.6), 0.025, 0.02, m["lamp"], sides=12)
    # Discharge chute under the east end, to the south.
    f.box("chute", 0.05, 0.3, 0.2, 0.62, 0.08, 0.2, m["dark"], bevel=0.01)

    turning = [f.rod("drum", (DRUM_X0, 0, 0), (DRUM_X1, 0, 0), DRUM_R, m["steel"], sides=48)]
    for name, x in (("flange w", DRUM_X0), ("flange e", DRUM_X1 - 0.05)):
        turning.append(f.rod(name, (x, 0, 0), (x + 0.05, 0, 0), DRUM_R + 0.04, m["dark"], sides=48))
    # Rows of liner bolts along the drum, between the flanges.
    for row in range(8):
        a = 2 * math.pi * (row + 0.5) / 8
        for k in range(5):
            x = DRUM_X0 + 0.12 + k * 0.13
            if abs(x - GEAR_X) < 0.08:
                continue
            bolt = f.box(f"bolt {row} {k}", x - 0.018, x + 0.018, -0.018, 0.018, DRUM_R - 0.01, DRUM_R + 0.02,
                         m["dark"])
            bolt.matrix_basis = Matrix.Rotation(a, 4, "X") @ bolt.matrix_basis
            turning.append(bolt)
    # Four ribs along it, to see it turn (they repeat each quarter turn).
    for k in range(4):
        a = 2 * math.pi * k / 4
        rib = f.box(f"rib {k}", DRUM_X0 + 0.05, DRUM_X1 - 0.05, -0.035, 0.035, DRUM_R - 0.01, DRUM_R + 0.035,
                    m["dark"], bevel=0.01)
        rib.matrix_basis = Matrix.Rotation(a, 4, "X") @ rib.matrix_basis
        turning.append(rib)
    # The ring gear: yellow web, dark teeth.
    turning.append(f.rod("gear web", (GEAR_X - 0.04, 0, 0), (GEAR_X + 0.04, 0, 0), GEAR_R - 0.03, m["yellow"],
                         sides=64))
    for k in range(32):
        a = 2 * math.pi * k / 32
        tooth = f.box(f"tooth {k}", GEAR_X - 0.035, GEAR_X + 0.035, -0.022, 0.022, GEAR_R - 0.04, GEAR_R + 0.02,
                      m["dark"])
        tooth.matrix_basis = Matrix.Rotation(a, 4, "X") @ tooth.matrix_basis
        turning.append(tooth)
    # Black stripes on the web, to see it turn.
    for k in range(4):
        a = 2 * math.pi * k / 4
        for side in (-1, 1):
            x = GEAR_X + side * 0.041
            stripe = f.box(f"stripe {k} {side}", x - 0.002, x + 0.002, -0.05, 0.05, DRUM_R + 0.05, GEAR_R - 0.05,
                           m["black"])
            stripe.matrix_basis = Matrix.Rotation(a, 4, "X") @ stripe.matrix_basis
            turning.append(stripe)
    drum = f.pivot("drum", turning)
    lamp = m["lamp"].node_tree.nodes["Principled BSDF"].inputs["Emission Strength"]

    def pose(frame):
        t = frame / FRAMES
        drum.matrix_world = Matrix.Translation((0, 0, DRUM_Z)) @ Matrix.Rotation(-DRUM_TURN * t, 4, "X")
        lamp.default_value = 1.2 + 0.4 * math.sin(2 * math.pi * t * 2)
    return pose


# --- rendering ------------------------------------------------------------------

def render(name, build, materials, out):
    scene = f.new_scene(samples=SAMPLES, **LIGHT)
    pose = build(materials())
    with tempfile.TemporaryDirectory() as frames:
        paths = []
        for frame in range(FRAMES):
            pose(frame)
            path = os.path.join(frames, f"{frame:03}.png")
            f.render(scene, path, *FRAME)
            paths.append(path)
        f.sheet(paths, f"{out}/entities/{name}.png", COLUMNS)
    pose(0)
    f.shadow(scene, f"{out}/entities/{name}-shadow.png", *FRAME)
    f.icon(scene, f"{out}/icons/{name}.png", *ICON[name])
    print(f"rendered {name}: {FRAMES} frames")


def main():
    out = f.args()[0]
    only = f.args()[1:]
    for name, build, materials in (("grinder", grinder, grinder_materials),
                                   ("electric-grinder", mill, mill_materials)):
        if not only or name in only:
            render(name, build, materials, out)


main()
