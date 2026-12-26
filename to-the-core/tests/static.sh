#!/usr/bin/env bash
# Static checks on the mod's prototypes, without running a game. Dumps the
# prototypes with and without the mod, then reports:
# - every name or description that would show as an unknown key
#   (tests/check_locale.py);
# - every sprite or sound path that names a missing mod or file
#   (mobile-platforms/tests/check_files.py);
# - every recipe that unlocks before its ingredients can be had
#   (tests/check_unlocks.py), and every milestone technology whose goal
#   needs a technology it doesn't have as a prerequisite;
# - any change to the recipes, technologies, items and buildings' numbers
#   since tests/prototypes.txt was recorded (mobile-platforms/tests/snapshot.py).
# Uses its own write-data directories, so the normal Factorio profile is
# untouched.
#
# Usage: tests/static.sh [--update]   (FACTORIO_BIN overrides the game binary)
#   --update: record the prototypes as they are now, after changing them on
#   purpose; `git diff tests/prototypes.txt` shows what changed.
set -euo pipefail
update=()
if [ "${1:-}" = "--update" ]; then update=(--update); fi
factorio="${FACTORIO_BIN:-/mnt/games/SteamLibrary/steamapps/common/Factorio/bin/x64/factorio}"
game_data="$(cd "$(dirname "$factorio")/../../data" && pwd)"
v1="$(cd "$(dirname "$0")/.." && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

# dump <dir> <to-the-core enabled: true|false>
dump() {
  mkdir -p "$1/mods" "$1/write"
  ln -s "$v1/src" "$1/mods/to-the-core"
  ln -s "$v1/../mobile-platforms/src" "$1/mods/mobile-platforms"
  cat > "$1/mods/mod-list.json" <<JSON
{"mods":[{"name":"base","enabled":true},{"name":"mobile-platforms","enabled":$2},{"name":"to-the-core","enabled":$2},
{"name":"space-age","enabled":false},{"name":"quality","enabled":false},{"name":"elevated-rails","enabled":false},{"name":"recycler","enabled":false}]}
JSON
  printf '[path]\nread-data=__PATH__system-read-data__\nwrite-data=%s\n' "$1/write" > "$1/config.ini"
  "$factorio" -c "$1/config.ini" --mod-directory "$1/mods" --disable-audio --dump-data > "$1/log.txt" 2>&1 \
    || { cat "$1/log.txt"; exit 1; }
}
dump "$work/mod" true
dump "$work/base" false

status=0
lua "$v1/tests/locale_keys.lua" "$v1/src" > "$work/runtime-keys.txt"
python3 -I "$v1/tests/check_locale.py" \
  --dump "$work/mod/write/script-output/data-raw-dump.json" \
  --baseline "$work/base/write/script-output/data-raw-dump.json" \
  --base-locale "$game_data/core/locale/en/core.cfg" "$game_data/base/locale/en/base.cfg" \
  --mod-locale "$v1"/src/locale/en/*.cfg "$v1"/../mobile-platforms/src/locale/en/*.cfg \
  --sources "$v1/src" \
  --runtime-keys "$work/runtime-keys.txt" || status=1

# Sprites and sounds aren't loaded headless: every path must name an enabled
# mod, and the files of these two must be there (not, say, an icon that moved
# from here to mobile-platforms).
python3 -I "$v1/../mobile-platforms/tests/check_files.py" \
  --dump "$work/mod/write/script-output/data-raw-dump.json" \
  --mod core --mod base --mod to-the-core="$v1/src" \
  --mod mobile-platforms="$v1/../mobile-platforms/src" || status=1

lua "$v1/tests/progression_export.lua" "$v1/src" > "$work/config.json"
python3 -I "$v1/tests/check_unlocks.py" \
  --dump "$work/mod/write/script-output/data-raw-dump.json" \
  --config "$work/config.json" || status=1

python3 -I "$v1/../mobile-platforms/tests/snapshot.py" \
  --dump "$work/mod/write/script-output/data-raw-dump.json" \
  --baseline "$work/base/write/script-output/data-raw-dump.json" \
  --snapshot "$v1/tests/prototypes.txt" "${update[@]}" || status=1
exit "$status"
