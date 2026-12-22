"""Render the air vent: a squat steel bunker over a hole in the ceiling,
the air let through louvred hoods on its sides and a baffled stack on top,
the way round convoluted enough to keep the surface's radiation out.
Modelled with render3d.py, 2x2 tiles.

Outputs into <out>:
  air-vent.png         192x192 (3x3 tiles, the 2x2 footprint centred,
                       0.5 tiles below the frame centre)
  air-vent-shadow.png  256x192 (4x3 tiles, same footprint position)
  air-vent-icon.png    64x64

Usage: python3 air_vent_gfx.py <output-dir>
"""
import sys

import render3d

STEEL, STEEL_DARK = (128, 132, 138), (78, 82, 88)
CONCRETE = (150, 146, 136)
RIVET = (190, 160, 80)
GRILLE = (34, 34, 36)


def model():
    scene = render3d.Scene()
    # A concrete plinth, and the steel bunker on it with chamfered top.
    scene.box(-0.98, 0.98, -0.98, 0.98, 0, 0.12, CONCRETE)
    scene.block(-0.85, 0.85, -0.85, 0.85, 0.12, 0.62, 0.62, STEEL)
    scene.box(-0.7, 0.7, -0.7, 0.7, 0.62, 0.7, STEEL_DARK)
    # Riveted seams.
    for u in (-0.8, -0.27, 0.27, 0.8):
        for v in (-0.8, 0.8):
            scene.cylinder(u, v, 0.03, 0.55, 0.6, RIVET, sides=8)
    # Louvred hoods on each side: dark slots under a steel lip.
    for side in (-1, 1):
        for k in range(3):
            z = 0.22 + k * 0.12
            scene.box(-0.45, 0.45, side * 0.86 - 0.02, side * 0.86 + 0.02, z, z + 0.06, GRILLE)
            scene.box(side * 0.86 - 0.02, side * 0.86 + 0.02, -0.45, 0.45, z, z + 0.06, GRILLE)
        scene.box(-0.5, 0.5, side * 0.88 - 0.06, side * 0.88 + 0.06, 0.58, 0.62, STEEL_DARK)
        scene.box(side * 0.88 - 0.06, side * 0.88 + 0.06, -0.5, 0.5, 0.58, 0.62, STEEL_DARK)
    # The baffled stack on top: a box with a cowl over its own louvres.
    scene.box(-0.3, 0.3, -0.3, 0.3, 0.7, 1.05, STEEL)
    for k in range(2):
        z = 0.78 + k * 0.11
        scene.box(-0.22, 0.22, 0.29, 0.31, z, z + 0.05, GRILLE)
        scene.box(0.29, 0.31, -0.22, 0.22, z, z + 0.05, GRILLE)
    scene.block(-0.38, 0.38, -0.38, 0.38, 1.05, 1.18, 1.12, STEEL_DARK)
    # A yellow-and-black hazard plate on the front.
    for k in range(4):
        u = -0.3 + k * 0.15
        scene.box(u, u + 0.075, 0.86, 0.88, 0.14, 0.2, (226, 186, 40))
        scene.box(u + 0.075, u + 0.15, 0.86, 0.88, 0.14, 0.2, (30, 30, 30))
    return scene


def main():
    out = sys.argv[1]
    scene = model()
    image = render3d.render(scene, 3, 3, 2)
    image.save(f"{out}/air-vent.png", optimize=True)
    render3d.shadow(scene, 4, 3, 2).save(f"{out}/air-vent-shadow.png", optimize=True)
    render3d.icon(image).save(f"{out}/air-vent-icon.png", optimize=True)


if __name__ == "__main__":
    main()
