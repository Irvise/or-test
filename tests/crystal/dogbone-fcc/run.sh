#!/bin/bash
# Single-crystal GMSH dogbone pair: crystal [001] along the pull (no prop)
# vs crystal [111] along the pull (/PROP/TYPE6 + /SKEW/FIX), then the
# Schmid-ratio physics check. Uses the tet10 dogbone mesh from
# ../../dogbone/tet10 (regenerate with gmsh from dogbone.geo there).
SUITE="$(cd $(dirname "$0")/../../.. && pwd)"   # repo root (self-contained)
export MFRONT_BIN="${MFRONT_BIN:-/home/fernando/Build/tfel-build/mfront/src/mfront}"
export OPENRADIOSS_PATH="${OPENRADIOSS_PATH:-/home/fernando/Build/OpenRadioss}"
export ANIM_TO_VTK="${ANIM_TO_VTK:-$OPENRADIOSS_PATH/Tools/exec/anim_to_vtk_linux64_gf}"
R=$SUITE/run_test.sh
HERE="$(cd "$(dirname "$0")" && pwd)"

BEH=$HERE/../../../behaviours/MericCailletaudSingleCrystal.mfront
FAIL=0
for v in ax001 ax111; do
  echo "--- dogbone_$v ---"
  $R "$BEH" dogbone_${v}_0000.rad dogbone_${v}_0001.rad . > run_$v.log 2>&1
  [ $? -ne 0 ] && { echo "dogbone_$v FAILED"; tail -3 run_$v.log; FAIL=1; }
done
/usr/bin/python3 "$HERE/check.py"
[ $? -ne 0 ] && FAIL=1
exit $FAIL
