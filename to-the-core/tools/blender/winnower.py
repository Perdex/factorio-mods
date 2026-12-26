"""The winnower (prototypes/grinding.lua), 3x3: a Dutch stage mill
(stellingmolen). A brick base, a tarred timber smock body with a gallery
round it, and a cap whose four canvas sails face the camera. What it does
shows: dust goes into the hopper on the west side; on the east, the sails
drive a winnowing fan through a belt (its pulley turns), and the fan blows
the dust up through the mill and out of a tall horn on top of the cap,
flared and open to the sky. The dust itself is the game's smoke, blown out of
the horn's mouth (HORN_MOUTH) by runtime/winnower.lua.

Outputs into <graphics> (the mod's graphics directory), 64 px a tile:
  entities/winnower.png         FRAMES frames of FRAME tiles, COLUMNS a row
  entities/winnower-shadow.png  the same frames' shadows (the sails turn)
  icons/winnower.png            64 px

Run: python3 tools/blender_render.py winnower src/graphics
"""
import math
import os
import tempfile

import bpy
from mathutils import Matrix

import factorio as f

# Wide for the sails and the shadow falling east; tall for the sails. The prototype's shift is {0, FRAME[1] / 2 - FRAME[2]}.
FRAME = (9, 6, 4.2)
ICON = (5.4, 3.75)
FRAMES, COLUMNS = 32, 8
SAMPLES = 48
LIGHT = dict(f.BASE_LIGHT, sun_strength=3.5)

BRICK, TAR, TIMBER = (124, 64, 44), (46, 44, 42), (92, 66, 42)
CANVAS, WHITE, GREEN = (214, 202, 176), (200, 196, 186), (52, 92, 62)
DUST = (196, 178, 140)
GRIME = (52, 44, 36)

BASE_R, BASE_TOP = 1.12, 0.78        # the brick base (eight-sided)
STAGE_R, STAGE_Z = 1.32, 0.8         # the gallery
BODY_TOP, BODY_R_TOP = 3.3, 0.55    # the smock body tapers up to the cap
HUB = (0, 0.8, 3.56)                # where the sails turn, south of the cap
TILT = math.radians(10)              # the windshaft leans back
SAIL_R, SAIL_IN, SAIL_W = 2.1, 0.45, 0.46
# Dutch mills turn anticlockwise seen from the front; four sails repeat
# every quarter turn, which the loop makes.
SAIL_TURN = -math.pi / 2

# The dust horn: its foot in the cap, east of the crown, rising straight up
# and flaring to its mouth. runtime/winnower.lua blows the dust from the
# mouth: on the screen x, y - RISE * z from the winnower's middle.
HORN = (0.3, -0.1, 3.6)
HORN_MOUTH = (0.3, -0.1, 4.85)
HORN_R, HORN_MOUTH_R = 0.09, 0.34


def materials():
    return {
        "brick": f.material("brick", BRICK, roughness=0.85, grain=0.25, grain_scale=14, bump=0.3,
                            tint=GRIME, tint_amount=0.2, tint_scale=18),
        "tar": f.material("tar", TAR, roughness=0.6, grain=0.25, grain_scale=8, bump=0.15,
                          tint=(74, 64, 52), tint_amount=0.3, tint_scale=14),
        "timber": f.material("timber", TIMBER, roughness=0.7, grain=0.3, grain_scale=10, bump=0.1,
                             tint=GRIME, tint_amount=0.15, tint_scale=18),
        "canvas": f.material("canvas", CANVAS, roughness=0.9, grain=0.12, grain_scale=24,
                             tint=(170, 156, 128), tint_amount=0.3, tint_scale=10),
        "white": f.material("white", WHITE, roughness=0.6, grain=0.1, grain_scale=30),
        "green": f.material("green", GREEN, roughness=0.55, grain=0.1, grain_scale=30),
        "iron": f.material("iron", (66, 66, 70), metallic=0.6, roughness=0.45, grain=0.2, grain_scale=30,
                           tint=(96, 60, 36), tint_amount=0.4),
        "dust": f.material("dust heap", DUST, roughness=0.95, grain=0.3, grain_scale=60, bump=0.5),
        "dark": f.material("dark", (24, 22, 20), roughness=0.9),
    }


def octagon(radius, z, turn=math.pi / 8):
    return [(radius * math.cos(turn + k * math.pi / 4), radius * math.sin(turn + k * math.pi / 4), z)
            for k in range(8)]


def solid(name, rings, mat):
    """A closed solid from loops of game points stacked bottom to top."""
    import bmesh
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
    return f._object(name, mesh, mat, smooth=False)


def mill(m):
    """The mill that stands still: base, gallery, body, cap, hopper, fan."""
    solid("base", [octagon(BASE_R, 0), octagon(BASE_R - 0.04, BASE_TOP)], m["brick"])
    # The gallery: a timber deck on posts, with a rail round it.
    f.cylinder("stage", (0, 0, STAGE_Z - 0.05), STAGE_R, 0.05, m["timber"], sides=8, inner=BASE_R - 0.1)
    for k in range(8):
        a = math.pi / 8 + k * math.pi / 4
        x, y = (STAGE_R - 0.06) * math.cos(a), (STAGE_R - 0.06) * math.sin(a)
        f.rod(f"stage post {k}", (x, y, 0), (x, y, STAGE_Z - 0.05), 0.025, m["timber"], sides=8)
        f.rod(f"stay {k}", (x * 0.75, y * 0.75, 0.35), (x, y, STAGE_Z - 0.05), 0.018, m["timber"], sides=8)
        f.rod(f"rail post {k}", (x, y, STAGE_Z), (x, y, STAGE_Z + 0.22), 0.014, m["timber"], sides=8)
    rail = octagon(STAGE_R - 0.06, STAGE_Z + 0.22)
    for k in range(8):
        f.rod(f"rail {k}", rail[k], rail[(k + 1) % 8], 0.012, m["timber"], sides=8)
    # The smock body, tarred, tapering to the cap; a white-framed green door
    # onto the gallery, and windows.
    solid("body", [octagon(BASE_R - 0.06, BASE_TOP - 0.02), octagon(BODY_R_TOP, BODY_TOP)], m["tar"])
    f.box("door frame", -0.17, 0.17, 1.0, 1.035, STAGE_Z, STAGE_Z + 0.5, m["white"])
    f.box("door", -0.13, 0.13, 1.03, 1.045, STAGE_Z, STAGE_Z + 0.46, m["green"])
    # Windows up the front face, set in where it has tapered to.
    def front(z):
        r0, z0 = BASE_R - 0.06, BASE_TOP - 0.02
        return (r0 + (BODY_R_TOP - r0) * (z - z0) / (BODY_TOP - z0)) * math.cos(math.pi / 8)
    for k, z in enumerate((1.65, 2.45)):
        y = front(z + 0.09) - 0.02
        f.box(f"window {k}", -0.08, 0.08, y, y + 0.04, z, z + 0.18, m["white"])
        f.box(f"pane {k}", -0.05, 0.05, y + 0.03, y + 0.045, z + 0.03, z + 0.15, m["dark"])
    # The cap: a curved, boat-shaped roof turned into the (camera's) wind,
    # the windshaft out of its front.
    cap = [octagon(BODY_R_TOP + 0.04, BODY_TOP), octagon(BODY_R_TOP + 0.02, BODY_TOP + 0.2),
           octagon(BODY_R_TOP - 0.18, BODY_TOP + 0.45), octagon(0.12, BODY_TOP + 0.6)]
    solid("cap", cap, m["tar"])
    f.rod("windshaft", (0, 0.2, HUB[2] - 0.12), HUB, 0.07, m["iron"], sides=16)
    # The hopper on the west side, full of dust.
    top, low = 0.3, 0.12
    solid("hopper", [[(-1.3 + dx * low, dy * low, 0.28) for dx, dy in ((-1, -1), (1, -1), (1, 1), (-1, 1))],
                     [(-1.3 + dx * top, dy * top, 0.66) for dx, dy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]],
          m["timber"])
    f.box("hopper dust", -1.58, -1.02, -0.28, 0.28, 0.6, 0.65, m["dust"])
    f.box("hopper legs", -1.42, -1.18, -0.08, 0.08, 0, 0.3, m["timber"])
    # The winnowing fan on the east side: a round housing against the base,
    # the belt down to it from the body.
    f.cylinder("fan housing", (1.3, 0.14, 0.38), 0.3, 0.32, m["timber"], axis="y", sides=24)
    f.rod("fan axle", (1.3, 0.48, 0.38), (1.3, 0.56, 0.38), 0.03, m["iron"], sides=12)
    f.rod("belt a", (1.0, 0.54, 1.05), (1.24, 0.54, 0.4), 0.015, m["dark"], sides=8)
    f.rod("belt b", (1.08, 0.54, 1.1), (1.36, 0.54, 0.43), 0.015, m["dark"], sides=8)
    # The fan blows the dust up through the body and out of a horn on the
    # cap, straight up to the sky: narrow out of the cap, flaring at the top
    # like a trumpet's bell, with a rolled lip and a dark throat.
    x, y, z = HORN
    top = HORN_MOUTH[2]
    path = []
    for k in range(13):
        t = k / 12
        path.append(((x, y, z + (top - z) * t), HORN_R + (HORN_MOUTH_R - HORN_R) * t ** 3))
    tube("horn", path, m["iron"], sides=24).modifiers.new("thick", "SOLIDIFY").thickness = 0.02
    f.cylinder("horn collar", (x, y, z), 0.14, 0.1, m["iron"], sides=20)
    f.cylinder("horn band", (x, y, z + (top - z) * 0.45), HORN_R + 0.025, 0.05, m["iron"], sides=20)
    f.cylinder("horn lip", (x, y, top - 0.03), HORN_MOUTH_R + 0.02, 0.05, m["iron"], sides=32,
               inner=HORN_MOUTH_R - 0.03)
    f.cylinder("horn throat", (x, y, top - 0.16), HORN_MOUTH_R * 0.62, 0.01, m["dark"], sides=24)


def tube(name, path, mat, sides=16):
    """An open tube swept along `path`, a list of (game point, radius): a
    ring across the path at each point."""
    import bmesh
    from mathutils import Vector
    points = [Vector(f.to_blender(*p)) for p, _ in path]
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    rings = []
    for i, (p, (_, r)) in enumerate(zip(points, path)):
        along = (points[min(i + 1, len(points) - 1)] - points[max(i - 1, 0)]).normalized()
        side = along.cross(Vector((0, 1, 0)))
        if side.length < 1e-6:
            side = along.cross(Vector((1, 0, 0)))
        side.normalize()
        up = along.cross(side)
        rings.append([bm.verts.new(p + r * (math.cos(2 * math.pi * k / sides) * side
                                            + math.sin(2 * math.pi * k / sides) * up))
                      for k in range(sides)])
    for low, high in zip(rings, rings[1:]):
        for k in range(sides):
            j = (k + 1) % sides
            bm.faces.new((low[k], low[j], high[j], high[k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    return f._object(name, mesh, mat)


def sails(m):
    """Four lattice sails with canvas, about the hub; turned as one."""
    parts = [f.cylinder("hub", (0, -0.06, 0), 0.11, 0.14, m["iron"], axis="y", sides=16)]
    for k in range(4):
        piece = [f.box(f"stock {k}", 0.05, SAIL_R + 0.05, -0.04, 0.0, -0.035, 0.035, m["timber"])]
        # The canvas trails the stock (below it as the right-hand sail goes
        # up); the lattice over it; a leading board on the other side.
        piece.append(f.box(f"canvas {k}", SAIL_IN, SAIL_R, 0.0, 0.012, -SAIL_W, -0.035, m["canvas"]))
        for bar in range(11):
            x = SAIL_IN + (SAIL_R - SAIL_IN) * bar / 10
            piece.append(f.box(f"bar {k} {bar}", x - 0.012, x + 0.012, 0.012, 0.03, -SAIL_W - 0.02, -0.03,
                               m["timber"]))
        piece.append(f.box(f"hemlath {k}", SAIL_IN, SAIL_R, 0.012, 0.03, -SAIL_W - 0.02, -SAIL_W + 0.01,
                           m["timber"]))
        piece.append(f.box(f"board {k}", SAIL_IN, SAIL_R, -0.01, 0.01, 0.035, 0.12, m["white"]))
        bpy.context.view_layer.update()
        turn = Matrix.Rotation(k * math.pi / 2, 4, "Y")
        for ob in piece:
            ob.matrix_basis = turn @ ob.matrix_basis
        parts += piece
    return f.pivot("sails", parts)


def pulley(m):
    """The fan's pulley, four-spoked, on the housing's south face."""
    parts = [f.cylinder("pulley rim", (0, -0.03, 0), 0.2, 0.03, m["iron"], axis="y", sides=24, inner=0.165)]
    for k in range(4):
        spoke = f.box(f"spoke {k}", -0.012, 0.012, -0.03, 0.0, 0.0, 0.17, m["iron"])
        bpy.context.view_layer.update()
        spoke.matrix_basis = Matrix.Rotation(k * math.pi / 2, 4, "Y") @ spoke.matrix_basis
        parts.append(spoke)
    return f.pivot("pulley", parts)


def main():
    out = f.args()[0]
    scene = f.new_scene(samples=SAMPLES, **LIGHT)
    m = materials()
    mill(m)
    turning = sails(m)
    wheel = pulley(m)
    hub = Matrix.Translation(f.to_blender(*HUB)) @ Matrix.Rotation(-TILT, 4, "X")

    def pose(frame):
        t = frame / FRAMES
        turning.matrix_world = hub @ Matrix.Rotation(SAIL_TURN * t, 4, "Y")
        # The fan turns fast: three quarter turns a loop.
        wheel.matrix_world = (Matrix.Translation(f.to_blender(1.3, 0.62, 0.38))
                              @ Matrix.Rotation(SAIL_TURN * 3 * t, 4, "Y"))

    with tempfile.TemporaryDirectory() as frames:
        sprites, shadows = [], []
        for frame in range(FRAMES):
            pose(frame)
            sprite = os.path.join(frames, f"{frame:03}.png")
            shadow = os.path.join(frames, f"{frame:03}-shadow.png")
            f.render(scene, sprite, *FRAME)
            f.shadow(scene, shadow, *FRAME)
            sprites.append(sprite)
            shadows.append(shadow)
        f.sheet(sprites, f"{out}/entities/winnower.png", COLUMNS)
        f.sheet(shadows, f"{out}/entities/winnower-shadow.png", COLUMNS)
    pose(0)
    f.icon(scene, f"{out}/icons/winnower.png", *ICON)
    print(f"rendered winnower: {FRAMES} frames")


main()
