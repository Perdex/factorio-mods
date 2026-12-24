"""Run one of the Blender models in tools/blender/ headless.

Usage: python3 tools/blender_render.py <model> <output-dir> [model args...]
e.g.   python3 tools/blender_render.py floor_pipe src/graphics/entities

Finds Blender as $BLENDER, `blender` on the PATH, or the newest portable
build under ~/.local/opt/blender-*/. See tools/blender/README.md.
"""
import glob
import os
import shutil
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
MODELS = os.path.join(HERE, "blender")


def find_blender():
    found = os.environ.get("BLENDER") or shutil.which("blender")
    if found:
        return found
    builds = sorted(glob.glob(os.path.expanduser("~/.local/opt/blender-*/blender")))
    if builds:
        return builds[-1]
    sys.exit("Blender not found: install it (pacman -S blender) or set BLENDER=/path/to/blender")


def main():
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    model, out, *rest = sys.argv[1:]
    script = os.path.join(MODELS, model + ".py")
    if not os.path.exists(script):
        sys.exit(f"no model {script}")
    os.makedirs(out, exist_ok=True)
    command = [find_blender(), "--background", "--factory-startup", "--python-exit-code", "1",
               "--python-expr", f"import sys; sys.path.insert(0, {MODELS!r})",
               "--python", script, "--", os.path.abspath(out), *rest]
    result = subprocess.run(command, capture_output=True, text=True)
    for line in result.stdout.splitlines():
        # Blender's own chatter (render progress, "Saved:") is dropped; what
        # the model prints, and errors, are kept.
        if not line.startswith(("Fra:", "Blender ", "Read ", "Color management")) and "| " not in line[:30]:
            print(line)
    if result.returncode:
        sys.stderr.write(result.stderr)
        sys.exit(result.returncode)


if __name__ == "__main__":
    main()
