"""The pushers (Mobile Platforms, prototypes/pusher.lua), 1x1: a small tank on
treads, its wedge of a hull rising to a tall ram plate at the front, which
pushes. Two tiers:

  burner    rust-brown hull, a steel ram plate, a chimney and a firebox
  electric  blue hull, a ram plate in yellow and black, a finned motor and a
            lamp

Few parts, each big and one clear colour, on dark treads; the surfaces are
factorio.surface()'s.

Outputs into <graphics> (Mobile Platforms' graphics directory), 64 px a tile:
  entities/<tier>-pusher.png         4 frames of 2x2 tiles (128 px), facing
                                     north, east, south, west; the footprint
                                     in the middle
  entities/<tier>-pusher-shadow.png  the same layout
  icons/<tier>-pusher.png            64 px, facing east

Run: python3 tools/blender_render.py pusher ../mobile-platforms/src/graphics
"""
import math

from mathutils import Matrix

import factorio as f

FRAME = (2, 2, 1)
ICON = (1.12, 0.66)
SAMPLES = 96
LIGHT = dict(f.BASE_LIGHT, sun_strength=3.5)

TREAD, STEEL, DARK = (40, 40, 42), (150, 154, 160), (36, 38, 42)
RUST_BROWN, BLUE, YELLOW = (132, 78, 44), (40, 92, 168), (222, 166, 22)
FIRE = (255, 120, 40)
GRIME, RUST, SOOT = (46, 40, 34), (110, 62, 34), (28, 26, 24)

TIERS = {
    "burner": dict(hull=RUST_BROWN, edge=(176, 116, 76)),
    "electric": dict(hull=BLUE, edge=(110, 140, 180)),
}


def materials(tier):
    hull = TIERS[tier]
    return {
        "hull": f.surface("hull", hull["hull"], metallic=0.2, roughness=0.5, mottle=0.08, grain=0.05,
                          stain=RUST if tier == "burner" else GRIME,
                          stain_amount=0.2 if tier == "burner" else 0.08, stain_scale=5,
                          edge=hull["edge"], edge_width=0.008, dirt=GRIME, dirt_amount=0.45, dirt_distance=0.06),
        "tread": f.surface("tread", TREAD, roughness=0.8, mottle=0.1, grain=0.15, grain_scale=200, bump=0.3,
                           edge=(84, 82, 80), edge_width=0.006, dirt=SOOT, dirt_amount=0.3, dirt_distance=0.05),
        "steel": f.surface("steel", STEEL, metallic=0.7, roughness=0.4, mottle=0.08, grain=0.04,
                           edge=(196, 200, 206), edge_width=0.006, dirt=GRIME, dirt_amount=0.35,
                           dirt_distance=0.06),
        "dark": f.surface("dark", DARK, metallic=0.5, roughness=0.5, mottle=0.1, grain=0.05,
                          edge=(92, 94, 98), edge_width=0.006, dirt=SOOT, dirt_amount=0.3, dirt_distance=0.05),
        "yellow": f.surface("yellow", YELLOW, roughness=0.45, mottle=0.06, grain=0.04, edge=(240, 206, 120),
                            edge_width=0.006, dirt=GRIME, dirt_amount=0.35, dirt_distance=0.05),
        "black": f.surface("black", (24, 24, 24), roughness=0.5, mottle=0.05, grain=0.03),
        "soot": f.surface("soot", SOOT, roughness=0.9, mottle=0.1),
        "fire": f.material("fire", FIRE, roughness=0.5, emission=1.5),
        "lamp": f.material("lamp", (120, 230, 255), roughness=0.3, emission=1.5),
    }


def treads(m):
    """Two treads either side: a track belt with grousers across its top,
    and road wheels on its outer face."""
    for side in (-1, 1):
        y0, y1 = sorted((side * 0.27, side * 0.46))
        f.box(f"tread {side}", -0.46, 0.4, y0, y1, 0.02, 0.2, m["tread"], bevel=0.05)
        for k in range(8):
            x = -0.4 + k * 0.105
            f.box(f"grouser {side} {k}", x - 0.022, x + 0.022, y0 - 0.005, y1 + 0.005, 0.18, 0.215, m["dark"],
                  bevel=0.006)
        # Cylinders along y run north from their south end.
        south = 0.485 if side > 0 else -0.465
        for k, x in enumerate((-0.32, -0.11, 0.1, 0.3)):
            f.cylinder(f"wheel {side} {k}", (x, south, 0.11), 0.07, 0.02, m["dark"], axis="y", sides=24)
            f.cylinder(f"hub {side} {k}", (x, south + side * 0.006, 0.11), 0.03, 0.02, m["steel"], axis="y",
                       sides=16)


def hull(m, tier):
    """The wedge, low at the back and tall at the front, the ram plate on
    its nose, and the tier's own fittings."""
    w = 0.27
    f.solid("hull", [[(-0.42, -w, 0.12), (0.3, -w, 0.12), (0.3, w, 0.12), (-0.42, w, 0.12)],
                     [(-0.42, -w, 0.26), (0.3, -w, 0.54), (0.3, w, 0.54), (-0.42, w, 0.26)]], m["hull"])
    # A hatch on the slope: a dark ring and its lid.
    slope = math.atan2(0.54 - 0.26, 0.72)
    hatch = f.cylinder("hatch", (0, 0, 0), 0.11, 0.03, m["dark"], sides=32)
    lid = f.cylinder("hatch lid", (0, 0, 0.03), 0.085, 0.015, m["hull"], sides=32)
    for part in (hatch, lid):
        part.matrix_world = (Matrix.Translation(f.to_blender(-0.04, 0, 0.435)) @ Matrix.Rotation(-slope, 4, "Y")
                             @ part.matrix_world)
    # The ram plate: wider than the hull, standing proud of it.
    x0, x1, y, z0, z1 = 0.3, 0.42, 0.44, 0.04, 0.58
    if tier == "burner":
        f.box("ram", x0, x1, -y, y, z0, z1, m["steel"], bevel=0.015)
        for k in (-1, 1):
            f.box(f"ram rib {k}", x0 - 0.04, x0, k * 0.2 - 0.03, k * 0.2 + 0.03, 0.12, 0.54, m["dark"])
        # The chimney at the back, the firebox under it glowing.
        f.cylinder("chimney", (-0.3, 0.14, 0.2), 0.065, 0.5, m["dark"], sides=24)
        f.cylinder("chimney cap", (-0.3, 0.14, 0.7), 0.085, 0.04, m["soot"], sides=24)
        f.box("firebox", -0.47, -0.42, -0.18, 0.04, 0.12, 0.25, m["dark"], bevel=0.008)
        f.box("fire", -0.475, -0.465, -0.14, 0.0, 0.14, 0.22, m["fire"])
    else:
        # Yellow and black, in slices across.
        stripes = 9
        for k in range(stripes):
            ya, yb = -y + 2 * y * k / stripes, -y + 2 * y * (k + 1) / stripes
            f.box(f"ram {k}", x0, x1, ya, yb, z0, z1, m["yellow" if k % 2 == 0 else "black"])
        # The motor at the back, finned, and a lamp on it.
        f.box("motor", -0.46, -0.2, -0.2, 0.2, 0.14, 0.36, m["dark"], bevel=0.02)
        for k in range(4):
            yk = -0.15 + k * 0.1
            f.box(f"motor fin {k}", -0.47, -0.22, yk - 0.015, yk + 0.015, 0.36, 0.4, m["dark"], bevel=0.005)
        f.cylinder("lamp", (-0.3, -0.13, 0.4), 0.035, 0.05, m["lamp"], sides=16)


def main():
    out = f.args()[0]
    only = f.args()[1:]
    for tier in TIERS:
        if only and tier not in only:
            continue
        scene = f.new_scene(samples=SAMPLES, **LIGHT)
        m = materials(tier)
        treads(m)
        hull(m, tier)
        root = f.pivot("pusher", f.models(scene))
        f.four_ways(scene, root, f"{out}/entities/{tier}-pusher", *FRAME)
        f.icon(scene, f"{out}/icons/{tier}-pusher.png", *ICON)
        print(f"rendered {tier}-pusher")


main()
