#!/bin/bash
SUITE="$(cd $(dirname "$0")/../../.. && pwd)"   # repo root (self-contained)
export MFRONT_BIN="${MFRONT_BIN:-/home/fernando/Build/tfel-build/mfront/src/mfront}"
export OPENRADIOSS_PATH="${OPENRADIOSS_PATH:-/home/fernando/Build/OpenRadioss}"
export ANIM_TO_VTK="${ANIM_TO_VTK:-$OPENRADIOSS_PATH/Tools/exec/anim_to_vtk_linux64_gf}"
# Compare mfront vs native decks for one case with a given behaviour.
# Usage: ./cmp_pair.sh <prefix> <behaviour.mfront>
declare -A E S CYC
P="$1"; B="$2"
R=$SUITE/run_test.sh
TOOL=$SUITE/tests/tools/mfrontrun.py
for side in mfront native; do
  rm -rf cw_$side && mkdir cw_$side && cd cw_$side
  cp ../${side}_${P}_0000.rad ${side}_0000.rad
  cp ../${side}_${P}_0001.rad ${side}_0001.rad
  timeout 280 $R "$B" ${side}_0000.rad ${side}_0001.rad . > run.log 2>&1
  if [ $? -ne 0 ]; then echo "$side FAILED"; tail -3 run.log; cd ..; exit 1; fi
  cd ..
done
timeout 120 $TOOL pair cw_mfront/mfront_0001.out cw_native/native_0001.out \
  cw_mfront mfront cw_native native
