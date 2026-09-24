#!/bin/bash
# MTest replay validation: rebuild the reference laws via the generic
# interface and replay the committed high-precision Radioss histories
# (tests/mtest-replay/*.json) through them, comparing the stress
# history against the values the engine fed back into the element.
#
# Usage: ./check_replay.sh
#
# The timelines were captured with capture.sh (MFRONT_OR_DEBUG dumps,
# parsed by parse_debug.py). Per-law tolerances: crystal/olh/hcp are
# machine precision; bcc carries one 3.65e-8 outlier at the transition
# into sub-stepping; huang rings through a stiff stress reversal (the
# engine's own explicit response oscillates there) and matches to
# <=6.7e-3 relative per component (<=0.05% of the local swing) with
# machine precision on every other segment — see README.md.
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
SUITE="$(cd "$HERE/.." && pwd)"   # repo root
export MFRONT_BIN="${MFRONT_BIN:-/home/fernando/Build/tfel-build/mfront/src/mfront}"
export OPENRADIOSS_PATH="${OPENRADIOSS_PATH:-/home/fernando/Build/OpenRadioss}"
export ANIM_TO_VTK="${ANIM_TO_VTK:-$OPENRADIOSS_PATH/Tools/exec/anim_to_vtk_linux64_gf}"

PY="${PY:-/usr/bin/python3}"
MFRONT_BIN="${MFRONT_BIN:-/home/fernando/Build/tfel-build/mfront/src/mfront}"
BEH="$HERE/../../behaviours"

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

compare() {  # name, replay-script, timeline, output-file, tolerance
  ( cd "$HERE" && $PY "$HERE/$2" "$HERE/$3" "$HERE/$4" > "$1.log" 2>&1 )
  if [ $? -ne 0 ] || [ ! -f "$HERE/$4" ]; then
    echo "$1 REPLAY FAILED"; tail -4 "$HERE/$1.log"; exit 1
  fi
  local rc
  rc=$($PY "$HERE/compare.py" "$HERE/$3" "$HERE/$4" "$5")
  echo "$1 $rc"
  [ "${rc%% *}" = "PASS" ]
}

build_generic crystal MericCailletaudSingleCrystal.mfront || exit 1
crystal_lib=$(cd wk_crystal && pwd)/src/libBehaviour.so
build_generic olh OrthotropicLinearHardeningOpenRadioss.mfront || exit 1
olh_lib=$(cd wk_olh && pwd)/src/libBehaviour.so
build_generic bcc MericCailletaudBCCSingleCrystal.mfront || exit 1
bcc_lib=$(cd wk_bcc && pwd)/src/libBehaviour.so
build_generic hcp MericCailletaudHCPSingleCrystal.mfront || exit 1
hcp_lib=$(cd wk_hcp && pwd)/src/libBehaviour.so
build_generic huang HuangSingleCrystal.mfront || exit 1
huang_lib=$(cd wk_huang && pwd)/src/libBehaviour.so

rc=0
GENERIC_LIB=$crystal_lib compare crystal replay_crystal.py \
  radioss_timeline_hp.json mtest_out_hp.dat 1e-8 || rc=1
GENERIC_LIB=$olh_lib compare olh replay_olh.py \
  olh_timeline.json olh_mtest.dat 1e-8 || rc=1
GENERIC_LIB=$bcc_lib BEHAVIOUR_NAME=MericCailletaudBCCFiniteStrainSingleCrystalViscoPlasticity \
  compare bcc replay.py bcc_timeline.json bcc_mtest.dat 1e-7 || rc=1
GENERIC_LIB=$hcp_lib BEHAVIOUR_NAME=MericCailletaudHCPFiniteStrainSingleCrystalViscoPlasticity \
  compare hcp replay.py hcp_timeline.json hcp_mtest.dat 1e-8 || rc=1
GENERIC_LIB=$huang_lib BEHAVIOUR_NAME=HuangFiniteStrainSingleCrystalViscoPlasticity \
  compare huang replay.py huang_timeline.json huang_mtest.dat 1e-2 || rc=1
exit $rc