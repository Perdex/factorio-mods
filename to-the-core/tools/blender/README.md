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
- `surface()` is the finer material for new models: fine grain and bump
  well under a pixel (they average into a smooth sheen), mottling and stains
  well over many pixels, worn edges (a Bevel node) and grime in crevices
  (ambient occlusion). `material()`'s grain sits at a pixel or two and comes
  out as speckle at 64 px a tile. The grinders use it.
- `icon_of()` renders an icon of the working part alone, filling the frame:
  a base or a chimney, which would shrink it, left out by name.

## Checking a look

`floor_pipe.py ... calibrate [name=value ...]` renders a lying pipe in the
same frame as the base game's `pipe-straight-horizontal.png`, to compare.
`name=value` pairs override the light (e.g. `sun_strength=6 key=-0.3,-0.3,1`)
or the metal colour (`metal=r,g,b`) for a try.

## render3d models render here too

The `tools/*_gfx.py` scripts still build their models with `tools/render3d.py`,
but its `render()` and `shadow()` now hand the scene to Blender
(`render3d_scene.py`): the triangles become one mesh, with corners shared,
smooth where render3d gave corner normals, and render3d's colours. So every
script works as before, with the same command lines and outputs, and gains
real shadows, occlusion and anti-aliasing. `RENDER3D_BACKEND=numpy` renders
the old way instead, to compare against.

There are two looks, picked by what the scene is made of:

- Plain colours use render3d's own lighting numbers (a sky of 0.55 all
  round, the west sun 0.6 at full facing). It's worked out on the sRGB values,
  as render3d did, with Raw colour management, so colours tuned for render3d
  come out the same. Freestyle draws the outlines render3d drew where parts
  stand in front of each other: 1 px at 60% black.
- Scenes in `render3d.Material` (the pipe look, `pipe_parts.py`) get
  `BASE_LIGHT` and a Principled surface from the material's shine and grain.

A shadow is the sun's alone, blurred half as much as render3d's, since the
sun's own soft edge does the rest.

## Moving a model over from render3d

To do more than the bridge allows (bevels, textures, real materials), port
the scene's parts to `factorio.py`'s helpers (`box`, `cylinder`, `ring_of`, or
any bpy/bmesh geometry). Keep its frame sizes so the prototype only changes
its filenames, then compare the old and new sprites in place.
