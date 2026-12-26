"""The floor belts' bottom ends (prototypes/transfer.lua): one wide tube,
oblong across both lanes (round at the sides), rising from a boot on the far
half of the tile toward the ceiling, lidded. The belt meets a slot in the
boot's face under a hood: going down the items drop out of it, going up
they go in.

Dressed as the base game's underground belts: the tube painted in the
belt's tier colour with grey chevrons (pointing up on an up end, down on a
down end), framed by rusty riveted rings. The paint is a separate mask layer,
white, tinted in the prototype.

Weathered: dirt and rust gather where the surfaces are hidden (the inner
corners: tube into its rings, boot into the floor, under the hood), with rust
blotches and streaks, and grime splashed up from the floor.

The structure's four frames are the base game's underground belts': the
tube on the side the end faces (north, east, south, west).

Outputs into <graphics>/entities (64 px a tile, scale 0.5), for <way> in
up, down:
  floor-belt-<way>-bottom.png         4 frames of FRAME tiles, N E S W
  floor-belt-<way>-bottom-band.png    the paint alone, white, to tint
  floor-belt-<way>-bottom-shadow.png  4 frames of SHADOW_FRAME tiles

Run: python3 tools/blender_render.py floor_belt src/graphics
"""
import math
import os
import tempfile

import bmesh
import bpy
from mathutils import Matrix

import factorio as f

# The sprite: 3 tiles wide, tall for the tube; the prototype's shift is
# {0, FRAME[1] / 2 - FRAME[2]}. The shadow's frame reaches east, where it
# falls: shift {SHADOW_X, SHADOW_FRAME[1] / 2 - SHADOW_FRAME[2]}.
FRAME = (3, 3.5, 2.0)
SHADOW_FRAME, SHADOW_X = (6, 3, 1.5), 1.5
SAMPLES = 128
LIGHT = dict(f.BASE_LIGHT, sun_strength=4.5)

# The base underground's: rusty brown steel frames, grey chevrons.
FRAME_STEEL, BOOT, DARK = (98, 90, 82), (86, 88, 92), (66, 64, 62)
PAINT, CHEVRON = (226, 226, 226), (84, 90, 96)
DIRT, RUST = (54, 46, 38), (112, 62, 34)

# The tube: oblong, HALF_W to each side, round ends of radius R, centred at
# TUBE_Y (north negative); BOOT_TOP to TOP, then its lid.
HALF_W, R, TUBE_Y = 0.38, 0.19, -0.25
BOOT_TOP, TOP = 0.36, 1.9
# The boot: its half width and its back.
BOOT_W, BOOT_BACK = 0.44, -0.5
# A low footplate under it, a little wider, running a little under the belt
# in front. Toward the camera (south in the picture: the east and west
# frames' sides, the south frame's back) it reaches REACH, a little below
# the belt's lower edge, hiding the half belt's cut-off end.
FOOT_W, FOOT_FRONT, FOOT_TOP, REACH = 0.5, 0.1, 0.05, 0.68
RINGS = ((BOOT_TOP, 0.07), (1.08, 0.06), (TOP - 0.07, 0.07))   # z, height
CHEVRON_FREQ, CHEVRON_SLOPE = 4.0, 0.9                         # a tile up; rise across


# --- materials ------------------------------------------------------------------

class Nodes:
    """Building shader nodes by value or socket."""

    def __init__(self, mat):
        self.nodes, self.links = mat.node_tree.nodes, mat.node_tree.links

    def node(self, kind, **values):
        n = self.nodes.new(kind)
        for key, value in values.items():
            if key == "op":
                n.operation = value
            else:
                n.inputs[key].default_value = value
        return n

    def maths(self, op, a, b=0.0, clamp=True):
        n = self.node("ShaderNodeMath", op=op)
        n.use_clamp = clamp
        for i, v in enumerate((a, b)):
            if isinstance(v, (int, float)):
                n.inputs[i].default_value = v
            else:
                self.links.new(v, n.inputs[i])
        return n.outputs[0]

    def remap(self, value, lo, hi, to_lo=0.0, to_hi=1.0):
        n = self.node("ShaderNodeMapRange", **{"From Min": lo, "From Max": hi, "To Min": to_lo, "To Max": to_hi})
        self.links.new(value, n.inputs["Value"])
        return n.outputs["Result"]

    def mix(self, factor, a, b):
        n = self.node("ShaderNodeMix")
        n.data_type = "RGBA"
        self.links.new(factor, n.inputs["Factor"])
        for socket, v in (("A", a), ("B", b)):
            if isinstance(v, tuple):
                n.inputs[socket].default_value = f.srgb(v)
            else:
                self.links.new(v, n.inputs[socket])
        return n.outputs["Result"]

    def position(self):
        coords = self.node("ShaderNodeTexCoord")
        split = self.node("ShaderNodeSeparateXYZ")
        self.links.new(coords.outputs["Object"], split.inputs[0])
        return coords.outputs["Object"], split


def weathered(name, colour, metallic, roughness, dirt=0.6, rust=0.35):
    """A surface with dirt and rust in its hidden corners (ambient
    occlusion), rust blotches and streaks running down, and grime near the
    floor. `dirt`, `rust`: how much of each."""
    mat = f.material(name, colour, metallic=metallic, roughness=roughness, grain=0.06, grain_scale=24)
    g = Nodes(mat)
    bsdf = g.nodes["Principled BSDF"]
    clean = bsdf.inputs["Base Color"].links[0].from_socket
    where, split = g.position()
    # Hidden corners: 1 where the surroundings close in.
    ao = g.node("ShaderNodeAmbientOcclusion", Distance=0.12)
    ao.samples = 16
    hidden = g.remap(ao.outputs["AO"], 0.95, 0.55)
    # Grime splashed up from the floor, ragged at its top.
    ragged = g.node("ShaderNodeTexNoise", Scale=9.0, Detail=6.0)
    g.links.new(where, ragged.inputs["Vector"])
    height = g.maths("ADD", split.outputs["Z"], g.remap(ragged.outputs["Fac"], 0, 1, -0.12, 0.12), clamp=False)
    low = g.remap(height, 0.5, 0.05)
    # Rust: blotches, and streaks running down (noise stretched along z).
    blotch = g.node("ShaderNodeTexNoise", Scale=7.0, Detail=8.0, Roughness=0.65)
    g.links.new(where, blotch.inputs["Vector"])
    stretch = g.node("ShaderNodeMapping")
    stretch.inputs["Scale"].default_value = (14.0, 14.0, 1.2)
    g.links.new(where, stretch.inputs["Vector"])
    streak = g.node("ShaderNodeTexNoise", Scale=3.0, Detail=4.0)
    g.links.new(stretch.outputs["Vector"], streak.inputs["Vector"])
    rusty = g.maths("MAXIMUM", g.remap(blotch.outputs["Fac"], 0.6, 0.7), g.remap(streak.outputs["Fac"], 0.6, 0.7))
    rusty = g.maths("MULTIPLY", g.maths("MAXIMUM", rusty, g.maths("MULTIPLY", hidden, 0.8)), rust)
    grimy = g.maths("MULTIPLY", g.maths("MAXIMUM", hidden, g.maths("MULTIPLY", low, 0.7)), dirt)
    # Rust under the dirt (dirt lies over everything); both dull the surface.
    g.links.new(g.mix(grimy, g.mix(rusty, clean, RUST), DIRT), bsdf.inputs["Base Color"])
    worn = g.maths("MAXIMUM", rusty, grimy)
    g.links.new(g.remap(worn, 0, 1, roughness, 0.9), bsdf.inputs["Roughness"])
    g.links.new(g.remap(worn, 0, 1, metallic, 0.0), bsdf.inputs["Metallic"])
    return mat


def painted(name, up, mask=False):
    """The tube's paint (white, tinted in the prototype) with grey chevrons
    pointing `up` or down, crossing it at |x|. For the `mask` pass the
    chevrons are cut out instead, leaving only the paint."""
    mat = weathered(name, PAINT, 0.0, 0.6, dirt=0.7, rust=0.5)
    g = Nodes(mat)
    bsdf = g.nodes["Principled BSDF"]
    _, split = g.position()
    across = g.maths("MULTIPLY", g.maths("ABSOLUTE", split.outputs["X"], clamp=False), CHEVRON_SLOPE, clamp=False)
    # Up: lines z = c - slope |x|, their peak in the middle (^); down: v.
    along = g.maths("ADD" if up else "SUBTRACT", split.outputs["Z"], across, clamp=False)
    phase = g.maths("FRACT", g.maths("MULTIPLY", along, CHEVRON_FREQ, clamp=False), clamp=False)
    stripe = g.maths("MULTIPLY", g.remap(phase, 0.0, 0.04), g.remap(phase, 0.48, 0.44))
    if mask:
        other = g.node("ShaderNodeHoldout")
    else:
        other = g.node("ShaderNodeBsdfPrincipled")
        other.inputs["Base Color"].default_value = f.srgb(CHEVRON)
        other.inputs["Metallic"].default_value = 0.3
        other.inputs["Roughness"].default_value = 0.55
    both = g.node("ShaderNodeMixShader")
    g.links.new(stripe, both.inputs["Fac"])
    g.links.new(bsdf.outputs[0], both.inputs[1])
    g.links.new(other.outputs[0], both.inputs[2])
    g.links.new(both.outputs[0], g.nodes["Material Output"].inputs["Surface"])
    return mat


def materials(up):
    return {
        "paint": painted("paint", up),
        "paint mask": painted("paint mask", up, mask=True),
        "frame": weathered("frame", FRAME_STEEL, 0.3, 0.6, dirt=0.5, rust=0.8),
        "lid": weathered("lid", DARK, 0.2, 0.7, dirt=0.6, rust=0.7),
        "boot": weathered("boot", BOOT, 0.4, 0.45, dirt=0.75, rust=0.6),
        "dark": weathered("dark", DARK, 0.5, 0.5, dirt=0.6, rust=0.6),
        "slot": f.material("slot", (14, 13, 12), roughness=0.9),
    }


# --- geometry -------------------------------------------------------------------

def outline(grow, steps=16):
    """The tube's cross-section, `grow` out from it, as game (x, y) round
    from the east: two half circles joined by straight sides."""
    r = R + grow
    c = HALF_W - R
    points = []
    for side, start in ((1, -math.pi / 2), (-1, math.pi / 2)):
        for i in range(steps + 1):
            a = start + math.pi * i / steps
            points.append((side * c + r * math.cos(a), TUBE_Y + r * math.sin(a)))
    return points


def oblong(name, z0, z1, grow, mat, caps=True):
    """The tube's shape from z0 to z1, `grow` out from it; without caps, a
    ring: its side, and rims at top and bottom back to the tube's surface."""
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    outer = outline(grow)
    n = len(outer)
    low = [bm.verts.new(f.to_blender(x, y, z0)) for x, y in outer]
    high = [bm.verts.new(f.to_blender(x, y, z1)) for x, y in outer]
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((low[i], low[j], high[j], high[i]))
    if caps:
        bm.faces.new(list(reversed(low)))
        bm.faces.new(high)
    else:
        inner = outline(0)
        in_low = [bm.verts.new(f.to_blender(x, y, z0)) for x, y in inner]
        in_high = [bm.verts.new(f.to_blender(x, y, z1)) for x, y in inner]
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((in_high[i], high[i], high[j], in_high[j]))
            bm.faces.new((in_low[j], low[j], low[i], in_low[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    ob = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(ob)
    ob.data.materials.append(mat)
    for poly in mesh.polygons:
        poly.use_smooth = True
    return ob


def rivets(name, z, grow, mat, spacing=0.1):
    """Round heads in a row round a ring at height z, standing on it."""
    points = outline(grow)
    # Every `spacing` along the outline.
    placed, run = [], spacing / 2
    for (x0, y0), (x1, y1) in zip(points, points[1:] + points[:1]):
        length = math.hypot(x1 - x0, y1 - y0)
        while run <= length:
            t = run / length
            placed.append((x0 + (x1 - x0) * t, y0 + (y1 - y0) * t))
            run += spacing
        run -= length
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    for x, y in placed:
        head = bmesh.ops.create_uvsphere(bm, u_segments=8, v_segments=6, radius=0.017)
        bmesh.ops.translate(bm, vec=f.to_blender(x, y, z), verts=head["verts"])
    bm.to_mesh(mesh)
    bm.free()
    ob = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(ob)
    ob.data.materials.append(mat)
    for poly in mesh.polygons:
        poly.use_smooth = True
    return ob


def footplates(m):
    """The footplate for each frame (N E S W), as the model is turned for
    it: reaching REACH on the side that faces the camera."""
    x0, x1, y0, y1 = -FOOT_W, FOOT_W, BOOT_BACK - 0.06, FOOT_FRONT
    sizes = [
        (x0, x1, y0, y1),
        (x0, REACH, y0, y1),          # east: the model's east side faces south
        (x0, x1, -REACH, y1),         # south: its back does
        (-REACH, x1, y0, y1),         # west: its west side does
    ]
    return [f.box(f"footplate {k}", *size, 0, FOOT_TOP, m["frame"], bevel=0.012) for k, size in enumerate(sizes)]


def model(m):
    parts = [
        # The boot's top a little under its cap's, never in one plane with
        # it (light and occlusion rays caught between the two come out black).
        f.box("boot", -BOOT_W, BOOT_W, BOOT_BACK, -0.02, 0, BOOT_TOP - 0.02, m["boot"], bevel=0.03),
        f.box("boot cap", -BOOT_W - 0.02, BOOT_W + 0.02, BOOT_BACK - 0.02, 0.0, BOOT_TOP - 0.04, BOOT_TOP, m["frame"],
              bevel=0.01),
        oblong("tube", BOOT_TOP, TOP, 0, m["paint"]),
        # The lid: a dark rusty plate over the top ring.
        oblong("lid", TOP, TOP + 0.03, 0.03, m["lid"]),
    ]
    for i, (z, height) in enumerate(RINGS):
        parts.append(oblong(f"ring {i}", z, z + height, 0.025, m["frame"], caps=False))
        parts.append(rivets(f"rivets {i}", z + height / 2, 0.03, m["frame"]))
    # The slot in the boot's face the items go through, under a hood.
    parts.append(f.box("slot", -0.4, 0.4, -0.03, -0.01, 0.03, 0.22, m["slot"]))
    edge = BOOT_W + 0.02
    parts.append(f.box("hood", -edge, edge, -0.04, 0.16, 0.22, 0.27, m["frame"], bevel=0.01))
    for side in (-1, 1):
        parts.append(f.box(f"hood cheek {side}", side * edge - 0.02, side * edge + 0.02, -0.04, 0.16, 0.06, 0.27,
                           m["frame"]))
    return parts


def render(way, out):
    scene = f.new_scene(samples=SAMPLES, **LIGHT)
    # The weathering's occlusion is noisy at these samples.
    scene.cycles.use_denoising = True
    m = materials(way == "up")
    plates = footplates(m)
    turn = f.pivot("turn", model(m) + plates)
    holdout = f.holdout_material()
    passes = {"": [], "-band": [], "-shadow": []}
    with tempfile.TemporaryDirectory() as frames:
        for k, facing in enumerate(("north", "east", "south", "west")):
            # North's model turned clockwise (seen from above) a quarter a step.
            turn.matrix_world = Matrix.Rotation(-k * math.pi / 2, 4, "Z")
            for i, plate in enumerate(plates):
                plate.hide_render = i != k
            sprite = os.path.join(frames, f"{facing}.png")
            f.render(scene, sprite, *FRAME)
            passes[""].append(sprite)
            shadow = os.path.join(frames, f"{facing}-shadow.png")
            f.shadow(scene, shadow, *SHADOW_FRAME, x=SHADOW_X)
            passes["-shadow"].append(shadow)
            # The paint alone: everything else (the chevrons too) cut out.
            kept = {}
            for ob in f.models(scene):
                if ob.material_slots:
                    kept[ob] = ob.material_slots[0].material
                    painted_part = kept[ob] is m["paint"]
                    ob.material_slots[0].material = m["paint mask"] if painted_part else holdout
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
    for way in ("up", "down"):
        render(way, out)


main()
