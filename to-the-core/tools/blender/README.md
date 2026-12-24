# Blender sprite pipeline

Models here are Python scripts run inside Blender (headless, Cycles). They
build the model from code, so every sprite is reproducible from the repo, and
render it with real lighting, reflections and shadows.

```
python3 tools/blender_render.py <model> <output-dir> [args]
python3 tools/blender_render.py floor_pipe src/graphics/entities
```

Blender is found as `$BLENDER`, `blender` on the PATH, or the newest portable
build in `~/.local/opt/blender-*/` (unpacked from download.blender.org; no
install needed). Developed with 5.3.1.

## Conventions (`factorio.py`)

They're the same as `tools/render3d.py`, so sprites from either pipeline sit
side by side:

- Positions in tiles, x east, **y south**, z up; (0, 0, 0) on the ground at
  the middle of the footprint. `to_blender` flips y for Blender.
- 64 px a tile (`scale = 0.5` in the prototype). A frame is `width` x `height`
  tiles, with the footprint's middle `ground` tiles down from its top, so its
  prototype `shift` is `{0, height / 2 - ground}`.
- The game's oblique camera: a ground tile is a square on screen, and height
  moves things `RISE` (0.7) tiles up the screen per tile. This is an
  orthographic camera tilted atan(0.7), with non-square pixels stretching the
  picture back up and down, so it matches pixel for pixel.
- Light: `BASE_LIGHT` is fitted to the base game's pipes. It has a key light
  almost overhead and a low fill from the west for upright walls, which
  together shade the sprite. The game's sun, in the west, casts the shadow
  layer: `shadow()` renders the model's shadow on a shadow catcher, black with
  its darkness in the alpha (`draw_as_shadow = true`).
- Colours are plain sRGB 0-255 through `material()`, a Principled surface
  with optional grain, rust blotches and bump. The view transform is Standard,
  so a colour comes out as given, lit.

## Checking a look

`floor_pipe.py ... calibrate [name=value ...]` renders a lying pipe in the
same frame as the base game's `pipe-straight-horizontal.png`, to compare.
`name=value` pairs override the light (e.g. `sun_strength=6 key=-0.3,-0.3,1`)
or the metal colour (`metal=r,g,b`) for a try.

## Moving a model over from render3d

Port the scene's parts to `factorio.py`'s helpers (`box`, `cylinder`,
`ring_of`, or any bpy/bmesh geometry), keeping its frame sizes so the
prototype only changes its filenames, then compare the old and new sprites in
place. Models still on render3d: everything else in `tools/*_gfx.py`.
