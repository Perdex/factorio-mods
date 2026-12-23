"""Render the magma tile's textures (prototypes/deep.lua), for the water
shader's lava variation: two noise textures (512x512, the first using its red
and green channels, the second grey) and the magma image (2048x1024: dark
crust over glowing rock). All tile seamlessly: the noise is random noise
filtered in frequency space, which wraps.

Usage: python3 magma_gfx.py <output-dir>
"""
import sys

import numpy as np
from PIL import Image

out = sys.argv[1]
rng = np.random.default_rng(1234)


def noise(width, height, scale, octaves=4):
    """Tileable fractal noise in [0, 1]: power at frequencies near 1/scale."""
    total = np.zeros((height, width))
    amplitude = 1.0
    for octave in range(octaves):
        white = rng.standard_normal((height, width))
        fy = np.fft.fftfreq(height)[:, None]
        fx = np.fft.fftfreq(width)[None, :]
        radius = np.sqrt(fx ** 2 + fy ** 2) * scale / (2 ** octave)
        filtered = np.real(np.fft.ifft2(np.fft.fft2(white) * np.exp(-radius ** 2 * 8)))
        filtered /= np.abs(filtered).max()
        total += filtered * amplitude
        amplitude *= 0.5
    total -= total.min()
    return total / total.max()


def to_byte(values, low, high):
    return (low + values * (high - low)).astype(np.uint8)


# Noise 1: flow, in red and green.
red = to_byte(noise(512, 512, 40), 93, 186)
green = to_byte(noise(512, 512, 40), 49, 122)
Image.fromarray(np.dstack([red, green, np.zeros_like(red)]), "RGB").save(f"{out}/magma-noise-1.png", optimize=True)

# Noise 2: detail, grey.
Image.fromarray(to_byte(noise(512, 512, 16), 0, 130), "L").save(f"{out}/magma-noise-2.png", optimize=True)

# The magma: blotches of dark crust on orange, brighter where it's hottest.
heat = noise(2048, 1024, 60, octaves=5)
crust = noise(2048, 1024, 30, octaves=3)
heat = np.clip((heat - 0.25) * 1.6, 0, 1)
dark = crust < 0.42
ramp = np.array([[40, 8, 4], [140, 30, 6], [215, 75, 10], [245, 150, 30], [255, 220, 100]], dtype=float)
position = heat * (len(ramp) - 1)
index = np.clip(position.astype(int), 0, len(ramp) - 2)
fraction = (position - index)[..., None]
colour = ramp[index] * (1 - fraction) + ramp[index + 1] * fraction
crust_colour = np.array([38, 18, 14], dtype=float) + 20 * noise(2048, 1024, 8, octaves=2)[..., None]
colour = np.where(dark[..., None], crust_colour, colour)
Image.fromarray(np.clip(colour, 0, 255).astype(np.uint8), "RGB").save(f"{out}/magma.png", optimize=True)
