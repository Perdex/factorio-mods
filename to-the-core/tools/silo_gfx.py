"""Render the rocket silo's sections and the hole drill with the shared 3D
renderer (render3d.py).

Silo section (9x9, the same on every story but the bottom): a ring of
steel walls, panelled and bolted, with a lit strip and hazard edging round
the opening, about a 7x7 hole that shows the shaft's far wall going down
into the dark. The bottom story (floor 6) has the same walls round a steel
floor with a flame trench instead of the hole.

Hole drill (1x2): a small riveted body on tracks, like the tunnel bores, with
a miniature core drill rig over its front tile, the auger turning down into
the floor.

Outputs (64 px per tile, drawn at scale 0.5):
  silo-section.png, silo-section-bottom.png   704x704 (11x11 tiles, centred)
  silo-section-shadow.png                     704x704
  silo-section-icon.png                       64x64
  hole-drill-<dir>.png                        8 frames of 256x256 (4x4 tiles,
                                              centred on the 1x2 body)
  hole-drill-<dir>-shadow.png                 256x256
  hole-drill-icon.png                         64x64

Usage: python3 silo_gfx.py ../src/graphics/entities
(then move the two -icon.png files to ../src/graphics/icons as hole-drill.png
and silo-section.png)
"""
import math
import sys

from PIL import Image, ImageDraw

import render3d

out = sys.argv[1]
TILE = 64
FRAMES = 8

STEEL_DARK, STEEL, STEEL_LIGHT = (58, 64, 72), (96, 104, 114), (150, 158, 170)
GLOW = (110, 220, 255)
HAZARD_YELLOW, HAZARD_BLACK = (230, 180, 40), (34, 32, 30)
BRASS, BRASS_DARK = (206, 166, 72), (150, 116, 46)
COPPER, COPPER_DARK = (186, 112, 58), (140, 80, 40)
IRON, IRON_DARK, IRON_PLATE = (62, 60, 58), (46, 44, 42), (96, 94, 92)
TREAD_DARK, TREAD_LIGHT = (40, 40, 42), (72, 72, 76)

# --- silo section -----------------------------------------------------------

SECTION_FRAME = 11
OUTER = 4.45   # the walls' outer edge
INNER = 3.5    # the opening's half width
RIM = 0.55     # the walls' height
DEPTH = 4.0    # how far the shaft's far wall shows going down


def walls(scene):
    """The ring of steel walls: panels with seams and bolts on top, a raised
    lip with a lit strip round the opening, hazard stripes along its edge,
    and a squat block at each corner."""
    sides = ((-OUTER, OUTER, -OUTER, -INNER), (-OUTER, OUTER, INNER, OUTER),
             (-OUTER, -INNER, -INNER, INNER), (INNER, OUTER, -INNER, INNER))
    for u0, u1, v0, v1 in sides:
        scene.box(u0, u1, v0, v1, 0, RIM, STEEL_DARK)
    # Panels on top, a seam every tile.
    top = RIM + 0.002
    for k in range(-4, 5):
        t = k + 0.5 if k < 4 else None
        if t is None:
            continue
        for u0, u1, v0, v1 in ((t - 0.02, t + 0.02, -OUTER, -INNER), (t - 0.02, t + 0.02, INNER, OUTER),
                               (-OUTER, -INNER, t - 0.02, t + 0.02), (INNER, OUTER, t - 0.02, t + 0.02)):
            scene.box(u0, u1, v0, v1, RIM, top, (40, 44, 50))
    for u0, u1, v0, v1 in sides:
        scene.box(u0 + 0.08, u1 - 0.08, v0 + 0.08, v1 - 0.08, top, top + 0.02, STEEL)
    # Bolts along the outer edge.
    for k in range(17):
        t = -4.2 + k * 0.525
        for u, v in ((t, -4.3), (t, 4.3), (-4.3, t), (4.3, t)):
            scene.box(u - 0.035, u + 0.035, v - 0.035, v + 0.035, top + 0.02, top + 0.04, STEEL_LIGHT)
    # The lip round the opening: hazard stripes, and a lit strip inside them.
    lip = RIM + 0.08
    stripe = 0.35
    edge = INNER + 0.22
    count = int(2 * edge / stripe)
    for k in range(count):
        a, b = -edge + k * stripe, -edge + (k + 1) * stripe
        colour = HAZARD_YELLOW if k % 2 == 0 else HAZARD_BLACK
        for u0, u1, v0, v1 in ((a, b, -edge, -INNER), (a, b, INNER, edge), (-edge, -INNER, a, b), (INNER, edge, a, b)):
            scene.box(u0, u1, v0, v1, RIM, lip, colour)
    for u0, u1, v0, v1 in ((-INNER, INNER, -INNER - 0.06, -INNER), (-INNER, INNER, INNER, INNER + 0.06),
                           (-INNER - 0.06, -INNER, -INNER, INNER), (INNER, INNER + 0.06, -INNER, INNER)):
        scene.box(u0, u1, v0, v1, lip - 0.03, lip + 0.01, GLOW, glow=True)
    # Corner blocks with a lamp each.
    for cu, cv in ((-3.95, -3.95), (3.95, -3.95), (3.95, 3.95), (-3.95, 3.95)):
        scene.box(cu - 0.45, cu + 0.45, cv - 0.45, cv + 0.45, RIM, RIM + 0.35, STEEL)
        scene.box(cu - 0.4, cu + 0.4, cv - 0.4, cv + 0.4, RIM + 0.35, RIM + 0.38, STEEL_LIGHT)
        scene.cylinder(cu, cv, 0.12, RIM + 0.38, RIM + 0.5, GLOW, sides=12, glow=True)


def shaft_wall():
    """The far (north) wall of the shaft below the opening: steel ribs and
    panels, a lamp now and then, darkening with depth."""
    scene = render3d.Scene()
    bands = 10
    for b in range(bands):
        z0, z1 = -DEPTH * b / bands, -DEPTH * (b + 1) / bands
        shade = (1 - (b + 0.5) / bands) ** 1.6
        colour = tuple(c * shade for c in (STEEL if b % 2 else STEEL_DARK))
        scene.quad((-INNER, -INNER, z0), (INNER, -INNER, z0), (INNER, -INNER, z1), (-INNER, -INNER, z1), colour)
    for u in (-2.6, -0.9, 0.9, 2.6):
        scene.strut((u, -INNER + 0.06, 0), (u, -INNER + 0.06, -DEPTH), 0.06, (70, 76, 84))
    for b, z in enumerate((-0.6, -1.6, -2.6)):
        shade = 1 - b * 0.3
        for u in (-1.75, 0, 1.75):
            scene.box(u - 0.12, u + 0.12, -INNER + 0.02, -INNER + 0.1, z - 0.05, z + 0.05,
                      tuple(c * shade for c in GLOW), glow=True)
    return scene


def bottom_floor(scene):
    """The bottom story's floor: steel plates round a flame trench, its
    deflector scorched."""
    for i in range(7):
        for j in range(7):
            u0, v0 = -INNER + i, -INNER + j
            shade = 0.9 + 0.1 * ((i * 5 + j * 3) % 3) / 2
            scene.box(u0 + 0.02, u0 + 0.98, v0 + 0.02, v0 + 0.98, 0, 0.03, tuple(c * shade for c in STEEL))
    scene.box(-INNER, INNER, -0.9, 0.9, 0.0, 0.035, (30, 28, 26))
    for k in range(14):
        u = -INNER + 0.25 + k * 0.5
        scene.box(u - 0.04, u + 0.04, -0.9, 0.9, 0.035, 0.05, (70, 60, 52))
    scene.box(-INNER, INNER, -0.08, 0.08, 0.035, 0.2, (90, 70, 56))


def section(bottom):
    size = SECTION_FRAME * TILE
    middle = size / 2
    ring = render3d.Scene()
    walls(ring)
    if bottom:
        bottom_floor(ring)
        return render3d.render(ring, SECTION_FRAME, SECTION_FRAME, SECTION_FRAME / 2)
    # The opening on screen: the walls' top, raised up the screen.
    lift = RIM * render3d.RISE * TILE
    hole = Image.new("L", (size, size), 0)
    ImageDraw.Draw(hole).rectangle([middle - INNER * TILE, middle - INNER * TILE - lift, middle + INNER * TILE,
                                    middle + INNER * TILE - lift], fill=255)
    image = Image.new("RGBA", (size, size), (6, 6, 8, 255))
    image.putalpha(hole)
    inside = render3d.render(shaft_wall(), SECTION_FRAME, SECTION_FRAME, SECTION_FRAME / 2)
    clipped = Image.new("RGBA", inside.size, (0, 0, 0, 0))
    clipped.paste(inside, (0, 0), Image.composite(inside.split()[3], Image.new("L", inside.size, 0), hole))
    image.alpha_composite(clipped)
    image.alpha_composite(render3d.render(ring, SECTION_FRAME, SECTION_FRAME, SECTION_FRAME / 2))
    return image


# --- hole drill -------------------------------------------------------------

DRILL_FRAME = 4
FACINGS = {
    "north": ((0, -1), (1, 0)),
    "east": ((1, 0), (0, 1)),
    "south": ((0, 1), (-1, 0)),
    "west": ((-1, 0), (0, -1)),
}


def hole_drill(facing, frame):
    """u runs forward along the 1x2 body (-1 to 1), v across it. The back
    tile: riveted iron on tracks, a copper-wound motor, the fluid inlet at
    the back. The front tile: a little core drill rig, legs to a crown with
    a gearbox, the auger turning down through a hole in the deck."""
    scene = render3d.Scene(*facing)
    # Tracks along both sides.
    links = 9
    step = 1.9 / links
    for left, right in ((-0.47, -0.33), (0.33, 0.47)):
        for i in range(links):
            back = -0.95 + i * step
            scene.box(back, back + step, left, right, 0, 0.16, TREAD_LIGHT if i % 2 else TREAD_DARK)
    # The deck over both tiles, the front one round the auger.
    scene.box(-0.92, 0.92, -0.34, 0.34, 0.1, 0.24, IRON_PLATE)
    for u in (-0.9, -0.3, 0.3, 0.9):
        for v in (-0.28, 0.28):
            scene.box(u - 0.02, u + 0.02, v - 0.02, v + 0.02, 0.24, 0.25, BRASS)
    scene.ring(0.5, 0, 0.22, 0.13, 0.24, 0.27, BRASS_DARK, sides=20)
    scene.cylinder(0.5, 0, 0.13, 0.24, 0.245, (14, 12, 11), sides=20)
    # The back tile: the motor, valves, and the inlet at the back.
    for i in range(5):
        u = -0.75 + i * 0.1
        scene.lying_cylinder("u", (u, 0, 0.42), 0.17, 0.046, COPPER if i % 2 else COPPER_DARK, sides=16)
    for u in (-0.8, -0.3):
        scene.lying_cylinder("u", (u, 0, 0.42), 0.19, 0.02, BRASS, sides=16)
    for u in (-0.65, -0.45):
        scene.cylinder(u, 0.27, 0.03, 0.25, 0.28, BRASS_DARK, sides=8)
        scene.cylinder(u, 0.27, 0.02, 0.28, 0.36, (120, 230, 255), sides=8, glow=True)
    scene.lying_cylinder("u", (-0.97, 0, 0.3), 0.1, 0.06, COPPER, sides=12)
    scene.lying_cylinder("u", (-1.03, 0, 0.3), 0.12, 0.015, BRASS, sides=12)
    # The rig over the front tile: four legs to a crown.
    deck, crown = 0.25, 1.2
    feet = [(0.12, -0.3), (0.88, -0.3), (0.88, 0.3), (0.12, 0.3)]
    heads = [(0.36, -0.12), (0.64, -0.12), (0.64, 0.12), (0.36, 0.12)]
    for (fu, fv), (hu, hv) in zip(feet, heads):
        scene.strut((fu, fv, deck), (hu, hv, crown), 0.025, IRON)
    corners = [(fu + (hu - fu) * 0.5, fv + (hv - fv) * 0.5, deck + (crown - deck) * 0.5)
               for (fu, fv), (hu, hv) in zip(feet, heads)]
    for i in range(4):
        scene.strut(corners[i], corners[(i + 1) % 4], 0.015, IRON_DARK)
    scene.box(0.3, 0.7, -0.17, 0.17, crown, crown + 0.05, IRON_PLATE)
    scene.box(0.38, 0.62, -0.11, 0.11, crown + 0.05, crown + 0.24, COPPER)
    scene.box(0.37, 0.63, -0.12, 0.12, crown + 0.24, crown + 0.26, BRASS_DARK)
    turn = 2 * math.pi * frame / (FRAMES * 4)
    scene.lying_cylinder("v", (0.46, 0.12, crown + 0.15), 0.07, 0.015, BRASS, sides=12, turn=turn,
                         cap=lambda i: BRASS_DARK if i % 3 == 0 else BRASS)
    # A copper pipe from the motor up to the gearbox.
    scene.strut((-0.4, 0.1, 0.55), (0.3, 0.1, crown + 0.14), 0.02, COPPER)
    # The auger: two flights round the shaft, turning.
    scene.cylinder(0.5, 0, 0.035, deck, crown, IRON_DARK, sides=10)
    phase = math.pi * frame / FRAMES
    steps = 28
    for flight in (0, math.pi):
        for k in range(steps):
            a = phase + flight + k * 0.42
            z = deck + 0.04 + k * 0.03
            scene.beam(0.5, 0, a, 0.035, 0.16, 0.025, z, z + 0.012, (128, 128, 134) if k % 4 < 2 else (110, 110, 116))
    return scene


def main():
    for bottom, name in ((False, "silo-section"), (True, "silo-section-bottom")):
        section(bottom).save(f"{out}/{name}.png", optimize=True)
    ring = render3d.Scene()
    walls(ring)
    render3d.shadow(ring, SECTION_FRAME, SECTION_FRAME, SECTION_FRAME / 2).save(f"{out}/silo-section-shadow.png",
                                                                               optimize=True)
    render3d.icon(section(False)).save(f"{out}/silo-section-icon.png", optimize=True)
    for name, facing in FACINGS.items():
        frames = [render3d.render(hole_drill(facing, f), DRILL_FRAME, DRILL_FRAME, DRILL_FRAME / 2)
                  for f in range(FRAMES)]
        w, h = frames[0].size
        sheet = Image.new("RGBA", (w * FRAMES, h), (0, 0, 0, 0))
        for i, f in enumerate(frames):
            sheet.paste(f, (w * i, 0))
        sheet.save(f"{out}/hole-drill-{name}.png", optimize=True)
        render3d.shadow(hole_drill(facing, 0), DRILL_FRAME, DRILL_FRAME, DRILL_FRAME / 2).save(
            f"{out}/hole-drill-{name}-shadow.png", optimize=True)
        if name == "east":
            render3d.icon(frames[0]).save(f"{out}/hole-drill-icon.png", optimize=True)


if __name__ == "__main__":
    main()
