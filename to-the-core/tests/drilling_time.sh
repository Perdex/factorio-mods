#!/usr/bin/env bash
# How long each floor takes with a reference mining operation
# (tests/drilling_time.py): dumps the prototypes with the mod, exports the
# floor and bore config, and works out each stage's time from the bores'
# rates and what the stage has to make.
#
# Usage: tests/drilling_time.sh [--keep-dump DIR] [--verbose] [--color auto|always|never]
#   (FACTORIO_BIN overrides the game binary)
ESTIMATE=drilling_time.py exec "$(dirname "$0")/pollution_estimate.sh" "$@"
