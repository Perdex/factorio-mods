"""Render item icons: a magnet, drill heads (wooden, unfired and fired clay, iron-tipped
clay, steel, depleted uranium), clay, biomass and glass (64x64). (The loose
materials, dust, sand, gravel and the rest, are Blender renders:
tools/blender/raw_items.py.)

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


def magnet():
    """A horseshoe magnet, tilted: red, steel pole tips, shaded round the bend."""
    body = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(body)
    c, cy = S * 0.5, S * 0.42
    r_out, r_in = S * 0.34, S * 0.17
    leg = S * 0.3
    red = (196, 40, 34)
    # The bend, then the legs, each a band of shades from the outer edge in.
    bands = 12
    for k in range(bands):
        t = k / (bands - 1)
        r = r_out - (r_out - r_in) * t
        # Light along the middle of the band, darker at its edges.
        v = int(46 * (1 - abs(t - 0.4) * 2.2)) - 18
        col = shade(red, v)
        d.pieslice([c - r, cy - r, c + r, cy + r], 180, 360, fill=col)
        for side in (-1, 1):
            x0 = c + side * r
            x1 = c + side * (r - (r_out - r_in) / (bands - 1) - 1)
            d.rectangle([min(x0, x1), cy, max(x0, x1), cy + leg], fill=col)
    d.pieslice([c - r_in, cy - r_in, c + r_in, cy + r_in], 180, 360, fill=(0, 0, 0, 0))
    d.rectangle([c - r_in, cy - 1, c + r_in, cy + leg + SS], fill=(0, 0, 0, 0))
    # Steel pole tips.
    tip = S * 0.1
    for side in (-1, 1):
        x0, x1 = sorted((c + side * r_out, c + side * r_in))
        for k in range(6):
            v = int(40 * (1 - abs(k / 5 - 0.35) * 2)) - 10
            w = (x1 - x0) / 6
            d.rectangle([x0 + k * w, cy + leg - tip, x0 + (k + 1) * w, cy + leg], fill=shade((178, 184, 194), v))
    # A glint on the bend.
    d.arc([c - r_out * 0.82, cy - r_out * 0.82, c + r_out * 0.82, cy + r_out * 0.82], 215, 260,
          fill=(255, 190, 180, 255), width=SS * 2)
    body = body.rotate(-28, resample=Image.BICUBIC, center=(c, S * 0.5))
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    outlined(img, body, (70, 14, 12))
    return img


save(magnet(), "magnet")
save(wooden_drill_head(), "wooden-drill-head")
save(clay_drill_head(False), "unfired-clay-drill-head")
save(clay_drill_head(True), "clay-drill-head")
save(iron_tipped_clay_drill_head(), "iron-tipped-clay-drill-head")
save(glass(), "glass")
save(metal_drill_head((150, 156, 166, 255), (50, 52, 58, 255), (188, 194, 204, 255), (244, 248, 255, 255)), "steel-drill-head")
# Dense, dark uranium-238 teeth with a faint green sheen.
save(metal_drill_head((74, 80, 74, 255), (24, 28, 24, 255), (96, 150, 60, 255), (190, 255, 120, 255)), "depleted-uranium-drill-head")
save(clay(), "clay")
save(biomass(), "biomass")
save(no_drill_head_alert(), "no-drill-head")
