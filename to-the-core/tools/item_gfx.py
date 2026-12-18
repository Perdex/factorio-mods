"""Render item icons: drill heads (wooden, unfired and fired clay, iron-tipped
clay, steel, hardened, carbide), sand, clay, biomass, glass, gravel and dust (64x64).

Usage: python3 item_gfx.py <output-dir>
"""
import math
import random
import sys

from PIL import Image, ImageDraw, ImageFilter

out = sys.argv[1]
SS = 4
S = 64 * SS


def save(img, name):
    img.resize((64, 64), Image.LANCZOS).save(f"{out}/{name}.png", optimize=True)


def gear(d, cx, cy, r_out, r_in, teeth, fill, outline):
    pts = []
    for i in range(teeth * 2):
        a0 = math.pi * i / teeth
        r = r_out if i % 2 == 0 else r_in
        for da in (-0.12, 0.12):
            a = a0 + da
            pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    d.polygon(pts, fill=fill, outline=outline, width=SS * 2)


def wooden_drill_head():
    rng = random.Random(3)
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    c = S / 2
    gear(d, c, c, S * 0.46, S * 0.36, 10, (150, 104, 58, 255), (70, 44, 22, 255))
    # wood grain rings
    for k, r in enumerate((0.31, 0.25, 0.19, 0.13)):
        shade = (166 - k * 8, 118 - k * 6, 68 - k * 4, 255)
        d.ellipse([c - S * r, c - S * r * 0.95, c + S * r, c + S * r * 0.95], fill=shade, outline=(110, 74, 38, 255), width=SS)
    for _ in range(8):
        a = rng.uniform(0, 2 * math.pi)
        d.line([(c + S * 0.08 * math.cos(a), c + S * 0.08 * math.sin(a)),
                (c + S * 0.3 * math.cos(a), c + S * 0.3 * math.sin(a))], fill=(120, 82, 44, 255), width=SS)
    # iron-banded hub
    d.ellipse([c - S * 0.09, c - S * 0.09, c + S * 0.09, c + S * 0.09], fill=(90, 92, 96, 255), outline=(40, 40, 42, 255), width=SS * 2)
    d.ellipse([c - S * 0.04, c - S * 0.04, c + S * 0.04, c + S * 0.04], fill=(30, 30, 32, 255))
    return img


def shade(col, v, a=255):
    return tuple(max(0, min(255, ch + v)) for ch in col[:3]) + (a,)


def blob(cx, cy, rx, ry, n, jitter, rng):
    """A lumpy closed outline around (cx, cy), in supersampled pixels."""
    pts = []
    for i in range(n):
        a = 2 * math.pi * i / n + rng.uniform(-0.15, 0.15)
        k = 1 + rng.uniform(-jitter, jitter)
        pts.append((S * (cx + rx * k * math.cos(a)), S * (cy + ry * k * math.sin(a))))
    return pts


def ground_shadow(img, x0, x1, y, h):
    sh = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(sh).ellipse([S * x0, S * (y - h), S * x1, S * (y + h)], fill=(0, 0, 0, 110))
    img.alpha_composite(sh.filter(ImageFilter.GaussianBlur(SS * 2)))


def outlined(img, body, col):
    """Composite body onto img with a solid outline around its silhouette."""
    outline = Image.new("RGBA", (S, S), col + (255,))
    outline.putalpha(body.getchannel("A").filter(ImageFilter.MaxFilter(SS * 2 + 1)))
    img.alpha_composite(outline)
    img.alpha_composite(body)


def speckle(img, mask_img, col, seed, count, size, spread=20):
    """Scatter grains over the opaque part of mask_img."""
    rng = random.Random(seed)
    layer = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    alpha = mask_img.getchannel("A")
    for _ in range(count):
        x, y = rng.uniform(0.05, 0.95), rng.uniform(0.05, 0.95)
        if alpha.getpixel((int(S * x), int(S * y))) < 200:
            continue
        r = rng.uniform(*size)
        d.ellipse([S * (x - r), S * (y - r), S * (x + r), S * (y + r)], fill=shade(col, rng.randint(-spread, spread)))
    img.alpha_composite(layer)


def biomass():
    """A clump of old roots and peat dug out of the clay: a dark, lumpy sod
    bristling with root ends, with a sprout still clinging on top."""
    rng = random.Random(23)
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ground_shadow(img, 0.1, 0.9, 0.84, 0.05)
    d = ImageDraw.Draw(img)
    root_col = (176, 138, 88)
    # root ends sticking out of the clump
    for a in (-2.7, -2.2, -0.9, -0.35, 0.2, 2.85, 1.2):
        x, y = 0.51 + 0.2 * math.cos(a), 0.6 + 0.14 * math.sin(a)
        pts = [(S * x, S * y)]
        for _ in range(4):
            x += 0.065 * math.cos(a) + rng.uniform(-0.03, 0.03)
            y += 0.05 * math.sin(a) + rng.uniform(-0.03, 0.03)
            pts.append((S * x, S * y))
        d.line(pts, fill=(54, 36, 20, 255), width=SS * 5, joint="curve")
        d.line(pts, fill=root_col + (255,), width=SS * 3, joint="curve")
    # the sod: two overlapping lumps of peat
    body = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    bd = ImageDraw.Draw(body)
    for cx, cy, rx, ry in ((0.4, 0.62, 0.28, 0.2), (0.62, 0.57, 0.25, 0.22)):
        bd.polygon(blob(cx, cy, rx, ry, 18, 0.1, rng), fill=(72, 50, 32, 255))
    outlined(img, body, (30, 20, 12))
    speckle(img, body, (98, 70, 44), 31, 260, (0.01, 0.025), 18)
    d = ImageDraw.Draw(img)
    # fibres matted through the peat
    alpha = body.getchannel("A")
    for _ in range(30):
        x, y = rng.uniform(0.2, 0.82), rng.uniform(0.44, 0.76)
        if alpha.getpixel((int(S * x), int(S * y))) < 200:
            continue
        pts = [(S * x, S * y)]
        a = rng.uniform(-0.6, 0.6) + (math.pi if rng.random() < 0.5 else 0)
        for _ in range(3):
            x += 0.045 * math.cos(a)
            y += 0.045 * math.sin(a) + rng.uniform(-0.02, 0.02)
            pts.append((S * x, S * y))
        d.line(pts, fill=shade(root_col, rng.randint(-30, 10)), width=SS * 2, joint="curve")
    # wood chips
    for x, y in ((0.32, 0.67), (0.6, 0.71), (0.72, 0.52)):
        d.polygon([(S * (x - 0.05), S * (y - 0.01)), (S * (x + 0.04), S * (y - 0.03)), (S * (x + 0.05), S * (y + 0.01)), (S * (x - 0.04), S * (y + 0.03))],
                  fill=(160, 118, 66, 255), outline=(50, 32, 18, 255), width=SS)
    # a sprout on top
    stem = [(S * 0.52, S * 0.42), (S * 0.5, S * 0.3), (S * 0.53, S * 0.2)]
    d.line(stem, fill=(34, 60, 22, 255), width=SS * 5, joint="curve")
    d.line(stem, fill=(120, 170, 70, 255), width=SS * 3, joint="curve")
    for (x, y, dx) in ((0.53, 0.21, 1), (0.5, 0.31, -1)):
        tip = (S * (x + dx * 0.17), S * (y - 0.07))
        leaf = [(S * x, S * y), (S * (x + dx * 0.06), S * (y - 0.09)), tip, (S * (x + dx * 0.1), S * (y + 0.02))]
        d.polygon(leaf, fill=(110, 164, 62, 255), outline=(34, 62, 22, 255), width=SS * 2)
        d.line([(S * x, S * y), tip], fill=(164, 210, 108, 255), width=SS)
    return img


def gravel():
    """A loose heap of separate, angular stones, each lit from the top left."""
    rng = random.Random(9)
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ground_shadow(img, 0.08, 0.92, 0.84, 0.05)
    d = ImageDraw.Draw(img)
    stones = [  # back to front: cx, cy, rx, ry, colour
        (0.36, 0.42, 0.15, 0.12, (132, 128, 122)),
        (0.63, 0.39, 0.16, 0.13, (108, 110, 118)),
        (0.2, 0.63, 0.14, 0.12, (142, 126, 106)),
        (0.49, 0.6, 0.17, 0.14, (124, 120, 114)),
        (0.78, 0.62, 0.15, 0.13, (148, 142, 134)),
        (0.33, 0.77, 0.13, 0.09, (112, 106, 98)),
        (0.64, 0.78, 0.14, 0.09, (132, 122, 110)),
    ]
    for cx, cy, rx, ry, col in stones:
        pts = blob(cx, cy, rx, ry, rng.randint(5, 7), 0.16, rng)
        d.polygon(pts, fill=col + (255,), outline=(40, 38, 36, 255), width=SS * 2)
        # lit upper facet, pulled toward the top left
        top = [(S * cx + (x - S * cx) * 0.6 - S * rx * 0.2, S * cy + (y - S * cy) * 0.5 - S * ry * 0.3) for x, y in pts]
        d.polygon(top, fill=shade(col, 36))
        # shadowed lower-right edge
        d.line([pts[0], pts[1], pts[2]], fill=shade(col, -42), width=SS * 3)
        # glint
        gx, gy = S * (cx - rx * 0.4), S * (cy - ry * 0.45)
        d.line([(gx, gy), (gx + S * rx * 0.4, gy - S * ry * 0.12)], fill=shade(col, 84), width=SS * 2)
    return img


def sand():
    """A smooth cone of sand, sunlit on the left, with ripples down its flanks
    and a trickle still pouring onto its peak."""
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ground_shadow(img, 0.04, 0.96, 0.85, 0.05)
    light, dark = (236, 206, 144), (178, 136, 78)
    top_y, foot_y = 0.28, 0.85

    def flank(t):  # slightly bulging flank, t from 0 (foot) to 1 (peak)
        return foot_y - (foot_y - top_y) * t * (1.3 - 0.3 * t)
    ts = [i / 40 for i in range(41)]
    left = [(S * (0.04 + 0.46 * t), S * flank(t)) for t in ts]
    right = [(S * (0.96 - 0.46 * t), S * flank(t)) for t in ts][::-1]
    body = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    bd = ImageDraw.Draw(body)
    bd.polygon(left + right, fill=light + (255,))
    bd.polygon(right + [(S * 0.64, S * foot_y)], fill=dark + (255,))
    outlined(img, body, (104, 74, 34))
    speckle(img, body, (212, 178, 118), 5, 500, (0.006, 0.012), 26)
    d = ImageDraw.Draw(img)
    # ripples curving around the cone
    for k, y in enumerate((0.5, 0.61, 0.72)):
        t = min(ts, key=lambda t: abs(flank(t) - y))
        half = 0.46 * (1 - t) - 0.03
        pts = [(S * (0.5 - half + 2 * half * i / 12), S * (y + 0.05 * math.sin(math.pi * i / 12) + 0.012 * math.sin(i * 1.7 + k)))
               for i in range(13)]
        d.line(pts, fill=(150, 110, 58, 255), width=SS * 2, joint="curve")
        d.line([(px, py - SS * 2) for px, py in pts[1:6]], fill=(252, 236, 192, 255), width=SS, joint="curve")
    # a stream of grains still pouring onto the peak, splashing off it
    rng = random.Random(41)
    grains = [(0.5 + rng.uniform(-0.012, 0.012) * (1 + 2 * y), y, rng.uniform(0.012, 0.018)) for y in (i * 0.028 for i in range(10))]
    grains += [(0.5 + dx, 0.28 + dy, 0.012) for dx, dy in ((-0.07, -0.02), (0.06, -0.035), (-0.1, 0.02), (0.11, 0.01))]
    for x, y, r in grains:
        d.ellipse([S * (x - r - 0.006), S * (y - r - 0.006), S * (x + r + 0.006), S * (y + r + 0.006)], fill=(104, 74, 34, 255))
    for x, y, r in grains:
        d.ellipse([S * (x - r), S * (y - r), S * (x + r), S * (y + r)], fill=(232, 200, 136, 255))
    return img


def dust():
    """A low drift of fine grey powder with a cloud billowing off it."""
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ground_shadow(img, 0.06, 0.94, 0.86, 0.04)
    # cloud: soft overlapping puffs, shaded underneath, behind the drift
    cloud = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    cd = ImageDraw.Draw(cloud)
    puffs = [(0.3, 0.52, 0.17), (0.52, 0.4, 0.19), (0.72, 0.5, 0.16), (0.36, 0.28, 0.13), (0.62, 0.22, 0.14),
             (0.18, 0.36, 0.1), (0.84, 0.32, 0.1)]
    for scale, dx, dy, col in ((1.0, 0, 0, (136, 132, 126)), (0.84, -0.12, -0.15, (204, 200, 192)), (0.42, -0.3, -0.36, (240, 238, 232))):
        for x, y, r in puffs:
            rr = r * scale
            cx, cy = x + r * dx, y + r * dy
            cd.ellipse([S * (cx - rr), S * (cy - rr), S * (cx + rr), S * (cy + rr)], fill=col + (255,))
    cloud = cloud.filter(ImageFilter.GaussianBlur(SS * 2.5))
    cloud.putalpha(cloud.getchannel("A").point(lambda v: int(v * 0.9)))
    img.alpha_composite(cloud)
    # the drift: flat and wide, nothing like the sand cone
    drift = [(S * (0.06 + 0.88 * i / 24), S * (0.85 - 0.2 * math.sin(math.pi * i / 24) ** 0.6)) for i in range(25)]
    body = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(body).polygon(drift, fill=(184, 180, 172, 255))
    outlined(img, body, (78, 76, 72))
    speckle(img, body, (200, 196, 188), 3, 300, (0.005, 0.01), 14)
    d = ImageDraw.Draw(img)
    d.line(drift[3:13], fill=(234, 232, 226, 255), width=SS * 2, joint="curve")
    # motes drifting out of the cloud
    rng = random.Random(13)
    for _ in range(18):
        x, y = rng.uniform(0.06, 0.94), rng.uniform(0.04, 0.66)
        r = rng.uniform(0.008, 0.016)
        d.ellipse([S * (x - r), S * (y - r), S * (x + r), S * (y + r)], fill=(226, 222, 214, 230))
    return img


def clay():
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # two moulded lumps
    d.rounded_rectangle([S * 0.1, S * 0.42, S * 0.62, S * 0.84], radius=S * 0.12, fill=(160, 88, 58, 255), outline=(96, 50, 32, 255), width=SS * 2)
    d.rounded_rectangle([S * 0.38, S * 0.24, S * 0.9, S * 0.7], radius=S * 0.12, fill=(178, 100, 66, 255), outline=(96, 50, 32, 255), width=SS * 2)
    d.arc([S * 0.46, S * 0.3, S * 0.8, S * 0.5], 200, 330, fill=(214, 140, 104, 255), width=SS * 3)
    d.arc([S * 0.18, S * 0.48, S * 0.5, S * 0.66], 200, 330, fill=(196, 122, 88, 255), width=SS * 3)
    return img


def clay_drill_head(fired):
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    c = S / 2
    if fired:
        body, edge, ring = (178, 92, 58, 255), (92, 44, 26, 255), (206, 120, 82, 255)
    else:
        body, edge, ring = (168, 132, 104, 255), (110, 84, 64, 255), (186, 152, 124, 255)
    gear(d, c, c, S * 0.46, S * 0.35, 9, body, edge)
    d.ellipse([c - S * 0.27, c - S * 0.27, c + S * 0.27, c + S * 0.27], fill=ring, outline=edge, width=SS * 2)
    if fired:
        # glaze highlight
        d.arc([c - S * 0.22, c - S * 0.22, c + S * 0.22, c + S * 0.22], 200, 300, fill=(236, 170, 130, 255), width=SS * 3)
    else:
        # finger marks in the soft clay
        for k in range(3):
            d.arc([c - S * (0.12 + k * 0.05), c - S * 0.2, c + S * (0.12 + k * 0.05), c + S * 0.2], 20, 160, fill=(150, 116, 90, 255), width=SS)
    d.ellipse([c - S * 0.09, c - S * 0.09, c + S * 0.09, c + S * 0.09], fill=(176, 182, 190, 255), outline=(60, 62, 66, 255), width=SS * 2)
    return img


def iron_tipped_clay_drill_head():
    """The fired clay head inside a ring of iron teeth."""
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    c = S / 2
    gear(d, c, c, S * 0.48, S * 0.37, 12, (150, 154, 160, 255), (54, 56, 60, 255))
    clay_head = clay_drill_head(True).resize((int(S * 0.82), int(S * 0.82)), Image.LANCZOS)
    offset = int(S * 0.09)
    img.alpha_composite(clay_head, (offset, offset))
    return img


def metal_drill_head(body, edge, ring, glint):
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    c = S / 2
    gear(d, c, c, S * 0.47, S * 0.36, 12, body, edge)
    d.ellipse([c - S * 0.27, c - S * 0.27, c + S * 0.27, c + S * 0.27], fill=ring, outline=edge, width=SS * 2)
    for k in range(6):
        a = k * math.pi / 3
        x, y = c + S * 0.18 * math.cos(a), c + S * 0.18 * math.sin(a)
        d.polygon([(x, y - S * 0.05), (x + S * 0.04, y), (x, y + S * 0.05), (x - S * 0.04, y)], fill=glint)
    d.ellipse([c - S * 0.08, c - S * 0.08, c + S * 0.08, c + S * 0.08], fill=(40, 40, 44, 255), outline=(20, 20, 22, 255), width=SS * 2)
    return img


def no_drill_head_alert():
    """Shown blinking over a tunnel bore with no drill head left, like the
    base game's out-of-fuel icon: a drill head on a red warning disc."""
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    c = S / 2
    d.ellipse([S * 0.04, S * 0.04, S * 0.96, S * 0.96], fill=(170, 24, 20, 235), outline=(255, 210, 200, 255),
              width=SS * 3)
    head = clay_drill_head(True).resize((int(S * 0.66), int(S * 0.66)), Image.LANCZOS)
    img.alpha_composite(head, (int(c - S * 0.33), int(c - S * 0.33)))
    return img


def glass():
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    for k, (x0, y0) in enumerate(((0.1, 0.3), (0.3, 0.14))):
        d.polygon([(S * x0, S * (y0 + 0.08)), (S * (x0 + 0.5), S * y0), (S * (x0 + 0.58), S * (y0 + 0.5)), (S * (x0 + 0.08), S * (y0 + 0.58))],
                  fill=(150, 210, 230, 170 + k * 40), outline=(70, 120, 140, 255))
        d.line([(S * (x0 + 0.14), S * (y0 + 0.16)), (S * (x0 + 0.3), S * (y0 + 0.12))], fill=(240, 250, 255, 255), width=SS * 3)
    return img


save(wooden_drill_head(), "wooden-drill-head")
save(clay_drill_head(False), "unfired-clay-drill-head")
save(clay_drill_head(True), "clay-drill-head")
save(iron_tipped_clay_drill_head(), "iron-tipped-clay-drill-head")
save(glass(), "glass")
save(gravel(), "gravel")
save(dust(), "dust")
save(metal_drill_head((150, 156, 166, 255), (50, 52, 58, 255), (188, 194, 204, 255), (244, 248, 255, 255)), "steel-drill-head")
save(metal_drill_head((96, 100, 108, 255), (36, 38, 42, 255), (230, 140, 40, 255), (255, 210, 120, 255)), "hardened-drill-head")
save(metal_drill_head((40, 40, 46, 255), (14, 14, 16, 255), (70, 72, 82, 255), (190, 230, 255, 255)), "carbide-drill-head")
save(sand(), "sand")
save(clay(), "clay")
save(biomass(), "biomass")
save(no_drill_head_alert(), "no-drill-head")
