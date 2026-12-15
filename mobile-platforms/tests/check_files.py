"""Checks every file a data dump points at: the mod in its __name__/ prefix is
one of those given, and, for a mod given with its directory, the file is there.
(The game's own data names a few files it doesn't ship, like console rumble
.bnvib files, so core and base are given by name only.)

--dump-data and --benchmark never load sprites or sounds, so a path into a mod
that isn't enabled (say __to-the-core__/ from Mobile Platforms on its own) or a
missing file only shows when the game starts with graphics.

Usage: check_files.py --dump data-raw-dump.json --mod name[=dir] [--mod ...]
"""
import argparse
import json
import os
import re
import sys

PATH = re.compile(r"^__([A-Za-z0-9_-]+?)__/(.+\.[A-Za-z0-9]+)$")


def strings(node):
    if isinstance(node, str):
        yield node
    elif isinstance(node, dict):
        for value in node.values():
            yield from strings(value)
    elif isinstance(node, list):
        for value in node:
            yield from strings(value)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--dump", required=True)
    parser.add_argument("--mod", action="append", default=[], metavar="NAME[=DIR]")
    args = parser.parse_args()
    mods = dict((m.split("=", 1) + [None])[:2] for m in args.mod)

    with open(args.dump) as f:
        dump = json.load(f)
    paths = {s for s in strings(dump) if PATH.match(s)}

    problems = []
    for path in sorted(paths):
        mod, rel = PATH.match(path).groups()
        if mod not in mods:
            problems.append(f"{path}: mod {mod} is not enabled")
        elif mods[mod] and not os.path.isfile(os.path.join(mods[mod], rel)):
            problems.append(f"{path}: no such file")
    if problems:
        print(f"{len(problems)} bad file paths of {len(paths)}:")
        for problem in problems:
            print("  " + problem)
        sys.exit(1)
    print(f"All {len(paths)} file paths resolve.")


if __name__ == "__main__":
    main()
