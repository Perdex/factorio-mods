"""Render the tunnel bores with the shared 3D renderer (render3d.py), so they
stand in the game's perspective, in brass, copper, iron and timber: the
burner bore (Mk1: a steam-driven timber sledge with a brick firebox), the
electric bore (Mk2: riveted iron on tracks, a copper-wound motor, a
coolant inlet and a belt port), 2x2, and the large bore (Mk3: cooled, with a copper coolant tank and
inlet), 3x3.
4 directions, 8-frame cutter animation: the cutter drums at the front turn.

Each frame is the body plus a tile on every side (64 px per tile, drawn at
scale 0.5), centred on the bore, so the cutters can reach past the body into
the wall in front and the rock can rise up the screen. Output:
<tier>-bore-<dir>.png (8 frames in a row), <tier>-bore-<dir>-shadow.png and
<tier>-bore-icon.png into the given directory. The electric and large
bores' icons show their loaders behind them (loader_gfx.py).

Usage: python3 bore_gfx.py <output-dir>
"""
import math
import random
import sys

from PIL import Image

import loader_gfx
import render3d

out = sys.argv[1]
FRAMES = 8
# (forward, right) on the ground for each direction, as in blender/factorio.py's facing().
FACINGS = {
    "north": ((0, -1), (1, 0)),
    "east": ((1, 0), (0, 1)),
    "south": ((0, 1), (-1, 0)),
    "west": ((-1, 0), (0, -1)),
}

TREAD_DARK, TREAD_LIGHT = (40, 40, 42), (72, 72, 76)
TEETH = (210, 210, 214)


def axial(axis, centre, along, radius, angle):
    """A point on a cylinder lying along `axis` ("u" or "v"): `along` from
    `centre` on the axis, at `radius` and `angle` round it (0 is across,
    pi/2 is up)."""
    cu, cv, cz = centre
    across, up = radius * math.cos(angle), radius * math.sin(angle)
    if axis == "u":
        return (cu + along, cv + across, cz + up)
    return (cu + across, cv + along, cz + up)


def lying_cylinder(scene, axis, centre, radius, half_length, colour, sides=24, turn=0.0, cap=None):
    """A cylinder on its side; `cap(i)` colours the end caps' wedges."""
    for i in range(sides):
        a0 = turn + 2 * math.pi * i / sides
        a1 = turn + 2 * math.pi * (i + 1) / sides
        scene.quad(axial(axis, centre, -half_length, radius, a0), axial(axis, centre, half_length, radius, a0),
                   axial(axis, centre, half_length, radius, a1), axial(axis, centre, -half_length, radius, a1), colour)
        face = cap(i) if cap else colour
        for end in (-half_length, half_length):
            middle = axial(axis, centre, end, 0, 0)
            edge0, edge1 = axial(axis, centre, end, radius, a0), axial(axis, centre, end, radius, a1)
            scene.quad(middle, edge0, edge1, edge1, face)


def cutter(scene, centre, radius, half_length, frame, teeth=12):
    """A cutter drum lying across the bore's front, its teeth turning with
    the frame."""
    turn = 2 * math.pi * frame / (FRAMES * teeth)
    lying_cylinder(scene, "v", centre, radius, half_length, (150, 118, 58), sides=teeth * 2, turn=turn,
                   cap=lambda i: (120, 94, 46) if i % 4 < 2 else (170, 136, 70))
    # Teeth: a ridge across the drum at each tooth.
    for k in range(teeth):
        a = turn + 2 * math.pi * k / teeth
        width = 0.12
        base0, base1 = a - width, a + width
        tip = radius + 0.09
        for along0, along1 in ((-half_length, half_length),):
            p = [axial("v", centre, along0, radius - 0.01, base0), axial("v", centre, along1, radius - 0.01, base0),
                 axial("v", centre, along1, tip, a), axial("v", centre, along0, tip, a)]
            q = [axial("v", centre, along0, tip, a), axial("v", centre, along1, tip, a),
                 axial("v", centre, along1, radius - 0.01, base1), axial("v", centre, along0, radius - 0.01, base1)]
            scene.quad(*p, TEETH)
            scene.quad(*q, TEETH)
    # The hub, a brass cap on each end.
    lying_cylinder(scene, "v", centre, 0.1, half_length + 0.03, (206, 166, 72), sides=12)


def tracks(scene, length, inner, outer, links=9):
    step = length / links
    for left, right in ((-outer, -inner), (inner, outer)):
        for i in range(links):
            back = -length / 2 + i * step
            scene.box(back, back + step, left, right, 0, 0.2, TREAD_LIGHT if i % 2 else TREAD_DARK)


def plank_deck(scene, back, front, left, right, z0, z1, planks, wood):
    """Planks running along the bore, all of one wood, with dark seams between
    them and darker grain streaks and the odd knot on top. Seeded, so every
    frame and direction gets the same wood."""
    rng = random.Random(7)
    seam = 0.012
    width = (right - left) / planks
    # The seams: a darker bed just under the planks' tops.
    scene.box(back, front, left, right, z0, z1 - 0.01, (70, 46, 24))
    for i in range(planks):
        v0, v1 = left + i * width + seam / 2, left + (i + 1) * width - seam / 2
        shade = rng.uniform(-6, 6)
        base = tuple(max(0, min(255, c + shade)) for c in wood)
        scene.box(back, front, v0, v1, z0 + 0.02, z1, base)
        # Grain: thin streaks along the plank, lying on its top.
        top = z1 + 0.002
        for _ in range(7):
            v = rng.uniform(v0 + 0.01, v1 - 0.02)
            w = rng.uniform(0.005, 0.014)
            start = rng.uniform(back, front - 0.3)
            end = min(front, start + rng.uniform(0.3, 1.2))
            dark = rng.uniform(0.78, 0.9)
            scene.box(start, end, v, v + w, top - 0.001, top, tuple(c * dark for c in base))
        # A knot or two.
        for _ in range(rng.randint(0, 2)):
            u = rng.uniform(back + 0.1, front - 0.1)
            v = rng.uniform(v0 + 0.03, v1 - 0.05)
            scene.box(u, u + 0.05, v, v + 0.035, top, top + 0.001, tuple(c * 0.6 for c in base))


COPPER, COPPER_DARK = (186, 112, 58), (140, 80, 40)
BRASS, BRASS_DARK = (206, 166, 72), (150, 116, 46)
IRON = (62, 60, 58)
IRON_PLATE = (96, 94, 92)


def burner_bore(facing, frame):
    """Mk1, steam-driven: a timber sledge held by riveted iron straps, a
    clay-brick firebox under a copper boiler with brass bands, a steam dome
    and pressure gauge, a flywheel at its side, copper pipes to the cutter on
    its wooden frame, and a banded chimney."""
    scene = render3d.Scene(*facing)
    wood, wood_dark = (150, 104, 58), (110, 74, 40)
    # Runners and the plank deck, planks running along the sledge.
    for left, right in ((-0.92, -0.72), (0.72, 0.92)):
        scene.block(-0.92, 0.8, left, right, 0, 0.16, 0.16, (92, 62, 34))
    plank_deck(scene, -0.88, 0.78, -0.8, 0.8, 0.16, 0.26, 8, wood)
    # Iron straps across the deck, riveted in brass.
    for u in (-0.78, 0.66):
        scene.box(u, u + 0.06, -0.8, 0.8, 0.262, 0.266, IRON)
        for v in (-0.7, -0.35, 0.0, 0.35, 0.7):
            scene.box(u + 0.015, u + 0.045, v - 0.015, v + 0.015, 0.266, 0.27, BRASS)
    # Firebox of fired clay bricks in iron bands, its door glowing at the back.
    brick = (160, 80, 54)
    scene.box(-0.62, 0.12, -0.42, 0.42, 0.26, 0.66, brick)
    for z in (0.34, 0.58):
        scene.box(-0.63, 0.13, -0.43, 0.43, z, z + 0.04, IRON)
    scene.box(-0.64, -0.6, -0.14, 0.14, 0.3, 0.48, (240, 130, 40), glow=True)
    # The copper boiler on top, brass-banded, with its steam dome and gauge.
    lying_cylinder(scene, "u", (-0.25, 0, 0.84), 0.2, 0.36, COPPER, sides=20)
    for u in (-0.55, -0.25, 0.05):
        lying_cylinder(scene, "u", (u, 0, 0.84), 0.215, 0.025, BRASS, sides=20)
    scene.cylinder(-0.38, 0, 0.09, 0.95, 1.1, COPPER, sides=14, top=BRASS)
    scene.cylinder(-0.38, 0, 0.05, 1.1, 1.16, BRASS, sides=10)
    scene.cylinder(-0.08, -0.12, 0.06, 0.98, 1.02, BRASS_DARK, sides=12, top=(236, 230, 206))
    # A flywheel at the side, its spokes catching the light.
    lying_cylinder(scene, "v", (-0.2, -0.5, 0.5), 0.2, 0.025, BRASS, sides=16,
                   turn=2 * math.pi * frame / (FRAMES * 4), cap=lambda i: BRASS_DARK if i % 4 == 0 else BRASS)
    # The chimney, copper with brass bands and a flared crown.
    scene.cylinder(-0.42, 0.52, 0.09, 0.26, 1.05, COPPER_DARK, sides=12)
    for z in (0.5, 0.8):
        scene.cylinder(-0.42, 0.52, 0.105, z, z + 0.04, BRASS, sides=12)
    scene.cylinder(-0.42, 0.52, 0.14, 1.05, 1.12, BRASS, sides=12, top=(30, 26, 24))
    # Copper steam pipes to the cutter, along its timber frame.
    scene.box(0.12, 0.84, -0.1, 0.1, 0.26, 0.5, wood_dark)
    scene.box(0.6, 0.78, -0.62, 0.62, 0.26, 0.4, wood)
    for v in (-0.17, 0.17):
        lying_cylinder(scene, "u", (0.32, v, 0.6), 0.04, 0.42, COPPER, sides=10)
        lying_cylinder(scene, "u", (0.6, v, 0.6), 0.055, 0.02, BRASS, sides=10)
    cutter(scene, (0.98, 0, 0.42), 0.4, 0.58, frame)
    return scene


def riveted_body(scene, back, front, left, right, z0, z1, colour, plates=3):
    """A body of iron plates: seams across its top, brass rivets along them
    and round the edge."""
    scene.box(back, front, left, right, z0, z1, colour)
    seam_colour = tuple(c * 0.7 for c in colour)
    top = z1 + 0.002
    step = (front - back) / plates
    for i in range(1, plates):
        u = back + i * step
        scene.box(u - 0.012, u + 0.012, left, right, z1, top, seam_colour)
    rivets = 7
    for i in range(plates + 1):
        u = min(max(back + i * step, back + 0.04), front - 0.04)
        for k in range(rivets):
            v = left + 0.06 + k * (right - left - 0.12) / (rivets - 1)
            scene.box(u - 0.014, u + 0.014, v - 0.014, v + 0.014, top, top + 0.003, BRASS)


def coil_motor(scene, centre, radius, half_length, turns=7):
    """An electric motor lying along the bore: copper windings between brass
    end caps."""
    cu, cv, cz = centre
    step = 2 * half_length / turns
    for i in range(turns):
        u = cu - half_length + (i + 0.5) * step
        lying_cylinder(scene, "u", (u, cv, cz), radius, step / 2 * 0.92, COPPER if i % 2 else COPPER_DARK, sides=18)
    for u in (cu - half_length - 0.03, cu + half_length + 0.03):
        lying_cylinder(scene, "u", (u, cv, cz), radius + 0.03, 0.03, BRASS, sides=18)


def valves(scene, spots, z):
    """Glowing glass valves in brass sockets."""
    for u, v in spots:
        scene.cylinder(u, v, 0.05, z, z + 0.04, BRASS_DARK, sides=10)
        scene.cylinder(u, v, 0.035, z + 0.04, z + 0.16, (120, 230, 255), sides=10, glow=True)


def port(scene, back, front, left, right, z0, z1, colour):
    """A belt port in a brass frame."""
    scene.box(back, front, left, right, z0, z1, BRASS_DARK)
    scene.box(back - 0.005, front, left + 0.04, right - 0.04, z0 + 0.04, z1 - 0.04, colour)


def electric_bore(facing, frame):
    """Mk2: riveted iron on tracks, an electric motor of copper windings with
    glowing valves and a gauge, at the back a copper coolant inlet on the left
    (used on hot floors) and a green belt port in a brass frame on the right,
    one cutter fed by copper pipes."""
    scene = render3d.Scene(*facing)
    tracks(scene, 1.9, 0.68, 0.95)
    riveted_body(scene, -0.88, 0.78, -0.68, 0.68, 0.14, 0.5, IRON_PLATE)
    scene.box(0.78, 0.82, -0.68, 0.68, 0.36, 0.46, BRASS)
    coil_motor(scene, (-0.25, 0, 0.72), 0.2, 0.34)
    valves(scene, ((-0.25, -0.42), (-0.05, -0.42), (-0.45, -0.42)), 0.5)
    scene.cylinder(0.25, 0.42, 0.07, 0.5, 0.56, BRASS_DARK, sides=12, top=(236, 230, 206))
    # Coolant inlet in the middle of the rear left tile, as on the large bore.
    lying_cylinder(scene, "u", (-0.9, -0.5, 0.32), 0.13, 0.12, COPPER, sides=12)
    lying_cylinder(scene, "u", (-1.0, -0.5, 0.32), 0.16, 0.02, BRASS, sides=12)
    port(scene, -0.96, -0.86, 0.12, 0.6, 0.16, 0.44, (70, 160, 90))
    # Cutter arm, with copper pipes along it.
    scene.box(0.6, 0.86, -0.14, 0.14, 0.3, 0.56, IRON)
    for v in (-0.2, 0.2):
        lying_cylinder(scene, "u", (0.45, v, 0.58), 0.035, 0.32, COPPER, sides=10)
    cutter(scene, (1.0, 0, 0.46), 0.44, 0.6, frame)
    return scene


def large_bore(facing, frame):
    """Mk3: 3x3 riveted iron on tracks, a copper coolant tank across its back
    half with a glowing sight glass, a big copper-wound motor at the front
    with valves and gauges, the coolant inlet between the brass-framed belt
    ports at the back, two cutters."""
    scene = render3d.Scene(*facing)
    tracks(scene, 2.9, 1.12, 1.45, links=13)
    riveted_body(scene, -1.38, 1.22, -1.12, 1.12, 0.14, 0.62, IRON_PLATE, plates=4)
    scene.box(1.22, 1.26, -1.12, 1.12, 0.44, 0.56, BRASS)
    # Coolant tank, copper with brass bands and a sight glass of coolant.
    lying_cylinder(scene, "v", (-0.45, 0, 0.98), 0.36, 0.92, COPPER, sides=24)
    for v in (-0.92, -0.3, 0.3, 0.92):
        lying_cylinder(scene, "v", (-0.45, v, 0.98), 0.38, 0.04, BRASS, sides=24)
    lying_cylinder(scene, "v", (-0.45, 0.62, 0.98), 0.37, 0.12, (110, 200, 235), sides=24)
    for u in (-0.8, -0.1):
        scene.box(u - 0.06, u + 0.06, -0.8, 0.8, 0.62, 0.7, IRON)
    # The motor, with its valves and gauges.
    coil_motor(scene, (0.55, 0, 0.86), 0.22, 0.42)
    valves(scene, ((0.3, -0.7), (0.55, -0.7), (0.8, -0.7)), 0.62)
    for v in (0.62, 0.86):
        scene.cylinder(0.55, v, 0.08, 0.62, 0.68, BRASS_DARK, sides=12, top=(236, 230, 206))
    # Back: supply port (left), coolant inlet (middle), output port (right).
    port(scene, -1.46, -1.36, -1.0, -0.34, 0.16, 0.44, (60, 130, 190))
    port(scene, -1.46, -1.36, 0.34, 1.0, 0.16, 0.44, (70, 160, 90))
    lying_cylinder(scene, "u", (-1.4, 0, 0.32), 0.13, 0.12, COPPER, sides=12)
    lying_cylinder(scene, "u", (-1.5, 0, 0.32), 0.16, 0.02, BRASS, sides=12)
    # Two cutters, one in front of each outer tile.
    for v in (-0.69, 0.69):
        scene.box(1.0, 1.3, v - 0.14, v + 0.14, 0.32, 0.6, IRON)
        cutter(scene, (1.42, v, 0.5), 0.48, 0.42, frame)
    return scene


def with_loaders(east, width):
    """An east-facing frame with the loaders on the tiles behind it, as the
    game puts them: input at the rear left (north), output at the rear
    right (south)."""
    img = east.copy()
    for lane, toward_machine in ((0, True), (width - 1, False)):
        # The loader's tile sits in the middle of its two-tile frame.
        loader = loader_gfx.frame(1, toward_machine).resize((128, 128), Image.LANCZOS)
        img.alpha_composite(loader, (-32, 64 + lane * 64 - 32))
    return img


def fitted_icon(img):
    """A 64x64 icon of everything drawn, centred."""
    left, top, right, bottom = img.getbbox()
    side = max(right - left, bottom - top) + 4
    cx, cy = (left + right) // 2, (top + bottom) // 2
    square = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    square.alpha_composite(img.crop((cx - side // 2, cy - side // 2, cx - side // 2 + side, cy - side // 2 + side)))
    return square.resize((64, 64), Image.LANCZOS)


def main():
    for tier, model, size, loaders in (("mk1", burner_bore, 2, False), ("mk2", electric_bore, 2, True),
                                       ("mk3", large_bore, 3, True)):
        frame_tiles = size + 2
        for name, facing in FACINGS.items():
            frames = []
            for f in range(FRAMES):
                scene = model(facing, f)
                frames.append(render3d.render(scene, frame_tiles, frame_tiles, frame_tiles / 2))
                if f == 0:
                    render3d.shadow(scene, frame_tiles, frame_tiles, frame_tiles / 2).save(
                        f"{out}/{tier}-bore-{name}-shadow.png", optimize=True)
            w, h = frames[0].size
            sheet = Image.new("RGBA", (w * FRAMES, h), (0, 0, 0, 0))
            for i, f in enumerate(frames):
                sheet.paste(f, (w * i, 0))
            sheet.save(f"{out}/{tier}-bore-{name}.png", optimize=True)
            if name == "east":
                east = frames[0]
                icon = fitted_icon(with_loaders(east, size)) if loaders else fitted_icon(east)
                icon.save(f"{out}/{tier}-bore-icon.png", optimize=True)


if __name__ == "__main__":
    main()
