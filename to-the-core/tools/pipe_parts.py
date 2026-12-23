"""The base game's pipe, rebuilt in render3d.py, for art that has to sit
next to it: the floor pipe's bottom end, low pipes and their risers.

`PIPE` holds the shape and the look, fitted to the base game's
pipe-straight-horizontal.png and pipe-straight-vertical.png by
tools/pipe_match.py (rerun it to refit, and paste what it prints here).

The base art isn't drawn with one consistent camera: its pipes are as tall
lying east-west as they are wide lying north-south, and one lying
north-south reaches well above its tile. So a pipe here has a shape for
each way it can lie: its half width, its height over width (`squash`) and
how high its middle is (`axis`), fitted separately; the material is shared.
"""
import math

import render3d

# The shape, measured off the base pictures: a body 0.58 tiles wide either
# way, its flanges 0.77; lying east-west it's 0.6 tall on the screen, its
# middle at the tile's; lying north-south its north flange's top is 0.3
# above the tile and its south flange ends at the tile's edge. The look below
# it fitted by tools/pipe_match.py.
PIPE = {
    # Lying east-west (along x) and north-south (along y).
    "ew_radius": 0.29, "ew_squash": 0.41, "ew_axis": 0.03,
    "ns_radius": 0.29, "ns_squash": 0.52, "ns_axis": 0.23,
    "flange_grow": 0.095,  # how much wider the flange is than the pipe
    "flange_length": 0.08,
    "bolts": 10,
    "metal": (146, 140, 110),
    "rust": (122, 84, 48),
    "bolt": (70, 48, 24),
    "sun": (-0.3, -0.7, 0.6),
    "ambient": 0.3,
    "diffuse": 0.55,
    "shine": 0.55,
    "exponent": 20,
    "grain": 0.06,
}


def shape(look, way):
    """(half width, half height, axis height) of a pipe lying `way`, "ew" or
    "ns"."""
    radius = look[way + "_radius"]
    return radius, radius * look[way + "_squash"], look[way + "_axis"]


def materials(look=None):
    look = look or PIPE
    sun = look["sun"]
    metal = render3d.Material(look["metal"], look["ambient"], look["diffuse"], look["shine"], look["exponent"],
                              look["grain"], sun)
    rust = render3d.Material(look["rust"], look["ambient"], look["diffuse"], look["shine"] * 0.4,
                             look["exponent"], look["grain"] * 1.3, sun)
    bolt = render3d.Material(look["bolt"], look["ambient"] + 0.1, look["diffuse"], look["shine"],
                             look["exponent"], 0, sun)
    return metal, rust, bolt


def tube(scene, start, end, half_width, half_height, axis, material, sides=40):
    """An elliptic tube along u: its outside, shaded smoothly round."""
    def at(along, angle):
        return (along, half_width * math.cos(angle), axis + half_height * math.sin(angle))

    def normal(angle):
        return (0, half_height * math.cos(angle), half_width * math.sin(angle))

    for i in range(sides):
        a0 = 2 * math.pi * i / sides
        a1 = 2 * math.pi * (i + 1) / sides
        scene.quad(at(start, a0), at(end, a0), at(end, a1), at(start, a1), material,
                   normals=(normal(a0), normal(a0), normal(a1), normal(a1)))


def disc(scene, at, half_width, half_height, axis, material, pointing, inner=0.0, sides=40):
    """A flat ring (or disc, with no `inner`) across u at `at`, facing
    `pointing` (+1 or -1 along u). Lit as if facing up, as the base art's
    pipe ends are."""
    for i in range(sides):
        a0 = 2 * math.pi * i / sides
        a1 = 2 * math.pi * (i + 1) / sides
        c0, s0, c1, s1 = math.cos(a0), math.sin(a0), math.cos(a1), math.sin(a1)
        scene.quad((at, inner * half_width * c0, axis + inner * half_height * s0),
                   (at, half_width * c0, axis + half_height * s0),
                   (at, half_width * c1, axis + half_height * s1),
                   (at, inner * half_width * c1, axis + inner * half_height * s1), material,
                   normals=((0.3 * pointing, 0, 1),) * 4)


def body(scene, start, end, way, look=None, sides=40):
    """A pipe lying `way` along u from `start` to `end` (v across, z up),
    closed at its ends."""
    look = look or PIPE
    metal, _, _ = materials(look)
    width, height, axis = shape(look, way)
    tube(scene, start, end, width, height, axis, metal, sides)
    disc(scene, start, width, height, axis, metal, -1, sides=sides)
    disc(scene, end, width, height, axis, metal, 1, sides=sides)


def flange(scene, edge, way, look=None, outward=1, sides=40):
    """A flange at the pipe's end at u = `edge`, the end pointing `outward`
    (+1 or -1 along u): a rusty ring a little wider than the pipe, from the
    edge in, its bolt heads on its inner face."""
    look = look or PIPE
    _, rust, bolt = materials(look)
    width, height, axis = shape(look, way)
    grow = 1 + look["flange_grow"] / width
    length = look["flange_length"]
    inner_face = edge - length * outward
    tube(scene, min(edge, inner_face), max(edge, inner_face), width * grow, height * grow, axis, rust, sides)
    for face, pointing in ((inner_face, -outward), (edge, outward)):
        disc(scene, face, width * grow, height * grow, axis, rust, pointing, inner=1 / grow, sides=sides)
    middle = (1 + grow) / 2
    for i in range(look["bolts"]):
        a = 2 * math.pi * (i + 0.5) / look["bolts"]
        cv, cz = width * middle * math.cos(a), axis + height * middle * math.sin(a)
        out = inner_face - 0.02 * outward
        scene.box(min(inner_face, out), max(inner_face, out), cv - 0.016, cv + 0.016, cz - 0.012, cz + 0.012, bolt)


def straight(scene, way, look=None, flanges=(True, True)):
    """The base game's straight pipe across one tile, lying `way` ("ew" or
    "ns") along u: its body and, at each end asked for, a flange."""
    look = look or PIPE
    body(scene, -0.5, 0.5, way, look)
    if flanges[0]:
        flange(scene, -0.5, way, look, outward=-1)
    if flanges[1]:
        flange(scene, 0.5, way, look, outward=1)

