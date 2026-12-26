"""Render the icons of the rock from the walls, which start from the base
game's stone icon, and the biter egg (64x64 each). (The granules ground out
of the rock, and oil sand, are heaps drawn in tools/item_gfx.py.)

Outputs into <out>:
  iron-rich-rock.png    the base game's stones, the two small ones iron
  copper-rich-rock.png  the same, the two small ones copper
  oily-rock.png         the stones, the two small ones black with oil
  rare-earth-rock.png   the same, the two small ones honey-yellow
  hardened-stone.png    the stones turned about, dark slate, quartz veined;
                        with -1 .. -3, from the stone's own variants, for
                        belts (these four with mipmaps)
  biter-egg.png         a pale, veined egg

Usage: python3 ore_gfx.py <output-dir> [base stone icon]
"""
import math
import random
import sys

from PIL import Image, ImageDraw, ImageFilter, ImageOps

out = sys.argv[1]
# The base game's stone icon, which the iron-rich rock is drawn from.
stone_icon = sys.argv[2] if len(sys.argv) > 2 else \
    "/mnt/games/SteamLibrary/steamapps/common/Factorio/data/base/graphics/icons/stone.png"
SS = 4
C = 64 * SS


def stones(alpha):
    """The separate stones in an icon's alpha mask, as sets of pixels,
    smallest first."""
    w, h = alpha.size
    px = alpha.load()
    seen, found = set(), []
    for y in range(h):
        for x in range(w):
            if px[x, y] < 128 or (x, y) in seen:
                continue
            stone, todo = set(), [(x, y)]
            seen.add((x, y))
            while todo:
                cx, cy = todo.pop()
                stone.add((cx, cy))
                for nx, ny in ((cx + 1, cy), (cx - 1, cy), (cx, cy + 1), (cx, cy - 1)):
                    if 0 <= nx < w and 0 <= ny < h and (nx, ny) not in seen and px[nx, ny] >= 128:
                        seen.add((nx, ny))
                        todo.append((nx, ny))
            found.append(stone)
    return sorted(found, key=len)


def rich_rock(stone_icon, colour):
    """The base game's stone icon, the big stones as they are and the two
    small ones in the corners in an ore's colour, keeping their shading."""
    img = Image.open(stone_icon).convert("RGBA").crop((0, 0, 64, 64))
    shade = ImageOps.grayscale(img).load()
    alpha = img.getchannel("A")
    px = img.load()
    nodules = stones(alpha)[:2]
    # Grow each nodule by its soft edge, so the anti-aliased rim is recoloured too.
    apx = alpha.load()
    for stone in nodules:
        rim = {(x + dx, y + dy) for x, y in stone for dx in (-1, 0, 1) for dy in (-1, 0, 1)}
        mean = sum(shade[x, y] for x, y in stone) / len(stone)
        for x, y in rim:
            if 0 <= x < 64 and 0 <= y < 64 and apx[x, y] > 0:
                k = shade[x, y] / mean
                r, g, b = (min(255, int(c * k)) for c in colour)
                px[x, y] = (r, g, b, apx[x, y])
    return img.resize((C, C), Image.LANCZOS)


def save(img, name):
    img.filter(ImageFilter.GaussianBlur(SS * 0.3)).resize((64, 64), Image.LANCZOS).save(f"{out}/{name}.png", optimize=True)


save(rich_rock(stone_icon, (112, 124, 142)), "iron-rich-rock")
save(rich_rock(stone_icon, (206, 112, 52)), "copper-rich-rock")
save(rich_rock(stone_icon, (44, 38, 34)), "oily-rock")
save(rich_rock(stone_icon, (214, 178, 84)), "rare-earth-rock")


def hardened_stone(stone_icon):
    """Stone from the deep shafts: the base game's stones turned about, dark
    slate in place of sandstone, harder in its shading, quartz veined."""
    img = ImageOps.mirror(Image.open(stone_icon).convert("RGBA").crop((0, 0, 64, 64)))
    alpha = img.getchannel("A")
    found = stones(alpha)
    # Its light and dark, stretched, onto slate.
    grey = ImageOps.autocontrast(ImageOps.grayscale(img), cutoff=2).point(lambda v: int(255 * (v / 255) ** 1.25))
    dark, light = (30, 34, 44), (156, 164, 178)
    slate = Image.merge("RGB", [grey.point(lambda v, a=a, b=b: a + (b - a) * v // 255) for a, b in zip(dark, light)])
    out_img = slate.convert("RGBA")
    out_img.putalpha(alpha)
    out_img = out_img.resize((C, C), Image.LANCZOS)
    # Veins: a pale crack or two across each stone, kept inside it.
    rng = random.Random(17)
    veins = Image.new("RGBA", (C, C), (0, 0, 0, 0))
    vd = ImageDraw.Draw(veins)
    for stone in found:
        xs, ys = [x for x, _ in stone], [y for _, y in stone]
        cx, cy = sum(xs) / len(xs), sum(ys) / len(ys)
        span = (max(xs) - min(xs) + max(ys) - min(ys)) / 2
        for _ in range(1 if len(stone) < 300 else 2):
            a = rng.uniform(-1.3, 1.3)
            off = rng.uniform(-0.25, 0.25) * span
            x, y = cx - math.cos(a) * span * 0.7 + off * math.sin(a), cy - math.sin(a) * span * 0.7 - off * math.cos(a)
            pts = [(x * SS, y * SS)]
            for _ in range(5):
                a += rng.uniform(-0.5, 0.5)
                x += math.cos(a) * span * 0.28
                y += math.sin(a) * span * 0.28
                pts.append((x * SS, y * SS))
            vd.line(pts, fill=(206, 212, 222, 220), width=int(1.2 * SS), joint="curve")
    inside = out_img.getchannel("A").filter(ImageFilter.MinFilter(4 * SS + 1))
    veins.putalpha(Image.composite(veins.getchannel("A"), Image.new("L", (C, C), 0), inside))
    out_img.alpha_composite(veins)
    return out_img




def save_mipmapped(img, name):
    """As save(), with mipmaps (64, 32, 16, 8 side by side, the base game's
    layout), for an icon that's also a picture on belts."""
    img = img.filter(ImageFilter.GaussianBlur(SS * 0.3))
    strip, x = Image.new("RGBA", (120, 64), (0, 0, 0, 0)), 0
    for size in (64, 32, 16, 8):
        strip.paste(img.resize((size, size), Image.LANCZOS), (x, 0))
        x += size
    strip.save(f"{out}/{name}.png", optimize=True)


# Hardened stone has four pictures for belts, as stone has, from its four.
for k in range(4):
    base = stone_icon if k == 0 else stone_icon.replace("stone.png", f"stone-{k}.png")
    save_mipmapped(hardened_stone(base), "hardened-stone" + (f"-{k}" if k else ""))


def biter_egg():
    """A leathery egg, pale and veined, a dark shape showing through."""
    img = Image.new("RGBA", (C, C), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    cx, cy, rx, ry = C / 2, C * 0.54, C * 0.3, C * 0.4
    d.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], fill=(196, 184, 150, 255), outline=(70, 60, 44, 255),
              width=3 * SS)
    # The shading: darker to the lower right, a highlight to the upper left.
    shade = Image.new("L", (C, C), 0)
    ImageDraw.Draw(shade).ellipse([cx - rx * 0.6, cy - ry * 0.2, cx + rx * 1.3, cy + ry * 1.2], fill=110)
    shade = shade.filter(ImageFilter.GaussianBlur(10 * SS))
    img = Image.composite(Image.new("RGBA", (C, C), (120, 100, 70, 255)), img,
                          Image.composite(shade, Image.new("L", (C, C), 0), img.split()[3]))
    d = ImageDraw.Draw(img)
    # The hatchling's shadow inside, faint.
    inner = Image.new("RGBA", (C, C), (0, 0, 0, 0))
    ImageDraw.Draw(inner).ellipse([cx - rx * 0.35, cy - ry * 0.1, cx + rx * 0.5, cy + ry * 0.55],
                                  fill=(90, 70, 56, 90))
    img.alpha_composite(inner.filter(ImageFilter.GaussianBlur(6 * SS)))
    d = ImageDraw.Draw(img)
    d.ellipse([cx - rx * 0.6, cy - ry * 0.75, cx - rx * 0.15, cy - ry * 0.35], fill=(240, 232, 208, 200))
    rng = random.Random(7)
    for _ in range(7):
        a = rng.uniform(0, 2 * math.pi)
        x, y = cx + math.cos(a) * rx * 0.9, cy + math.sin(a) * ry * 0.9
        points = [(x, y)]
        for _ in range(4):
            x += (cx - x) * 0.18 + rng.uniform(-3, 3) * SS
            y += (cy - y) * 0.18 + rng.uniform(-3, 3) * SS
            points.append((x, y))
        d.line(points, fill=(150, 62, 70, 200), width=int(1.5 * SS))
    d.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], outline=(70, 60, 44, 255), width=3 * SS)
    return img


save(biter_egg(), "biter-egg")
