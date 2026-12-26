"""The rotator (Mobile Platforms, prototypes/rotator.lua), 1x1, in the tunnel
bores' brass and copper: a dark iron base, a copper turntable on it with two
brass arrows round it, each pointing both ways (it turns either way), and a
glowing hub. It looks the same whichever way it's turned: one frame.

Few parts, each big and one clear colour; the surfaces are
factorio.surface()'s.

Outputs into <graphics> (Mobile Platforms' graphics directory), 64 px a tile:
  entities/rotator.png         2x2 tiles (128 px), the footprint in the middle
  entities/rotator-shadow.png  the same layout
  icons/rotator.png            64 px

Run: python3 tools/blender_render.py rotator ../mobile-platforms/src/graphics
"""
import math

import factorio as f

FRAME = (2, 2, 1)
ICON = (1.04, 0.56)
SAMPLES = 96
LIGHT = dict(f.BASE_LIGHT, sun_strength=3.5)

IRON, IRON_EDGE = (58, 60, 64), (104, 106, 110)
COPPER, COPPER_DARK, BRASS = (190, 110, 58), (120, 66, 36), (214, 172, 74)
GRIME, SOOT = (46, 40, 34), (28, 26, 24)

TABLE_R, TABLE_TOP = 0.42, 0.22
ARROW_R, ARROW_W = 0.29, 0.075     # the arrows' middle line, and how wide
ARROW_SPAN = math.radians(100)     # each arc, between its heads


def materials():
    return {
        "iron": f.surface("iron", IRON, metallic=0.5, roughness=0.55, mottle=0.1, mottle_scale=4, grain=0.05,
                          bump=0.1, edge=IRON_EDGE, edge_width=0.012, dirt=SOOT, dirt_amount=0.5,
                          dirt_distance=0.06),
        "copper": f.surface("copper", COPPER, metallic=0.85, roughness=0.35, mottle=0.1, mottle_scale=4,
                            grain=0.04, stain=(70, 110, 90), stain_amount=0.1, stain_scale=5,
                            edge=(232, 168, 120), edge_width=0.008, dirt=GRIME, dirt_amount=0.4,
                            dirt_distance=0.05),
        "copper dark": f.surface("copper dark", COPPER_DARK, metallic=0.8, roughness=0.45, mottle=0.1,
                                 grain=0.04, edge=(170, 104, 66), edge_width=0.008),
        "brass": f.surface("brass", BRASS, metallic=0.85, roughness=0.3, mottle=0.06, grain=0.03,
                           edge=(244, 222, 150), edge_width=0.006, dirt=GRIME, dirt_amount=0.3,
                           dirt_distance=0.04),
        "lamp": f.material("lamp", (120, 230, 255), roughness=0.3, emission=1.5),
    }


def arc_points(r, a0, a1, n):
    return [(r * math.cos(a0 + (a1 - a0) * i / n), r * math.sin(a0 + (a1 - a0) * i / n)) for i in range(n + 1)]


def arrow(name, middle, m):
    """A brass band round the turntable centred on angle `middle`, a head at
    each end."""
    z0, z1 = TABLE_TOP - 0.01, TABLE_TOP + 0.035
    a0, a1 = middle - ARROW_SPAN / 2, middle + ARROW_SPAN / 2
    outer = arc_points(ARROW_R + ARROW_W / 2, a0, a1, 24)
    inner = arc_points(ARROW_R - ARROW_W / 2, a1, a0, 24)
    outline = outer + inner
    f.solid(name, [[(x, y, z0) for x, y in outline], [(x, y, z1) for x, y in outline]], m["brass"])
    head = 1.9 * ARROW_W
    for end, sign in ((a0, -1), (a1, 1)):
        tip = end + sign * 0.34
        points = [((ARROW_R + head) * math.cos(end), (ARROW_R + head) * math.sin(end)),
                  (ARROW_R * math.cos(tip), ARROW_R * math.sin(tip)),
                  ((ARROW_R - head) * math.cos(end), (ARROW_R - head) * math.sin(end))]
        if sign < 0:
            points.reverse()
        f.solid(f"{name} head {sign}", [[(x, y, z0) for x, y in points], [(x, y, z1) for x, y in points]],
                m["brass"])


def rotator(m):
    f.box("base", -0.47, 0.47, -0.47, 0.47, 0, 0.1, m["iron"], bevel=0.025)
    for u in (-0.39, 0.39):
        for v in (-0.39, 0.39):
            f.cylinder(f"bolt {u} {v}", (u, v, 0.1), 0.04, 0.03, m["brass"], sides=16)
    f.cylinder("table rim", (0, 0, 0.1), TABLE_R, 0.08, m["copper dark"], sides=72)
    f.cylinder("table", (0, 0, 0.18), TABLE_R - 0.03, TABLE_TOP - 0.18, m["copper"], sides=72)
    # One arrow on the north half, one on the south.
    arrow("arrow n", math.pi / 2, m)
    arrow("arrow s", -math.pi / 2, m)
    f.cylinder("hub", (0, 0, TABLE_TOP), 0.11, 0.08, m["brass"], sides=40)
    f.cylinder("hub lamp", (0, 0, TABLE_TOP + 0.08), 0.055, 0.03, m["lamp"], sides=24)


def main():
    out = f.args()[0]
    scene = f.new_scene(samples=SAMPLES, **LIGHT)
    rotator(materials())
    f.render(scene, f"{out}/entities/rotator.png", *FRAME)
    f.shadow(scene, f"{out}/entities/rotator-shadow.png", *FRAME)
    f.icon(scene, f"{out}/icons/rotator.png", *ICON)
    print("rendered rotator")


main()
