#!/usr/bin/env bash
# Every test suite of both mods, in order; exits 1 if any of them fails.
# FACTORIO_BIN overrides the game binary for all of them.
here="$(cd "$(dirname "$0")" && pwd)"
status=0
for suite in to-the-core/tests/static.sh to-the-core/tests/run.sh mobile-platforms/tests/run.sh; do
  echo "== $suite"
  "$here/$suite" || { status=1; echo "== $suite FAILED"; }
done
exit "$status"
