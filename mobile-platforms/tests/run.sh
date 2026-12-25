#!/usr/bin/env bash
# Mobile Platforms on its own, with only the base game: loads it, checks every
# sprite and sound path is in this mod or the game, checks its names and
# descriptions have their locale keys, and runs a short map with the
# mp-test mod (a push, a turn, a builder's settings through a blueprint, a
# deconstructor taking buildings apart).
# Uses its own write-data directory; the normal Factorio profile is untouched.
#
# Sums the checks up at the end (tests/checks.py): exits 1 on a FAIL, a
# recorded check that didn't run, or a scenario that didn't finish.
#
# Usage: tests/run.sh [--accept]   (FACTORIO_BIN overrides the game binary)
#   --accept: record this run's checks in tests/checks.txt even if some of the
#   recorded ones are gone (after removing or renaming checks on purpose), and
#   the prototypes in tests/prototypes.txt after changing them on purpose.
set -euo pipefail
accept=() update=()
if [ "${1:-}" = "--accept" ]; then accept=(--accept); update=(--update); fi
factorio="${FACTORIO_BIN:-/mnt/games/SteamLibrary/steamapps/common/Factorio/bin/x64/factorio}"
game_data="$(cd "$(dirname "$factorio")/../../data" && pwd)"
here="$(cd "$(dirname "$0")/.." && pwd)"
ttc_tests="$here/../to-the-core/tests"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

# setup <dir> <mobile-platforms enabled: true|false> <with mp-test: true|false>
setup() {
  mkdir -p "$1/mods" "$1/write"
  ln -s "$here/src" "$1/mods/mobile-platforms"
  ln -s "$here/tests/mp-test" "$1/mods/mp-test"
  cat > "$1/mods/mod-list.json" <<JSON
{"mods":[{"name":"base","enabled":true},{"name":"mobile-platforms","enabled":$2},{"name":"mp-test","enabled":$3},
{"name":"space-age","enabled":false},{"name":"quality","enabled":false},{"name":"elevated-rails","enabled":false},{"name":"recycler","enabled":false}]}
JSON
  printf '[path]\nread-data=__PATH__system-read-data__\nwrite-data=%s\n' "$1/write" > "$1/config.ini"
}
run() { "$factorio" -c "$1/config.ini" --mod-directory "$1/mods" --disable-audio "${@:2}" 2>&1; }

setup "$work/mod" true false
setup "$work/base" false false
run "$work/mod" --dump-data > "$work/mod/log.txt" || { cat "$work/mod/log.txt"; exit 1; }
run "$work/base" --dump-data > "$work/base/log.txt" || { cat "$work/base/log.txt"; exit 1; }
# Sprites and sounds aren't loaded headless: check each path names a mod that's
# enabled here (not To the Core) and this mod's own files are there.
python3 -I "$here/tests/check_files.py" \
  --dump "$work/mod/write/script-output/data-raw-dump.json" \
  --mod core --mod base --mod mobile-platforms="$here/src"
: > "$work/no-keys.txt"
python3 -I "$ttc_tests/check_locale.py" \
  --dump "$work/mod/write/script-output/data-raw-dump.json" \
  --baseline "$work/base/write/script-output/data-raw-dump.json" \
  --base-locale "$game_data/core/locale/en/core.cfg" "$game_data/base/locale/en/base.cfg" \
  --mod-locale "$here"/src/locale/en/*.cfg \
  --sources "$here/src" \
  --runtime-keys "$work/no-keys.txt" \
  --status-section mobile-platforms-status
# Any change to its recipes, technologies, items and buildings' numbers since
# tests/prototypes.txt was recorded.
python3 -I "$here/tests/snapshot.py" \
  --dump "$work/mod/write/script-output/data-raw-dump.json" \
  --baseline "$work/base/write/script-output/data-raw-dump.json" \
  --snapshot "$here/tests/prototypes.txt" "${update[@]}"

setup "$work/game" true true
run "$work/game" --create "$work/test.zip" | grep -iA6 "error" && exit 1
run "$work/game" --benchmark "$work/test.zip" --benchmark-ticks 1500 | grep -iE "MP |error|traceback|__.*\.lua" \
  | sed 's/.*Script @__mp-test__\/control.lua:[0-9]*: //'
python3 -I "$here/tests/checks.py" --results "$work/game/write/script-output/mp-checks.txt" \
  --expected "$here/tests/checks.txt" "${accept[@]}"
