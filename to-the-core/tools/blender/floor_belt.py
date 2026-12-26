"""The floor belts' bottom ends (prototypes/transfer.lua): two steel tubes,
one over each lane, rising from a boot on the far half of the tile to the
ceiling (fading out on the way up). A ring on each tube shows the belt's
tier (a separate mask layer, tinted in the prototype).

  up    (inlet)   each lane runs into an open trough where the bottom of a
                  screw shows: it lifts the items up the tube. The items ride
                  in on the open half and go under the screw.
  down  (outlet)  the items drop out of a slot in the boot, under a hood,
                  onto the belt in front.

The structure's four frames are the base game's underground belts': the
tubes on the side the end faces (north, east, south, west).

Outputs into <graphics>/entities (64 px a tile, scale 0.5), for <way> in
up, down:
  floor-belt-<way>-bottom.png         4 frames of FRAME tiles, N E S W
  floor-belt-<way>-bottom-band.png    the tier rings alone, white, to tint
  floor-belt-<way>-bottom-shadow.png  4 frames of SHADOW_FRAME tiles

Run: python3 tools/blender_render.py floor_belt src/graphics
"""
import math
import os
import tempfile

import bpy
from mathutils import Matrix

import factorio as f

# The sprite: 3 tiles wide, tall for the tubes; the prototype's shift is
# {0, FRAME[1] / 2 - FRAME[2]}. The shadow's frame reaches east, where it
# falls: shift {SHADOW_X, SHADOW_FRAME[1] / 2 - SHADOW_FRAME[2]}.
FRAME = (3, 4.5, 3.0)
SHADOW_FRAME, SHADOW_X = (6, 3, 1.5), 1.5
SAMPLES = 64
LIGHT = dict(f.BASE_LIGHT, sun_strength=4.5)

STEEL, DARK, BOOT = (150, 154, 160), (58, 60, 64), (86, 90, 98)
SCREW = (168, 170, 174)
GRIME = (52, 46, 40)

TUBE_R, TUBE_X, TUBE_Y = 0.19, 0.19, -0.25    # a tube a lane, side by side
BOOT_TOP = 0.36
TOP, FADE_FROM = 3.0, 2.6                     # the tubes fade out up there
LANE_X = 0.22                                 # the belt's lanes
TROUGH_Y0, TROUGH_Y1 = -0.04, 0.3             # the up end's troughs, along y
SCREW_Z, SCREW_R, PITCH = 0.15, 0.115, 0.1


def materials():
    tube = f.material("tube", STEEL, metallic=0.25, roughness=0.5, grain=0.06, grain_scale=30,
                      tint=GRIME, tint_amount=0.08, tint_scale=20)
    fade_out(tube)
    return {
        "tube": tube,
        "dark": f.material("dark", DARK, metallic=0.5, roughness=0.5, grain=0.1, grain_scale=30),
        "boot": f.material("boot", BOOT, metallic=0.4, roughness=0.45, grain=0.12, grain_scale=24,
                           tint=GRIME, tint_amount=0.3, tint_scale=10),
        "screw": f.material("screw", SCREW, metallic=0.8, roughness=0.25),
        "slot": f.material("slot", (14, 13, 12), roughness=0.9),
        "band": f.material("band", (255, 255, 255), roughness=0.5),
    }


def fade_out(mat):
    """See-through above FADE_FROM, gone by TOP: the tube disappears up into
    the dark toward the ceiling."""
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    where = nodes.new("ShaderNodeNewGeometry")
    split = nodes.new("ShaderNodeSeparateXYZ")
    links.new(where.outputs["Position"], split.inputs[0])
    alpha = nodes.new("ShaderNodeMapRange")
    alpha.inputs["From Min"].default_value = FADE_FROM
    alpha.inputs["From Max"].default_value = TOP
    alpha.inputs["To Min"].default_value = 1.0
    alpha.inputs["To Max"].default_value = 0.0
    links.new(split.outputs["Z"], alpha.inputs["Value"])
    links.new(alpha.outputs["Result"], nodes["Principled BSDF"].inputs["Alpha"])


def tubes(m):
    """The boot and the two tubes, with their flanges and tier rings."""
    parts = [f.box("boot", -0.44, 0.44, -0.5, -0.02, 0, BOOT_TOP, m["boot"], bevel=0.03)]
    parts.append(f.box("boot cap", -0.46, 0.46, -0.52, 0.0, BOOT_TOP - 0.04, BOOT_TOP, m["dark"], bevel=0.01))
    for side in (-1, 1):
        x = side * TUBE_X
        parts.append(f.cylinder(f"tube {side}", (x, TUBE_Y, BOOT_TOP), TUBE_R, TOP - BOOT_TOP, m["tube"], sides=40))
        parts.append(f.cylinder(f"flange {side}", (x, TUBE_Y, BOOT_TOP), TUBE_R + 0.03, 0.05, m["dark"], sides=40))
        for z in (1.15, 1.85):
            parts.append(f.cylinder(f"joint {side} {z}", (x, TUBE_Y, z), TUBE_R + 0.015, 0.035, m["dark"],
                                    sides=40))
        parts.append(f.cylinder(f"band {side}", (x, TUBE_Y, 0.55), TUBE_R + 0.012, 0.14, m["band"], sides=40))
    return parts


def screw(name, x, m):
    """A screw lying along y in its trough: a shaft and a helical flight,
    made of short blades."""
    parts = [f.rod(name + " shaft", (x, TROUGH_Y1 + 0.02, SCREW_Z), (x, TROUGH_Y0 - 0.2, SCREW_Z), 0.022,
                   m["dark"], sides=12)]
    length = TROUGH_Y1 - TROUGH_Y0 + 0.2
    steps = int(length / PITCH * 24)
    for i in range(steps):
        a = 2 * math.pi * i / 24
        y = TROUGH_Y1 - i * PITCH / 24
        blade = f.box(f"{name} blade {i}", -0.007, 0.007, -0.016, 0.016, 0.022, SCREW_R, m["screw"])
        # Round the shaft (y), leaning with the pitch.
        blade.matrix_basis = (Matrix.Translation(f.to_blender(x, y, SCREW_Z)) @ Matrix.Rotation(a, 4, "Y")
                              @ Matrix.Rotation(0.35, 4, "Z") @ blade.matrix_basis)
        parts.append(blade)
    return parts


def inlet(m):
    """The up end: a trough a lane in front of the boot, open on top, the
    bottom of the screw in it."""
    parts = tubes(m)
    for side in (-1, 1):
        x = side * LANE_X
        w = 0.17
        parts.append(f.box(f"trough floor {side}", x - w, x + w, TROUGH_Y0, TROUGH_Y1, 0.0, 0.03, m["dark"]))
        for wall in (-1, 1):
            wx = x + wall * w
            parts.append(f.box(f"trough wall {side} {wall}", wx - 0.02, wx + 0.02, TROUGH_Y0, TROUGH_Y1, 0.0, 0.27,
                               m["boot"], bevel=0.008))
        parts.append(f.box(f"trough lip {side}", x - w - 0.02, x + w + 0.02, TROUGH_Y1 - 0.02, TROUGH_Y1 + 0.01,
                           0.0, 0.07, m["dark"]))
        parts += screw(f"screw {side}", x, m)
    return parts


def outlet(m):
    """The down end: a dark slot in the boot's face the items drop out of,
    under a hood."""
    parts = tubes(m)
    parts.append(f.box("slot", -0.4, 0.4, -0.03, -0.01, 0.03, 0.22, m["slot"]))
    parts.append(f.box("hood", -0.46, 0.46, -0.04, 0.16, 0.22, 0.27, m["dark"], bevel=0.01))
    for side in (-1, 1):
        parts.append(f.box(f"hood cheek {side}", side * 0.46 - 0.02, side * 0.46 + 0.02, -0.04, 0.16, 0.06, 0.27,
                           m["dark"]))
    return parts


def render(way, build, out):
    scene = f.new_scene(samples=SAMPLES, **LIGHT)
    m = materials()
    turn = f.pivot("turn", build(m))
    holdout = f.holdout_material()
    passes = {"": [], "-band": [], "-shadow": []}
    with tempfile.TemporaryDirectory() as frames:
        for k, facing in enumerate(("north", "east", "south", "west")):
            # North's model turned clockwise (seen from above) a quarter a step.
            turn.matrix_world = Matrix.Rotation(-k * math.pi / 2, 4, "Z")
            sprite = os.path.join(frames, f"{facing}.png")
            f.render(scene, sprite, *FRAME)
            passes[""].append(sprite)
            shadow = os.path.join(frames, f"{facing}-shadow.png")
            f.shadow(scene, shadow, *SHADOW_FRAME, x=SHADOW_X)
            passes["-shadow"].append(shadow)
            # The rings alone: everything else cut out where it hides them.
            kept = {}
            for ob in f.models(scene):
                if ob.material_slots and ob.material_slots[0].material is not m["band"]:
                    kept[ob] = ob.material_slots[0].material
                    ob.material_slots[0].material = holdout
            band = os.path.join(frames, f"{facing}-band.png")
            f.render(scene, band, *FRAME)
            passes["-band"].append(band)
            for ob, mat in kept.items():
                ob.material_slots[0].material = mat
        for suffix, paths in passes.items():
            f.sheet(paths, f"{out}/entities/floor-belt-{way}-bottom{suffix}.png", 4)
    print(f"rendered the floor belt's {way} bottom end")


def main():
    out = f.args()[0]
    render("up", inlet, out)
    render("down", outlet, out)


main()
