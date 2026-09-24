#!/bin/bash
# MTest replay cross-check for the crystal-rates sweep: capture the exact
# per-call law history of the r50 (50/s) and r5e2 (500/s) engine runs and
# replay it in MTest with the generic-interface build of the same law.
#
# Purpose: prove the rate dependence measured by crystal-rates (monotone
# same-strain hardening 50/s -> 500/s) is the LAW's physics, not an
# interface artifact — MTest reproduces the engine stress history at
# machine precision (~4e-10 relative) at both rate extremes.
#
# Usage: ./replay_rates.sh   (from anywhere; slow: two engine runs +
#        two MTest replays; intended for FULL=1 runs)
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
SUITE="$(cd "$HERE/.." && pwd)"   # repo root
export MFRONT_BIN="${MFRONT_BIN:-/home/fernando/Build/tfel-build/mfront/src/mfront}"
export OPENRADIOSS_PATH="${OPENRADIOSS_PATH:-/home/fernando/Build/OpenRadioss}"
export ANIM_TO_VTK="${ANIM_TO_VTK:-$OPENRADIOSS_PATH/Tools/exec/anim_to_vtk_linux64_gf}"

PY="${PY:-/usr/bin/python3}"
MFRONT_BIN="${MFRONT_BIN:-/home/fernando/Build/tfel-build/mfront/src/mfront}"
BEH="$HERE/../../behaviours/MericCailletaudSingleCrystal.mfront"
DECKS="$HERE/../single-element/crystal-rates"
TOL=1e-6
FAIL=0

# generic-interface build of the crystal law (reused across replays)
if [ ! -f "$HERE/wk_crystal/src/libBehaviour.so" ]; then
  rm -rf "$HERE/wk_crystal" && mkdir "$HERE/wk_crystal"
  ( cd "$HERE/wk_crystal" && timeout 280 "$MFRONT_BIN" --obuild \
      --interface=generic "$BEH" > build.log 2>&1 )
  [ -f "$HERE/wk_crystal/src/libBehaviour.so" ] \
    || { echo "rates-replay GENERIC BUILD FAILED"; exit 1; }
fi
export GENERIC_LIB="$HERE/wk_crystal/src/libBehaviour.so"

for rate in r50 r5e2; do
  wk=$(mktemp -d /tmp/opencode/rates_replay_XXXX)
  cp "$DECKS/crystal_${rate}_0000.rad" "$DECKS/crystal_${rate}_0001.rad" "$wk/"
  ( cd "$DECKS" && timeout 1200 bash "$HERE/capture.sh" \
      "$BEH" "crystal_${rate}_0000.rad" "crystal_${rate}_0001.rad" \
      "$wk/${rate}_timeline.json" > "$wk/capture.log" 2>&1 )
  if [ ! -f "$wk/${rate}_timeline.json" ]; then
    echo "$rate CAPTURE FAILED"; tail -3 "$wk/capture.log"; FAIL=1; continue
  fi
  ( cd "$wk" && $PY "$HERE/replay_crystal.py" "$wk/${rate}_timeline.json" \
      > "$wk/replay.log" 2>&1 )
  # replay_crystal.py writes mtest_out_hp.dat (hardcoded output name)
  if [ ! -f "$wk/mtest_out_hp.dat" ]; then
    echo "$rate REPLAY FAILED"; tail -3 "$wk/replay.log"; FAIL=1; continue
  fi
  rc=$($PY "$HERE/compare.py" "$wk/${rate}_timeline.json" \
        "$wk/mtest_out_hp.dat" "$TOL")
  echo "$rate $rc"
  [ "${rc%% *}" = "PASS" ] || FAIL=1
  rm -rf "$wk"
done
exit $FAIL
