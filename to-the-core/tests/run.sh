#!/usr/bin/env bash
# Headless engine test: creates a map with to-the-core (and mobile-platforms,
# which it needs) plus the ttc-test mod,
# runs it with --benchmark and prints the test's "TTC" log lines and errors,
# then sums the checks up (mobile-platforms/tests/checks.py): exits 1 on a
# FAIL, a recorded check that didn't run, or a scenario that didn't finish.
# Uses its own write-data directory, so the normal Factorio profile is untouched.
#
# Usage: tests/run.sh [--accept] [ticks]   (FACTORIO_BIN overrides the game binary)
#   --accept: record this run's checks in tests/checks.txt even if some of the
#   recorded ones are gone (after removing or renaming checks on purpose).
set -euo pipefail
accept=()
if [ "${1:-}" = "--accept" ]; then accept=(--accept); shift; fi
ticks="${1:-21500}"
factorio="${FACTORIO_BIN:-/mnt/games/SteamLibrary/steamapps/common/Factorio/bin/x64/factorio}"
v1="$(cd "$(dirname "$0")/.." && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

mkdir -p "$work/mods" "$work/write"
ln -s "$v1/src" "$work/mods/to-the-core"
ln -s "$v1/../mobile-platforms/src" "$work/mods/mobile-platforms"
ln -s "$v1/tests/ttc-test" "$work/mods/ttc-test"
cat > "$work/mods/mod-list.json" <<JSON
{"mods":[{"name":"base","enabled":true},{"name":"mobile-platforms","enabled":true},{"name":"to-the-core","enabled":true},{"name":"ttc-test","enabled":true},
{"name":"space-age","enabled":false},{"name":"quality","enabled":false},{"name":"elevated-rails","enabled":false},{"name":"recycler","enabled":false}]}
JSON
printf '[path]\nread-data=__PATH__system-read-data__\nwrite-data=%s\n' "$work/write" > "$work/config.ini"

run() { "$factorio" -c "$work/config.ini" --mod-directory "$work/mods" --disable-audio "$@" 2>&1; }
run --create "$work/test.zip" | grep -iA6 "error" && exit 1
run --benchmark "$work/test.zip" --benchmark-ticks "$ticks" \
  | grep -iE "TTC|error|traceback|__.*\.lua" | sed 's/.*Script @__ttc-test__\/control.lua:[0-9]*: //'
python3 -I "$v1/../mobile-platforms/tests/checks.py" --results "$work/write/script-output/ttc-checks.txt" \
  --expected "$v1/tests/checks.txt" "${accept[@]}"
