"""The air vent (prototypes/air_vent.lua), 2x2: a low, wide steel drum over
a hole in the ceiling, filling a concrete pad that stops PAD tiles short of
the footprint's edges (the collision box matches it). The air comes up the
drum and out of the gap under a low conical cowl, behind a cage of bars: the
way round is what keeps the surface's radiation out. A yellow-and-black
hazard band, flanges, bolts and gussets out to the base plate's corners.

Outputs into <graphics> (the mod's graphics directory), 64 px a tile:
  entities/air-vent.png         FRAME tiles (4x3), the footprint's middle
                                2 tiles down from the top (shift {0, -0.5})
  entities/air-vent-shadow.png  the same frame
  icons/air-vent.png            64 px

Run: python3 tools/blender_render.py air_vent src/graphics
"""
import math

import factorio as f

FRAME = (4, 3, 2)
ICON = (2.3, 1.4)
SAMPLES = 96
LIGHT = dict(f.BASE_LIGHT, sun_strength=3.5)

# Half the pad's side: 15% of a tile in from the 2x2 footprint's edge. Keep
# prototypes/air_vent.lua's collision box the same.
PAD = 0.85

CONCRETE, CONCRETE_EDGE = (134, 130, 120), (170, 166, 156)
STEEL, STEEL_EDGE = (120, 128, 132), (178, 184, 188)
DARK, DARK_EDGE = (44, 46, 50), (96, 98, 104)
YELLOW, BLACK = (222, 166, 22), (30, 30, 32)
GRIME, RUST, SOOT = (46, 40, 34), (110, 62, 34), (28, 26, 24)

DRUM_R, DRUM_TOP = 0.74, 0.42
GAP_TOP = 0.6                     # the caged gap between drum and cowl
COWL_R, COWL_TOP = 0.8, 0.76


def materials():
    return {
        "concrete": f.surface("concrete", CONCRETE, roughness=0.9, mottle=0.12, mottle_scale=3, grain=0.08,
                              bump=0.15, edge=CONCRETE_EDGE, edge_width=0.015, stain=GRIME, stain_amount=0.25,
                              dirt=SOOT, dirt_amount=0.5, dirt_distance=0.08),
        "steel": f.surface("steel", STEEL, metallic=0.6, roughness=0.45, mottle=0.08, grain=0.05, bump=0.08,
                           stain=RUST, stain_amount=0.2, edge=STEEL_EDGE, edge_width=0.008,
                           dirt=GRIME, dirt_amount=0.4, dirt_distance=0.06),
        "dark": f.surface("dark steel", DARK, metallic=0.5, roughness=0.5, mottle=0.08, grain=0.04,
                          edge=DARK_EDGE, edge_width=0.006, dirt=SOOT, dirt_amount=0.3, dirt_distance=0.04),
        "yellow": f.surface("hazard yellow", YELLOW, roughness=0.5, mottle=0.06, grain=0.04,
                            edge=(240, 214, 140), edge_width=0.005, dirt=GRIME, dirt_amount=0.3),
        "black": f.surface("hazard black", BLACK, roughness=0.5, mottle=0.04, grain=0.04),
        "cowl": f.surface("cowl", (104, 110, 114), metallic=0.4, roughness=0.6, mottle=0.1, grain=0.05,
                          bump=0.08, stain=RUST, stain_amount=0.25,
                          dirt=GRIME, dirt_amount=0.3),
        "hole": f.material("hole", (12, 12, 14), roughness=0.95),
    }


def disc(radius, z, sides=48):
    return [(radius * math.cos(2 * math.pi * k / sides), radius * math.sin(2 * math.pi * k / sides), z)
            for k in range(sides)]


def arc_band(name, a0, a1, radius, depth, z0, z1, mat, steps=4):
    """A curved strip on the stack, from angle a0 to a1 (radians), `depth`
    thick inward from `radius`."""
    outer = [(radius * math.cos(a0 + (a1 - a0) * k / steps), radius * math.sin(a0 + (a1 - a0) * k / steps))
             for k in range(steps + 1)]
    inner = [((radius - depth) * math.cos(a), (radius - depth) * math.sin(a))
             for a in (a1 - (a1 - a0) * k / steps for k in range(steps + 1))]
    loop = outer + inner
    return f.solid(name, [[(x, y, z0) for x, y in loop], [(x, y, z1) for x, y in loop]], mat)


def vent(m):
    # The pad, and a square base plate the drum is bolted down to.
    f.box("pad", -PAD, PAD, -PAD, PAD, 0, 0.1, m["concrete"], bevel=0.03)
    f.box("base plate", -0.82, 0.82, -0.82, 0.82, 0.1, 0.15, m["dark"], bevel=0.015)
    for x in (-0.74, 0.74):
        for y in (-0.74, 0.74):
            f.cylinder(f"bolt {x} {y}", (x, y, 0.15), 0.03, 0.025, m["steel"], sides=12)
    # The drum, flanged at its foot, with gussets out to the plate's corners.
    f.cylinder("foot flange", (0, 0, 0.15), DRUM_R + 0.05, 0.05, m["steel"], sides=64)
    f.cylinder("drum", (0, 0, 0.2), DRUM_R, DRUM_TOP - 0.2, m["steel"], sides=64)
    for k in range(4):
        a = math.pi / 4 + k * math.pi / 2
        c, s_ = math.cos(a), math.sin(a)
        f.solid(f"gusset {k}", [[(c * DRUM_R - s_ * 0.012, s_ * DRUM_R + c * 0.012, 0.15),
                                 (c * 1.1 - s_ * 0.012, s_ * 1.1 + c * 0.012, 0.15),
                                 (c * DRUM_R - s_ * 0.012, s_ * DRUM_R + c * 0.012, 0.36)],
                                [(c * DRUM_R + s_ * 0.012, s_ * DRUM_R - c * 0.012, 0.15),
                                 (c * 1.1 + s_ * 0.012, s_ * 1.1 - c * 0.012, 0.15),
                                 (c * DRUM_R + s_ * 0.012, s_ * DRUM_R - c * 0.012, 0.36)]], m["dark"])
    # The hazard band: yellow and black blocks round the drum.
    blocks = 32
    for k in range(blocks):
        a0, a1 = 2 * math.pi * k / blocks, 2 * math.pi * (k + 1) / blocks
        arc_band(f"hazard {k}", a0, a1, DRUM_R + 0.006, 0.02, 0.22, 0.3, m["yellow" if k % 2 else "black"])
    f.cylinder("top flange", (0, 0, DRUM_TOP - 0.04), DRUM_R + 0.03, 0.04, m["steel"], sides=64)
    f.ring_of("top bolt ", (0, 0), DRUM_R + 0.02, 28,
              lambda name, x, y: f.cylinder(name, (x, y, DRUM_TOP), 0.012, 0.015, m["dark"], sides=8))
    # The gap under the cowl: a dark throat behind a cage of bars.
    f.cylinder("throat", (0, 0, DRUM_TOP), DRUM_R - 0.04, GAP_TOP - DRUM_TOP, m["hole"], sides=64)
    f.ring_of("cage bar ", (0, 0), DRUM_R, 40,
              lambda name, x, y: f.cylinder(name, (x, y, DRUM_TOP), 0.012, GAP_TOP - DRUM_TOP, m["dark"],
                                            sides=8))
    # The cowl: a low cone, its rim turned down just past the drum.
    rim = GAP_TOP - 0.03
    f.solid("cowl rim", [disc(COWL_R, rim, 64), disc(COWL_R, GAP_TOP + 0.02, 64)], m["steel"])
    f.solid("cowl", [disc(COWL_R - 0.01, GAP_TOP + 0.02, 64), disc(0.05, COWL_TOP, 64)], m["cowl"])
    for k in range(16):
        a = 2 * math.pi * (k + 0.5) / 16
        f.rod(f"cowl rib {k}", (0.06 * math.cos(a), 0.06 * math.sin(a), COWL_TOP - 0.005),
              ((COWL_R - 0.01) * math.cos(a), (COWL_R - 0.01) * math.sin(a), GAP_TOP + 0.025), 0.012,
              m["steel"], sides=8)
    f.cylinder("finial", (0, 0, COWL_TOP - 0.01), 0.07, 0.04, m["steel"], sides=24)
    f.cylinder("cowl underside", (0, 0, rim - 0.005), COWL_R - 0.03, 0.01, m["hole"], sides=64)


def main():
    out = f.args()[0]
    scene = f.new_scene(samples=SAMPLES, **LIGHT)
    vent(materials())
    f.render(scene, f"{out}/entities/air-vent.png", *FRAME)
    f.shadow(scene, f"{out}/entities/air-vent-shadow.png", *FRAME)
    f.icon(scene, f"{out}/icons/air-vent.png", *ICON)
    print("rendered air-vent")


main()
