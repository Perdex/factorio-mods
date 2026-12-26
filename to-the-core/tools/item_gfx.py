"""Render item icons: drill heads (wooden, unfired and fired clay, iron-tipped
clay, steel, depleted uranium), sand, clay, biomass, glass, gravel and dust (64x64).

Usage: python3 item_gfx.py <output-dir>
"""
import math
import random
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFilter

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


# The loose materials (dust, sand, oil sand, gravel, granules) share one look:
# a heap on the same ground shadow, lit from the top left, with the same dark
# outline; what tells them apart is the grain (powder, sand, pellets or
# stones), the heap's height and the colour.
FOOT = 0.84


def mound(peak, x0=0.08, x1=0.92):
    """A heap's outline, foot to foot over its top, `peak` its top's y."""
    pts = []
    for i in range(33):
        t = i / 32
        bulge = math.sin(math.pi * t) ** 0.75
        pts.append((S * (x0 + (x1 - x0) * t), S * (FOOT - (FOOT - peak) * bulge)))
    return pts


def smooth_heap(img, peak, light, dark, edge, grains, seed):
    """A heap of something fine: a body lit on the left, shaded on the
    right, a rim of light over its top, and a sprinkling of grains."""
    ground_shadow(img, 0.05, 0.95, FOOT, 0.045)
    outline = mound(peak)
    body = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(body).polygon(outline, fill=light + (255,))
    # The shade: dark from just right of the top down to the foot, soft-edged.
    shadow = Image.new("L", (S, S), 0)
    ImageDraw.Draw(shadow).polygon([(S * 0.56, S * peak), (S * 1.0, S * peak), (S * 1.0, S), (S * 0.66, S)], fill=255)
    shadow = shadow.filter(ImageFilter.GaussianBlur(SS * 4))
    shaded = Image.new("RGBA", (S, S), dark + (255,))
    shaded.putalpha(Image.composite(shadow, Image.new("L", (S, S), 0), body.getchannel("A")))
    body.alpha_composite(shaded)
    outlined(img, body, edge)
    speckle(img, body, grains, seed, 90, (0.008, 0.013), 22)
    d = ImageDraw.Draw(img)
    lit = [(x, y + SS * 3) for x, y in outline[5:15]]
    d.line(lit, fill=shade(light, 34), width=SS * 2, joint="curve")
    return d


def core(img, peak, col, edge):
    """A coarse heap's inside, seen between its pieces: the mound in a dark
    tone of the material, outlined like the fine heaps."""
    ground_shadow(img, 0.05, 0.95, FOOT, 0.045)
    body = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(body).polygon(mound(peak + 0.08, 0.17, 0.83), fill=col + (255,))
    outlined(img, body, edge)


def lumps(peak, count, size, seed, x0=0.1, x1=0.9, gap=1.6):
    """Where the pieces of a coarse heap go: rows from the foot up, each
    row narrower, inside the mound; back (higher) rows first."""
    rng = random.Random(seed)
    spots, y, row = [], FOOT - size * 0.7, 0
    while len(spots) < count and y > peak:
        # The mound's half-width at this height, the same curve as mound().
        h = min(1.0, (FOOT - y) / (FOOT - peak))
        half = (x1 - x0) * (0.5 - math.asin(h ** (4 / 3)) / math.pi) - size * 0.3
        n = max(1, round(2 * half / (size * gap)))
        for k in range(n):
            x = 0.5 - half + (2 * half) * (k + 0.5) / n + rng.uniform(-0.25, 0.25) * size
            spots.append((x, y + rng.uniform(-0.2, 0.2) * size))
        y -= size * gap * 0.62
        row += 1
    return sorted(spots[:count], key=lambda p: p[1])


def dust():
    """A low drift of fine powder, the winnower's plume colour, with a wisp
    lifting off it to the right."""
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    light, dark = (206, 190, 154), (156, 138, 104)
    smooth_heap(img, 0.6, light, dark, (92, 78, 56), (222, 208, 176), 3)
    # The wisp: soft puffs rising and drifting right, fading as they go.
    wisp = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    wd = ImageDraw.Draw(wisp)
    for x, y, r, a in ((0.42, 0.5, 0.1, 230), (0.55, 0.38, 0.13, 200), (0.72, 0.27, 0.15, 150), (0.86, 0.2, 0.12, 90)):
        wd.ellipse([S * (x - r), S * (y - r * 0.8), S * (x + r), S * (y + r * 0.8)], fill=(214, 198, 164, min(255, a + 40)))
    img.alpha_composite(wisp.filter(ImageFilter.GaussianBlur(SS * 2.5)))
    d = ImageDraw.Draw(img)
    rng = random.Random(13)
    for _ in range(8):
        x, y = rng.uniform(0.5, 0.92), rng.uniform(0.12, 0.45)
        r = rng.uniform(0.008, 0.013)
        d.ellipse([S * (x - r), S * (y - r), S * (x + r), S * (y + r)], fill=(224, 210, 178, 220))
    return img


def sand(light=(234, 198, 122), dark=(184, 138, 70), edge=(104, 72, 30), grains=(214, 172, 100), seed=5):
    """A tall, smooth heap of golden grains, a few rolled to its foot."""
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = smooth_heap(img, 0.3, light, dark, edge, grains, seed)
    for x, y in ((0.06, 0.83), (0.93, 0.82), (0.88, 0.86)):
        r = 0.018
        d.ellipse([S * (x - r), S * (y - r), S * (x + r), S * (y + r)], fill=light + (255,), outline=edge + (255,), width=SS)
    return img


def oil_sand():
    """Sand soaked black with oil: the sand's heap, dark, with a wet sheen
    and a pool of oil seeping out at its foot."""
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ground_shadow(img, 0.05, 0.95, FOOT, 0.045)
    d = ImageDraw.Draw(img)
    d.ellipse([S * 0.5, S * 0.79, S * 0.98, S * 0.9], fill=(14, 12, 10, 255))
    d.arc([S * 0.6, S * 0.8, S * 0.9, S * 0.87], 200, 300, fill=(120, 118, 124, 255), width=SS * 2)
    heap = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    hd = smooth_heap(heap, 0.3, (88, 70, 50), (36, 28, 20), (12, 10, 8), (110, 90, 64), 7)
    # Gloss: bright streaks where the oil catches the light.
    # The wet sheen: a soft band of light down the lit flank, kept on the heap.
    sheen = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(sheen).line([(S * 0.2, S * 0.7), (S * 0.28, S * 0.5), (S * 0.4, S * 0.38)],
                               fill=(214, 202, 180, 255), width=SS * 6, joint="curve")
    sheen = sheen.filter(ImageFilter.GaussianBlur(SS * 1.8))
    sheen.putalpha(ImageChops.multiply(sheen.getchannel("A"), heap.getchannel("A")))
    heap.alpha_composite(sheen)
    hd = ImageDraw.Draw(heap)
    # Glints of oil, bright and sharp.
    for x, y, r in ((0.3, 0.47, 0.02), (0.38, 0.4, 0.014), (0.24, 0.62, 0.014), (0.5, 0.56, 0.012), (0.62, 0.66, 0.01)):
        hd.ellipse([S * (x - r), S * (y - r), S * (x + r), S * (y + r)], fill=(244, 240, 228, 255))
    img.alpha_composite(heap)
    return img


def granules(light, dark, seed):
    """A heap of round pellets, each with a dark rim and a glint."""
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    edge = shade(dark, -36)
    core(img, 0.34, shade(dark, -22)[:3], edge[:3])
    d = ImageDraw.Draw(img)
    rng = random.Random(seed)
    for x, y in lumps(0.3, 40, 0.09, seed, gap=1.2):
        r = 0.076 * rng.uniform(0.9, 1.08)
        d.ellipse([S * (x - r), S * (y - r * 0.9), S * (x + r), S * (y + r * 0.9)], fill=dark + (255,), outline=edge,
                  width=SS * 2)
        d.ellipse([S * (x - r * 0.72), S * (y - r * 0.72), S * (x + r * 0.42), S * (y + r * 0.36)], fill=light + (255,))
        g = r * 0.2
        d.ellipse([S * (x - r * 0.42 - g), S * (y - r * 0.42 - g), S * (x - r * 0.42 + g), S * (y - r * 0.42 + g)],
                  fill=shade(light, 60))
    return img


def gravel():
    """A heap of angular stones in mixed greys, each lit from the top left."""
    rng = random.Random(9)
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    core(img, 0.3, (72, 70, 66), (30, 28, 26))
    d = ImageDraw.Draw(img)
    greys = [(150, 146, 138), (126, 128, 136), (160, 150, 132), (138, 134, 128), (116, 114, 110)]
    for k, (cx, cy) in enumerate(lumps(0.24, 16, 0.14, 9, gap=1.15)):
        col = greys[k % len(greys)]
        rx, ry = 0.12 * rng.uniform(0.9, 1.1), 0.085 * rng.uniform(0.9, 1.1)
        pts = blob(cx, cy, rx, ry, rng.randint(5, 6), 0.14, rng)
        d.polygon(pts, fill=shade(col, -22), outline=(30, 28, 26, 255), width=SS * 2)
        # The lit upper face, pulled up and left.
        top = [(S * cx + (x - S * cx) * 0.72 - S * rx * 0.14, S * cy + (y - S * cy) * 0.6 - S * ry * 0.26) for x, y in pts]
        d.polygon(top, fill=col + (255,))
        gx, gy = S * (cx - rx * 0.45), S * (cy - ry * 0.5)
        d.line([(gx, gy), (gx + S * rx * 0.45, gy - S * ry * 0.15)], fill=shade(col, 70), width=SS * 2)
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
# Dense, dark uranium-238 teeth with a faint green sheen.
save(metal_drill_head((74, 80, 74, 255), (24, 28, 24, 255), (96, 150, 60, 255), (190, 255, 120, 255)), "depleted-uranium-drill-head")
save(sand(), "sand")
save(oil_sand(), "oil-sand")
save(granules((168, 176, 188), (78, 84, 96), 1), "iron-granules")
save(granules((236, 150, 88), (150, 74, 34), 2), "copper-granules")
save(clay(), "clay")
save(biomass(), "biomass")
save(no_drill_head_alert(), "no-drill-head")
