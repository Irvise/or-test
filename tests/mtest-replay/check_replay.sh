#!/bin/bash
# MTest replay validation: rebuild the reference laws via the generic
# interface and replay the committed high-precision Radioss histories
# (tests/mtest-replay/*.json) through them, comparing the stress
# history against the values the engine fed back into the element.
#
# Usage: ./check_replay.sh            # tolerance 1e-8 (machine precision)
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
PY="${PY:-/usr/bin/python3.13}"
MFRONT_BIN="${MFRONT_BIN:-/home/fernando/Build/tfel-build/mfront/src/mfront}"
BEH="$HERE/../../behaviours"
TOL=1e-8

build_generic() {  # name, behaviour
  rm -rf "wk_$1"
  mkdir "wk_$1"
  ( cd "wk_$1" && timeout 280 $MFRONT_BIN --obuild --interface=generic \
      "$BEH/$2" > build.log 2>&1 )
  if [ ! -f "wk_$1/src/libBehaviour.so" ]; then
    echo "$1 GENERIC BUILD FAILED"; tail -3 "wk_$1/build.log"; exit 1
  fi
  echo "GENERIC_LIB=$(cd "wk_$1" && pwd)/src/libBehaviour.so"
}

compare() {  # name, replay-script, timeline, output-file
  ( cd "$HERE" && $PY "$HERE/$2" "$HERE/$3" > "$1.log" 2>&1 )
  if [ $? -ne 0 ] || [ ! -f "$HERE/$4" ]; then
    echo "$1 REPLAY FAILED"; tail -4 "$HERE/$1.log"; exit 1
  fi
  local rc
  rc=$($PY "$HERE/compare.py" "$HERE/$3" "$HERE/$4" "$TOL")
  echo "$1 $rc"
  [ "${rc%% *}" = "PASS" ]
}

build_generic crystal MericCailletaudSingleCrystal.mfront || exit 1
crystal_lib=$(cd wk_crystal && pwd)/src/libBehaviour.so
build_generic olh OrthotropicLinearHardeningOpenRadioss.mfront || exit 1
olh_lib=$(cd wk_olh && pwd)/src/libBehaviour.so

rc=0
GENERIC_LIB=$crystal_lib compare crystal replay_crystal.py \
  radioss_timeline_hp.json mtest_out_hp.dat || rc=1
GENERIC_LIB=$olh_lib compare olh replay_olh.py \
  olh_timeline.json olh_mtest.dat || rc=1
exit $rc
