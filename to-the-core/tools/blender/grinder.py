"""The two grinders (prototypes/grinding.lua), 2x2, told apart at a glance:

  grinder           an edge-runner mill: two upright millstones roll round a
                    stone basin on arms from a turning post, driven from a
                    brick engine house with a fire door and a chimney, on a
                    dark slate base. Sandstone, granite, brick and timber.
  electric-grinder  a ball mill: a steel drum lying on two bearing pedestals,
                    turned through a ring gear by a blue electric motor, fed
                    from a hopper, on a steel skid on a pale concrete pad.
                    Steel and safety yellow.

Few parts, each big and one clear colour, so they read at 64 px a tile; the
surfaces are factorio.surface()'s, detailed below or well above a pixel.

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
ICON = {"grinder": (3.2, 2.2), "electric-grinder": (2.08, 1.06)}
FRAMES, COLUMNS = 32, 8
SAMPLES = 96
# The base game's light is fitted to its shiny pipes: these matte, mostly
# stone and painted machines take a dimmer key.
LIGHT = dict(f.BASE_LIGHT, sun_strength=3.5)

# Each machine stands on a base of its own colour, darker or lighter than
# everything on it, so the working parts read against it at a glance: the
# grinder on cool slate, the mill on pale concrete. Weathered, as the base
# game's machines are, but each part one clear colour.
SLATE, SLATE_EDGE = (60, 64, 70), (104, 108, 114)
SANDSTONE, BED, GRANITE = (142, 116, 86), (54, 48, 42), (138, 134, 126)
BRICK, TIMBER, IRON = (138, 62, 40), (134, 90, 50), (52, 52, 56)
FIRE = (255, 150, 50)
CONCRETE, STEEL, DARK = (134, 130, 120), (168, 174, 182), (36, 38, 42)
YELLOW, BLUE = (222, 166, 22), (40, 92, 168)
GRIME, RUST, SOOT = (46, 40, 34), (110, 62, 34), (28, 26, 24)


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


def spun(ob, angle, axis):
    """Turn a part built off the axis round it (game x or z through the
    origin)."""
    ob.matrix_basis = Matrix.Rotation(angle, 4, axis.upper()) @ ob.matrix_basis
    return ob


# --- the grinder: an edge-runner mill ------------------------------------------

BASIN_R, BASIN_IN, BASIN_TOP = 0.84, 0.72, 0.38
BED_TOP = 0.18
# Two runners: half a turn of the post looks like a whole one. Rolling half
# a turn round the basin turns a runner ORBIT / WHEEL_R (4/3) of a half
# turn, which its six grooves repeat after.
ORBIT, WHEEL_R, WHEEL_W = 0.44, 0.33, 0.22
WHEEL_GROOVES = 6
AXLE_Z = BED_TOP + WHEEL_R
GEAR_Z = 0.92


def grinder_materials():
    return {
        "slate": f.surface("slate", SLATE, roughness=0.85, mottle=0.12, mottle_scale=3, grain=0.06, bump=0.15,
                           edge=SLATE_EDGE, edge_width=0.02, dirt=GRIME, dirt_amount=0.6),
        "sandstone": f.surface("sandstone", SANDSTONE, roughness=0.9, mottle=0.1, grain=0.08, bump=0.2,
                               stain=GRIME, stain_amount=0.35, stain_scale=4, edge=(186, 164, 128),
                               dirt=GRIME, dirt_amount=0.5),
        "bed": f.surface("bed", BED, roughness=0.95, mottle=0.15, mottle_scale=6, grain=0.2, grain_scale=160,
                         bump=0.6),
        "granite": f.surface("granite", GRANITE, roughness=0.7, mottle=0.1, grain=0.12, grain_scale=220,
                             bump=0.1, edge=(206, 204, 196), dirt=GRIME, dirt_amount=0.4),
        "groove": f.surface("groove", (70, 66, 60), roughness=0.9, mottle=0, grain=0.05),
        "brick": f.surface("brick", BRICK, roughness=0.85, mottle=0.12, mottle_scale=5, grain=0.08, bump=0.2,
                           stain=SOOT, stain_amount=0.25, stain_scale=3, edge=(170, 92, 64),
                           dirt=GRIME, dirt_amount=0.5),
        "timber": f.surface("timber", TIMBER, roughness=0.75, mottle=0.12, mottle_scale=6, grain=0.1,
                            grain_scale=120, edge=(170, 128, 84), dirt=GRIME, dirt_amount=0.5),
        "iron": f.surface("iron", IRON, metallic=0.6, roughness=0.5, mottle=0.1, grain=0.05, stain=RUST,
                          stain_amount=0.3, stain_scale=5, edge=(120, 120, 122), dirt=SOOT, dirt_amount=0.4),
        "soot": f.surface("soot", SOOT, roughness=0.9, mottle=0.1),
        "fire": f.material("fire", FIRE, roughness=0.5, emission=2.0),
    }


def runner(name, m):
    """A millstone standing on its edge, its axle along x, about the origin;
    grooves dressed into both faces."""
    parts = [f.cylinder(name, (-WHEEL_W / 2, 0, 0), WHEEL_R, WHEEL_W, m["granite"], axis="x", sides=48)]
    parts.append(f.cylinder(name + " hub", (-WHEEL_W / 2 - 0.03, 0, 0), 0.09, WHEEL_W + 0.06, m["iron"], axis="x",
                            sides=20))
    for k in range(WHEEL_GROOVES):
        for side in (-1, 1):
            x = side * (WHEEL_W / 2 + 0.002)
            groove = f.box(f"{name} groove {k} {side}", x - 0.005, x + 0.005, -0.026, 0.026, 0.12, WHEEL_R - 0.045,
                           m["groove"])
            parts.append(spun(groove, 2 * math.pi * k / WHEEL_GROOVES, "x"))
    return parts


def grinder(m):
    """The fixed parts, and a function setting the turning ones for a frame."""
    # A slate base in four flags.
    for k, (x0, x1, y0, y1) in enumerate(((-0.96, -0.01, -0.96, -0.01), (0.01, 0.96, -0.96, -0.01),
                                          (-0.96, -0.01, 0.01, 0.96), (0.01, 0.96, 0.01, 0.96))):
        f.box(f"flag {k}", x0, x1, y0, y1, 0, 0.1, m["slate"], bevel=0.02)
    f.cylinder("basin", (0, 0, 0.1), BASIN_R, BASIN_TOP - 0.1, m["sandstone"], inner=BASIN_IN, sides=64)
    f.cylinder("basin band", (0, 0, BASIN_TOP - 0.06), BASIN_R + 0.012, 0.06, m["iron"], inner=BASIN_R - 0.02,
               sides=64)
    f.cylinder("bed", (0, 0, 0.1), BASIN_IN, BED_TOP - 0.1, m["bed"], sides=64)

    # The engine house in the back corner: a fire door facing the camera, a
    # chimney, and the shaft out of its wall to the crown gear.
    hx0, hy1 = 0.6, -0.6
    f.box("engine house", hx0, 0.96, -0.96, hy1, 0.1, 1.0, m["brick"], bevel=0.02)
    f.box("engine roof", hx0 - 0.025, 0.985, -0.985, hy1 + 0.025, 1.0, 1.06, m["iron"], bevel=0.012)
    f.box("fire door frame", 0.64, 0.92, hy1, hy1 + 0.025, 0.14, 0.44, m["iron"], bevel=0.006)
    f.box("fire door", 0.68, 0.88, hy1 + 0.02, hy1 + 0.035, 0.17, 0.4, m["fire"])
    f.cylinder("chimney", (0.82, -0.82, 1.06), 0.095, 0.72, m["iron"], sides=24)
    f.cylinder("chimney cap", (0.82, -0.82, 1.74), 0.12, 0.06, m["soot"], sides=24)
    f.rod("drive shaft", (0.66, -0.66, GEAR_Z + 0.03), (0.12, -0.12, GEAR_Z + 0.03), 0.04, m["iron"])

    # The turning part: post, crown gear, arms and the two runners.
    turning = [
        f.cylinder("post", (0, 0, BED_TOP), 0.09, GEAR_Z + 0.14 - BED_TOP, m["iron"], sides=24),
        f.cylinder("crown gear", (0, 0, GEAR_Z - 0.06), 0.22, 0.07, m["timber"], sides=48),
        f.rod("arm", (-ORBIT - 0.17, 0, AXLE_Z), (ORBIT + 0.17, 0, AXLE_Z), 0.045, m["iron"]),
        f.rod("brace a", (0, 0, GEAR_Z - 0.07), (ORBIT - 0.04, 0, AXLE_Z + 0.04), 0.035, m["timber"]),
        f.rod("brace b", (0, 0, GEAR_Z - 0.07), (-ORBIT + 0.04, 0, AXLE_Z + 0.04), 0.035, m["timber"]),
    ]
    for k in range(12):
        tooth = f.box(f"cog {k}", 0.19, 0.27, -0.032, 0.032, GEAR_Z - 0.05, GEAR_Z + 0.01, m["timber"],
                      bevel=0.006)
        turning.append(spun(tooth, 2 * math.pi * k / 12, "z"))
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

DRUM_X0, DRUM_X1, DRUM_R, DRUM_Z = -0.6, 0.32, 0.44, 0.6
GEAR_X, GEAR_R = 0.2, 0.53
# A quarter turn a loop: the ribs (4) and gear teeth (24) line up again.
DRUM_TURN = math.pi / 2
GEAR_TEETH = 24


def mill_materials():
    return {
        "concrete": f.surface("concrete", CONCRETE, roughness=0.9, mottle=0.1, mottle_scale=3, grain=0.08,
                              bump=0.2, stain=GRIME, stain_amount=0.12, stain_scale=3, edge=(166, 162, 152),
                              edge_width=0.02, dirt=GRIME, dirt_amount=0.7),
        "steel": f.surface("steel", STEEL, metallic=0.7, roughness=0.42, mottle=0.08, mottle_scale=3, grain=0.04,
                           bump=0.03, edge=(196, 200, 206), dirt=GRIME, dirt_amount=0.4),
        "dark": f.surface("dark", DARK, metallic=0.5, roughness=0.5, mottle=0.1, grain=0.05,
                          edge=(92, 94, 98), dirt=SOOT, dirt_amount=0.3),
        "yellow": f.surface("yellow", YELLOW, roughness=0.45, mottle=0.06, grain=0.04, edge=(120, 110, 92),
                            edge_width=0.01, dirt=GRIME, dirt_amount=0.45),
        "gravel": f.surface("gravel", (70, 64, 56), roughness=0.95, mottle=0.15, mottle_scale=8, grain=0.25,
                            grain_scale=150, bump=0.7),
        "black": f.surface("black", (22, 22, 22), roughness=0.5, mottle=0),
        "blue": f.surface("blue", BLUE, metallic=0.2, roughness=0.4, mottle=0.06, grain=0.04,
                          edge=(110, 140, 180), edge_width=0.008, dirt=GRIME, dirt_amount=0.4),
        "lamp": f.material("lamp", (120, 230, 255), roughness=0.3, emission=1.5),
    }


def mill(m):
    # A concrete pad, and a steel skid on it.
    f.box("pad", -0.96, 0.96, -0.96, 0.96, 0, 0.06, m["concrete"], bevel=0.02)
    for name, y in (("skid n", -0.42), ("skid s", 0.42)):
        f.box(name, -0.92, 0.92, y - 0.07, y + 0.07, 0.06, 0.13, m["dark"], bevel=0.01)
    # Bearing pedestals, safety yellow, either end of the drum.
    for name, x0, x1 in (("pedestal w", -0.82, -0.64), ("pedestal e", 0.38, 0.54)):
        f.box(name, x0, x1, -0.3, 0.3, 0.06, DRUM_Z - 0.06, m["yellow"], bevel=0.02)
        f.box(name + " cap", x0 - 0.015, x1 + 0.015, -0.14, 0.14, DRUM_Z - 0.08, DRUM_Z + 0.1, m["dark"],
              bevel=0.015)
    # The feed hopper at the west end, over its trunnion, open at the top
    # with the gravel waiting in it.
    f.rod("feed trunnion", (-0.94, 0, DRUM_Z), (DRUM_X0, 0, DRUM_Z), 0.12, m["dark"])
    hx, low, top, z0, z1 = -0.84, 0.1, 0.26, DRUM_Z + 0.1, DRUM_Z + 0.58
    corners = ((-1, -1), (1, -1), (1, 1), (-1, 1))
    solid("hopper", [[(hx + dx * low, dy * low, z0) for dx, dy in corners],
                     [(hx + dx * top, dy * top, z1) for dx, dy in corners]], m["yellow"])
    edge = 0.045
    for name, x0, x1, y0, y1 in (("rim n", -top, top, -top, -top + edge), ("rim s", -top, top, top - edge, top),
                                 ("rim w", -top, -top + edge, -top + edge, top - edge),
                                 ("rim e", top - edge, top, -top + edge, top - edge)):
        f.box(name, hx + x0, hx + x1, y0, y1, z1 - 0.01, z1 + 0.05, m["dark"])
    f.box("feed", hx - top + edge, hx + top - edge, -top + edge, top - edge, z1 - 0.01, z1 + 0.03, m["gravel"])
    # The motor on the east end: blue, finned, a fan cover, a terminal box
    # with a lamp, and a coupling to the drum's pedestal.
    mz, mr = 0.36, 0.22
    f.rod("coupling", (0.52, 0, mz), (0.62, 0, mz), 0.07, m["dark"])
    f.box("motor foot", 0.6, 0.94, -0.24, 0.24, 0.06, 0.16, m["dark"], bevel=0.01)
    f.rod("motor", (0.6, 0, mz), (0.9, 0, mz), mr, m["blue"], sides=40)
    for k in range(4):
        x = 0.64 + k * 0.07
        f.rod(f"fin {k}", (x, 0, mz), (x + 0.02, 0, mz), mr + 0.025, m["blue"], sides=40)
    f.rod("fan cover", (0.9, 0, mz), (0.96, 0, mz), mr - 0.02, m["dark"], sides=40)
    f.box("terminal box", 0.66, 0.84, -0.1, 0.1, mz + mr - 0.02, mz + mr + 0.12, m["blue"], bevel=0.015)
    f.cylinder("lamp", (0.75, 0.07, mz + mr + 0.1), 0.035, 0.03, m["lamp"], sides=16)
    # The discharge chute under the drum, out to the south over the skid.
    f.box("chute", -0.42, -0.06, 0.3, 0.78, 0.13, 0.28, m["yellow"], bevel=0.015)

    turning = [f.rod("drum", (DRUM_X0, 0, 0), (DRUM_X1, 0, 0), DRUM_R, m["steel"], sides=64)]
    for name, x in (("flange w", DRUM_X0), ("flange e", DRUM_X1 - 0.06)):
        turning.append(f.rod(name, (x, 0, 0), (x + 0.06, 0, 0), DRUM_R + 0.05, m["dark"], sides=64))
    # Four ribs along it, to see it turn (they repeat each quarter turn).
    for k in range(4):
        rib = f.box(f"rib {k}", DRUM_X0 + 0.06, DRUM_X1 - 0.06, -0.045, 0.045, DRUM_R - 0.01, DRUM_R + 0.045,
                    m["dark"], bevel=0.012)
        turning.append(spun(rib, 2 * math.pi * k / 4, "x"))
    # The ring gear: a yellow web, dark teeth, black stripes to see it turn.
    turning.append(f.rod("gear web", (GEAR_X - 0.05, 0, 0), (GEAR_X + 0.05, 0, 0), GEAR_R - 0.04, m["yellow"],
                         sides=72))
    for k in range(GEAR_TEETH):
        tooth = f.box(f"tooth {k}", GEAR_X - 0.045, GEAR_X + 0.045, -0.03, 0.03, GEAR_R - 0.05, GEAR_R + 0.03,
                      m["dark"], bevel=0.006)
        turning.append(spun(tooth, 2 * math.pi * k / GEAR_TEETH, "x"))
    for k in range(4):
        for side in (-1, 1):
            x = GEAR_X + side * 0.051
            stripe = f.box(f"stripe {k} {side}", x - 0.002, x + 0.002, -0.07, 0.07, DRUM_R + 0.06, GEAR_R - 0.06,
                           m["black"])
            turning.append(spun(stripe, 2 * math.pi * (k + 0.5) / 4, "x"))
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
