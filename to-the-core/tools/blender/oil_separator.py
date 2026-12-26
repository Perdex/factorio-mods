"""The oil separator (prototypes/grinding.lua), 3x3: a settling tank on an
oily steel deck. Oil sand goes into a yellow hopper on the west and up an
auger into the tank, open on top, where a rake turns slowly over the black
crude, driven by a blue motor on a bridge across it; a sight glass on the
front glows with the oil, and the oil pipe runs out to the north edge
(the fluid connection), a red valve wheel on it.

Few parts, each big and one clear colour, on a dark base, as the grinders
(grinder.py); the surfaces are factorio.surface()'s.

Outputs into <graphics> (the mod's graphics directory), 64 px a tile:
  entities/oil-separator.png         FRAMES frames of FRAME tiles, COLUMNS a
                                     row; the footprint's middle 1 tile
                                     below the frame's (shift {0, -1})
  entities/oil-separator-shadow.png  one frame, the same layout
  icons/oil-separator.png            64 px, the tank alone (ICON_HIDE)

Run: python3 tools/blender_render.py oil_separator src/graphics
"""
import math
import os
import tempfile

from mathutils import Matrix

import factorio as f

FRAME = (6, 5, 3.5)             # width, height, ground (tiles): room east for the shadow
# The icon shows the tank alone, filling it: these parts left out.
ICON_HIDE = ("plate", "leg", "hopper", "rim ", "oil sand", "auger", "pipe", "elbow", "flange", "valve", "spoke")
FRAMES, COLUMNS = 32, 8
SAMPLES = 96
LIGHT = dict(f.BASE_LIGHT, sun_strength=3.5)

DECK, DECK_EDGE = (58, 60, 64), (106, 108, 112)
CREAM, YELLOW, BLUE, RED = (204, 194, 168), (222, 166, 22), (40, 92, 168), (172, 40, 32)
DARK, OIL, SAND = (36, 38, 42), (40, 28, 16), (66, 50, 34)
GLOW = (255, 150, 40)
GRIME, RUST, SOOT = (46, 40, 34), (110, 62, 34), (28, 26, 24)

TANK_X, TANK_Y, TANK_R = 0.5, 0.3, 0.8     # south-east of the middle, clear of the pipe
TANK_TOP, OIL_Z = 1.5, 1.36
RAKE_R, RAKE_Z = 0.66, 1.42
# Two rake arms: half a turn makes the loop. They start across the bridge,
# not under it.
RAKE_TURN, RAKE_START = math.pi, math.pi / 4
HOPPER = (-0.85, 0.65)


def materials():
    return {
        "deck": f.surface("deck", DECK, metallic=0.5, roughness=0.6, mottle=0.05, mottle_scale=3, grain=0.05,
                          bump=0.1, stain=(20, 16, 12), stain_amount=0.3, stain_scale=4, edge=DECK_EDGE,
                          edge_width=0.02, dirt=SOOT, dirt_amount=0.6),
        "cream": f.surface("cream", CREAM, roughness=0.5, mottle=0.06, grain=0.04, stain=(96, 76, 50),
                           stain_amount=0.15, stain_scale=4, edge=(150, 140, 120), edge_width=0.01,
                           dirt=GRIME, dirt_amount=0.5),
        "dark": f.surface("dark", DARK, metallic=0.5, roughness=0.5, mottle=0.1, grain=0.05, stain=RUST,
                          stain_amount=0.15, edge=(92, 94, 98), dirt=SOOT, dirt_amount=0.3),
        "yellow": f.surface("yellow", YELLOW, roughness=0.45, mottle=0.06, grain=0.04, edge=(120, 110, 92),
                            edge_width=0.01, dirt=GRIME, dirt_amount=0.45),
        "blue": f.surface("blue", BLUE, metallic=0.2, roughness=0.4, mottle=0.06, grain=0.04,
                          edge=(110, 140, 180), edge_width=0.008, dirt=GRIME, dirt_amount=0.4),
        "red": f.surface("red", RED, roughness=0.45, mottle=0.05, grain=0.04, edge=(200, 120, 110),
                         edge_width=0.008),
        "oil": f.surface("oil", OIL, roughness=0.22, specular=0.8, mottle=0.25, mottle_scale=5, grain=0),
        "sand": f.surface("sand", SAND, roughness=0.95, mottle=0.15, mottle_scale=8, grain=0.25, grain_scale=150,
                          bump=0.7),
        "glow": f.material("glow", GLOW, roughness=0.3, emission=1.2),
        "lamp": f.material("lamp", (120, 230, 255), roughness=0.3, emission=1.5),
    }


def separator(m):
    """The fixed parts, and a function setting the turning ones for a frame."""
    # The deck: three steel plates.
    for k, (x0, x1) in enumerate(((-1.46, -0.5), (-0.48, 0.48), (0.5, 1.46))):
        f.box(f"plate {k}", x0, x1, -1.46, 1.46, 0, 0.12, m["deck"], bevel=0.02)

    # The settling tank, open on top, banded, the crude in it.
    tx, ty = TANK_X, TANK_Y
    f.cylinder("tank", (tx, ty, 0.12), TANK_R, TANK_TOP - 0.12, m["cream"], inner=TANK_R - 0.05, sides=72)
    f.cylinder("tank floor", (tx, ty, 0.12), TANK_R - 0.04, OIL_Z - 0.14, m["dark"], sides=72)
    f.cylinder("oil", (tx, ty, OIL_Z - 0.01), TANK_R - 0.045, 0.01, m["oil"], sides=72)
    f.cylinder("foot band", (tx, ty, 0.12), TANK_R + 0.03, 0.1, m["dark"], inner=TANK_R - 0.02, sides=72)
    f.cylinder("band", (tx, ty, 0.78), TANK_R + 0.02, 0.06, m["dark"], inner=TANK_R - 0.02, sides=72)
    f.cylinder("rim", (tx, ty, TANK_TOP - 0.04), TANK_R + 0.035, 0.08, m["dark"], inner=TANK_R - 0.07, sides=72)
    # The sight glass on its front, glowing with the oil, in a dark frame.
    front = ty + TANK_R
    f.box("sight frame", tx - 0.15, tx + 0.15, front - 0.03, front + 0.03, 0.3, 1.26, m["dark"], bevel=0.01)
    f.box("sight glass", tx - 0.1, tx + 0.1, front + 0.02, front + 0.04, 0.36, 1.2, m["glow"])

    # The bridge across the top, the motor and its gearbox on it.
    f.box("bridge", tx - TANK_R - 0.06, tx + TANK_R + 0.06, ty - 0.1, ty + 0.1, TANK_TOP + 0.04, TANK_TOP + 0.14,
          m["yellow"], bevel=0.015)
    f.box("gearbox", tx - 0.2, tx + 0.2, ty - 0.17, ty + 0.17, TANK_TOP + 0.14, TANK_TOP + 0.34, m["dark"],
          bevel=0.02)
    f.cylinder("motor", (tx, ty, TANK_TOP + 0.34), 0.16, 0.26, m["blue"], sides=40)
    for k in range(3):
        f.cylinder(f"fin {k}", (tx, ty, TANK_TOP + 0.4 + k * 0.07), 0.18, 0.02, m["blue"], sides=40)
    f.cylinder("motor cap", (tx, ty, TANK_TOP + 0.6), 0.13, 0.04, m["dark"], sides=40)
    f.cylinder("lamp", (tx + 0.1, ty + 0.1, TANK_TOP + 0.26), 0.035, 0.1, m["lamp"], sides=16)

    # The hopper of oil sand on yellow legs, and the auger up into the tank.
    hx, hy = HOPPER
    low, top, z0, z1 = 0.12, 0.4, 0.5, 1.0
    for dx in (-1, 1):
        for dy in (-1, 1):
            f.box(f"leg {dx} {dy}", hx + dx * 0.28 - 0.04, hx + dx * 0.28 + 0.04, hy + dy * 0.28 - 0.04,
                  hy + dy * 0.28 + 0.04, 0.12, z0 + 0.2, m["dark"])
    corners = ((-1, -1), (1, -1), (1, 1), (-1, 1))
    f.solid("hopper", [[(hx + dx * low, hy + dy * low, z0) for dx, dy in corners],
                       [(hx + dx * top, hy + dy * top, z1) for dx, dy in corners]], m["yellow"])
    edge = 0.05
    for name, x0, x1, y0, y1 in (("rim n", -top, top, -top, -top + edge), ("rim s", -top, top, top - edge, top),
                                 ("rim w", -top, -top + edge, -top + edge, top - edge),
                                 ("rim e", top - edge, top, -top + edge, top - edge)):
        f.box(name, hx + x0, hx + x1, hy + y0, hy + y1, z1 - 0.01, z1 + 0.05, m["yellow"], bevel=0.008)
    f.box("oil sand", hx - top + edge, hx + top - edge, hy - top + edge, hy + top - edge, z1 - 0.02, z1 + 0.03,
          m["sand"])
    f.rod("auger", (hx + 0.05, hy - 0.05, z0 + 0.05), (TANK_X - 0.55, TANK_Y + 0.05, TANK_TOP + 0.22), 0.075,
          m["dark"])
    f.rod("auger head", (TANK_X - 0.6, TANK_Y + 0.06, TANK_TOP + 0.24), (TANK_X - 0.44, TANK_Y + 0.04,
                                                                        TANK_TOP + 0.24), 0.09, m["dark"])
    f.box("auger drive", hx - 0.1, hx + 0.16, hy + 0.36, hy + 0.56, 0.12, 0.34, m["blue"], bevel=0.015)

    # The oil pipe: out of the tank's north side, round to the north edge's
    # middle (the fluid connection), a valve on it.
    pz = 0.42
    f.rod("pipe out", (TANK_X - 0.3, TANK_Y - 0.6, pz), (0, -0.7, pz), 0.11, m["dark"])
    f.cylinder("elbow", (0, -0.7, pz - 0.11), 0.11, 0.22, m["dark"], sides=32)
    f.rod("pipe", (0, -0.7, pz), (0, -1.4, pz), 0.11, m["dark"])
    f.rod("flange", (0, -1.4, pz), (0, -1.48, pz), 0.17, m["dark"], sides=32)
    f.rod("valve body", (0, -0.95, pz), (0, -1.2, pz), 0.15, m["red"], sides=32)
    f.cylinder("valve stem", (0, -1.075, pz), 0.025, 0.36, m["dark"], sides=12)
    f.cylinder("valve wheel", (0, -1.075, pz + 0.36), 0.16, 0.035, m["red"], inner=0.12, sides=40)
    for k in range(2):
        spoke = f.box(f"spoke {k}", -0.14, 0.14, -0.012, 0.012, 0, 0.03, m["red"])
        spoke.matrix_world = (Matrix.Translation(f.to_blender(0, -1.075, pz + 0.362))
                              @ Matrix.Rotation(math.pi / 4 + k * math.pi / 2, 4, "Z"))

    # The rake: a shaft down from the gearbox, two arms over the oil, each
    # with a scraper blade trailing in it.
    turning = [f.cylinder("rake shaft", (0, 0, RAKE_Z - 0.1), 0.045, TANK_TOP + 0.05 - RAKE_Z + 0.1, m["dark"],
                          sides=16)]
    for k in range(2):
        arm = f.box(f"arm {k}", 0.04, RAKE_R, -0.035, 0.035, RAKE_Z, RAKE_Z + 0.05, m["yellow"], bevel=0.008)
        blade = f.box(f"blade {k}", 0.12, RAKE_R - 0.02, 0.035, 0.06, OIL_Z - 0.03, RAKE_Z + 0.03, m["dark"])
        for part in (arm, blade):
            part.matrix_basis = Matrix.Rotation(k * math.pi, 4, "Z") @ part.matrix_basis
            turning.append(part)
    rake = f.pivot("rake", turning)
    glow = m["glow"].node_tree.nodes["Principled BSDF"].inputs["Emission Strength"]
    lamp = m["lamp"].node_tree.nodes["Principled BSDF"].inputs["Emission Strength"]
    centre = f.to_blender(TANK_X, TANK_Y, 0)

    def pose(frame):
        t = frame / FRAMES
        # Clockwise seen from above (Blender's z turns anticlockwise).
        rake.matrix_world = Matrix.Translation(centre) @ Matrix.Rotation(RAKE_START - RAKE_TURN * t, 4, "Z")
        glow.default_value = 1.2 + 0.15 * math.sin(2 * math.pi * t * 2)
        lamp.default_value = 1.2 + 0.4 * math.sin(2 * math.pi * t * 2)
    return pose


def main():
    out = f.args()[0]
    scene = f.new_scene(samples=SAMPLES, **LIGHT)
    pose = separator(materials())
    with tempfile.TemporaryDirectory() as frames:
        paths = []
        for frame in range(FRAMES):
            pose(frame)
            path = os.path.join(frames, f"{frame:03}.png")
            f.render(scene, path, *FRAME)
            paths.append(path)
        f.sheet(paths, f"{out}/entities/oil-separator.png", COLUMNS)
    pose(0)
    f.shadow(scene, f"{out}/entities/oil-separator-shadow.png", *FRAME)
    f.icon_of(scene, f"{out}/icons/oil-separator.png", ICON_HIDE)
    print(f"rendered oil-separator: {FRAMES} frames")


main()
