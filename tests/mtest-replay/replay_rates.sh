#!/bin/bash
OR_TEST_ROOT="${OR_TEST_ROOT:-$(git -C "$(dirname "${BASH_SOURCE[0]}")" rev-parse --show-toplevel 2>/dev/null)}"
if [ -z "$OR_TEST_ROOT" ]; then
    echo "or_test: cannot locate the repository root; run from a git checkout" >&2
    return 1 2>/dev/null || exit 1
fi
. "$OR_TEST_ROOT/tests/lib/env.sh"
or_require_mfront || exit 1
if ! "$PYTHON" -c 'import mtest; mtest.MTest' >/dev/null 2>&1; then
  echo "replay_rates requires the Python mtest module" >&2
  exit 1
fi
# MTest replay cross-check for the crystal-rates sweep: capture the exact
# per-call law history of the r50 (50/s) and r5e2 (500/s) engine runs and
# replay it in MTest with the generic-interface build of the same law.
#
# Purpose: prove the rate dependence measured by crystal-rates (monotone
# same-strain hardening 50/s -> 500/s) is the LAW's physics, not an
# interface artifact — MTest reproduces the engine stress history at
# machine precision at both rate extremes.
#
# Usage: ./replay_rates.sh   (from anywhere; slow: two engine runs +
#        two MTest replays; intended for FULL=1 runs)
#
# The law, behaviour class and tolerance come from laws_table.sh (the
# single source of truth shared with check_replay.sh).
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
PY="${PY:-$PYTHON}"
DECKS="$HERE/../single-element/crystal-rates"
FAIL=0

. "$HERE/laws_table.sh"
BEH="$HERE/../../behaviours/$(row_beh crystal)"
CLS="$(row_class crystal)"
TOL="$(row_tol crystal)"

# generic-interface build of the crystal law (shared with check_replay)
if [ ! -f "$HERE/wk_crystal/src/libBehaviour.so" ]; then
  rm -rf "$HERE/wk_crystal" && mkdir "$HERE/wk_crystal"
  ( cd "$HERE/wk_crystal" && timeout 280 "$MFRONT_BIN" --obuild \
      --interface=generic "$BEH" > build.log 2>&1 )
  [ -f "$HERE/wk_crystal/src/libBehaviour.so" ] \
    || { echo "rates-replay GENERIC BUILD FAILED"; exit 1; }
fi
export GENERIC_LIB="$HERE/wk_crystal/src/libBehaviour.so"

for rate in r50 r5e2; do
  wk=$(mktemp -d "${TMPDIR:-/tmp}/or_rates_replay_XXXXXX")
  trap 'rm -rf "$wk"' EXIT
  cp "$DECKS/crystal_${rate}_0000.rad" "$DECKS/crystal_${rate}_0001.rad" "$wk/"
  ( cd "$wk" && timeout 1200 bash "$HERE/capture.sh" "$BEH" \
      "crystal_${rate}_0000.rad" "crystal_${rate}_0001.rad" \
      "$wk/${rate}_timeline.json" > "$wk/capture.log" 2>&1 )
  if [ ! -f "$wk/${rate}_timeline.json" ]; then
    echo "$rate CAPTURE FAILED"; tail -3 "$wk/capture.log"
    FAIL=1; rm -rf "$wk"; continue
  fi
  ( cd "$wk" && GENERIC_LIB="$GENERIC_LIB" BEHAVIOUR_NAME="$CLS" \
      $PY "$HERE/replay.py" "$wk/${rate}_timeline.json" \
      "$wk/mtest_out.dat" > "$wk/replay.log" 2>&1 )
  if [ ! -f "$wk/mtest_out.dat" ]; then
    echo "$rate REPLAY FAILED"; tail -3 "$wk/replay.log"
    FAIL=1; rm -rf "$wk"; continue
  fi
  rc=$($PY "$HERE/compare.py" "$wk/${rate}_timeline.json" \
        "$wk/mtest_out.dat" "$TOL")
  echo "$rate $rc"
  [ "${rc%% *}" = "PASS" ] || FAIL=1
  rm -rf "$wk"
done
exit $FAIL
