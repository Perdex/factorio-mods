#!/usr/bin/env bash
# Rough estimate of the pollution made underground on the way to each floor
# (tests/pollution_estimate.py). Dumps the prototypes with the mod, exports
# the floor and bore config, and works out pollution from the machines'
# emissions and the playthrough assumed in the Python script's SCENARIO.
# Uses its own write-data directory, so the normal Factorio profile is
# untouched.
#
# Usage: tests/pollution_estimate.sh [--keep-dump DIR] [extra args for the .py]
#   (FACTORIO_BIN overrides the game binary; ESTIMATE runs another script in
#   tests/ on the same dump and config, e.g. tests/drilling_time.sh)
set -euo pipefail
factorio="${FACTORIO_BIN:-/mnt/games/SteamLibrary/steamapps/common/Factorio/bin/x64/factorio}"
v1="$(cd "$(dirname "$0")/.." && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
keep=""
if [ "${1:-}" = "--keep-dump" ]; then
  keep="$2"
  shift 2
fi

mkdir -p "$work/mods" "$work/write"
ln -s "$v1/src" "$work/mods/to-the-core"
ln -s "$v1/../mobile-platforms/src" "$work/mods/mobile-platforms"
cat > "$work/mods/mod-list.json" <<JSON
{"mods":[{"name":"base","enabled":true},{"name":"mobile-platforms","enabled":true},{"name":"to-the-core","enabled":true},
{"name":"space-age","enabled":false},{"name":"quality","enabled":false},{"name":"elevated-rails","enabled":false},{"name":"recycler","enabled":false}]}
JSON
printf '[path]\nread-data=__PATH__system-read-data__\nwrite-data=%s\n' "$work/write" > "$work/config.ini"
"$factorio" -c "$work/config.ini" --mod-directory "$work/mods" --disable-audio --dump-data > "$work/log.txt" 2>&1 \
  || { cat "$work/log.txt"; exit 1; }
dump="$work/write/script-output/data-raw-dump.json"
if [ -n "$keep" ]; then
  mkdir -p "$keep"
  cp "$dump" "$keep/"
fi

lua "$v1/tests/progression_export.lua" "$v1/src" > "$work/config.json"
python3 -I "$v1/tests/${ESTIMATE:-pollution_estimate.py}" --dump "$dump" --config "$work/config.json" "$@"
