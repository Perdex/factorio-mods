"""The laser ranger (Mobile Platforms, prototypes/laser_ranger.lua), 1x1: a
red rangefinder head on a post on a dark plinth, looking the way it's
turned, which is the way it measures: a lens barrel out in front, the laser
glowing red in the middle of the receiver's glass (the runtime's laser starts
there: Mobile Platforms' shared/laser_ranger.lua `lens`). The circuit wires go to two
terminals at its back, red and green (TERMINALS: the prototype's wire
connection points are worked out from them).

Few parts, each big and one clear colour; the surfaces are
factorio.surface()'s.

Outputs into <graphics> (Mobile Platforms' graphics directory), 64 px a tile:
  entities/laser-ranger.png         4 frames of 2x2 tiles (128 px), facing
                                    north, east, south, west; the footprint
                                    in the middle
  entities/laser-ranger-shadow.png  the same layout
  icons/laser-ranger.png            64 px, facing east

Run: python3 tools/blender_render.py laser_ranger ../mobile-platforms/src/graphics
"""
import factorio as f

FRAME = (2, 2, 1)
ICON = (0.92, 0.54)
SAMPLES = 96
LIGHT = dict(f.BASE_LIGHT, sun_strength=3.5)

PLINTH, PLINTH_EDGE = (58, 60, 64), (104, 106, 110)
RED, DARK, GLASS = (184, 48, 36), (36, 38, 42), (20, 30, 44)
LASER = (255, 40, 30)
GRIME, SOOT = (46, 40, 34), (28, 26, 24)

# Where the wires meet the terminals' tops, built facing east (x forward,
# y to the right, z up): keep prototypes/laser_ranger.lua's copy the same.
TERMINALS = {"red": (-0.3, -0.13, 0.3), "green": (-0.3, 0.13, 0.3)}
# The arrow on the head's top, pointing forward.
ARROW = [(0.02, 0), (-0.1, -0.1), (-0.1, -0.045), (-0.19, -0.045), (-0.19, 0.045), (-0.1, 0.045),
         (-0.1, 0.1)]


def materials():
    return {
        "plinth": f.surface("plinth", PLINTH, metallic=0.5, roughness=0.55, mottle=0.1, mottle_scale=4,
                            grain=0.05, bump=0.1, edge=PLINTH_EDGE, edge_width=0.012, dirt=SOOT,
                            dirt_amount=0.5, dirt_distance=0.06),
        "red": f.surface("red", RED, roughness=0.4, mottle=0.06, grain=0.04, edge=(226, 130, 116),
                         edge_width=0.008, dirt=GRIME, dirt_amount=0.35, dirt_distance=0.05),
        "dark": f.surface("dark", DARK, metallic=0.5, roughness=0.45, mottle=0.08, grain=0.04,
                          edge=(100, 102, 106), edge_width=0.006, dirt=SOOT, dirt_amount=0.3, dirt_distance=0.04),
        "glass": f.surface("glass", GLASS, metallic=0.0, roughness=0.05, specular=1.0, mottle=0, grain=0),
        "terminal red": f.surface("terminal red", (200, 40, 32), roughness=0.4, mottle=0, grain=0.03),
        "terminal green": f.surface("terminal green", (40, 170, 60), roughness=0.4, mottle=0, grain=0.03),
        "pale": f.surface("pale", (226, 222, 210), roughness=0.5, mottle=0.04, grain=0.03),
        "laser": f.material("laser", LASER, roughness=0.3, emission=3.0),
    }


def ranger(m):
    f.box("plinth", -0.38, 0.38, -0.38, 0.38, 0, 0.09, m["plinth"], bevel=0.02)
    f.cylinder("post", (-0.04, 0, 0.09), 0.1, 0.13, m["dark"], sides=32)
    f.cylinder("post collar", (-0.04, 0, 0.18), 0.13, 0.03, m["dark"], sides=32)
    # The head, and the lens barrel out in front: the laser glowing in the
    # middle of the receiver's glass. A pale arrow on top points the way.
    f.box("head", -0.24, 0.08, -0.17, 0.17, 0.21, 0.45, m["red"], bevel=0.035)
    f.cylinder("barrel", (0.06, 0, 0.33), 0.115, 0.22, m["dark"], axis="x", sides=48)
    f.cylinder("barrel hood", (0.24, 0, 0.33), 0.13, 0.06, m["dark"], axis="x", sides=48, inner=0.105)
    f.cylinder("receiver", (0.27, 0, 0.33), 0.105, 0.01, m["glass"], axis="x", sides=48)
    f.cylinder("emitter", (0.275, 0, 0.33), 0.035, 0.012, m["laser"], axis="x", sides=32)
    f.solid("arrow", [[(x, y, 0.449) for x, y in ARROW], [(x, y, 0.462) for x, y in ARROW]], m["pale"])
    # The wire terminals at the back.
    for colour, (x, y, z) in TERMINALS.items():
        f.cylinder(f"terminal post {colour}", (x, y, 0.09), 0.028, z - 0.04 - 0.09, m["dark"], sides=16)
        f.cylinder(f"terminal {colour}", (x, y, z - 0.04), 0.045, 0.04, m["terminal " + colour], sides=24)


def main():
    out = f.args()[0]
    scene = f.new_scene(samples=SAMPLES, **LIGHT)
    ranger(materials())
    root = f.pivot("laser ranger", f.models(scene))
    f.four_ways(scene, root, f"{out}/entities/laser-ranger", *FRAME)
    f.icon(scene, f"{out}/icons/laser-ranger.png", *ICON)
    print("rendered laser-ranger")


main()
