#!/bin/bash
# SIGO-channel study: the incremental (old-stress-driven) orthotropic
# law vs the total-strain OrthoHooke on the rotating-frame shear deck.
# Gate: per-frame stress agreement 0.000% (both formulations must track
# exactly if the SIGO channel is consistent).
SUITE="$(cd "$HERE/../../.." && pwd)"   # repo root
export MFRONT_BIN="${MFRONT_BIN:-/home/fernando/Build/tfel-build/mfront/src/mfront}"
export OPENRADIOSS_PATH="${OPENRADIOSS_PATH:-/home/fernando/Build/OpenRadioss}"
export ANIM_TO_VTK="${ANIM_TO_VTK:-$OPENRADIOSS_PATH/Tools/exec/anim_to_vtk_linux64_gf}"
R=$SUITE/run_test.sh
HERE="$(cd "$(dirname "$0")" && pwd)"

BEH=$HERE/../../../../behaviours
FAIL=0
timeout 900 $R "$BEH/OrthoHooke.mfront" mf_0000.rad mf_0001.rad . > run_mf.log 2>&1
[ $? -ne 0 ] && { echo "total-strain side FAILED"; tail -3 run_mf.log; FAIL=1; }
timeout 900 $R "$BEH/OrthoHookeIncremental.mfront" inc_0000.rad inc_0001.rad . > run_inc.log 2>&1
[ $? -ne 0 ] && { echo "incremental side FAILED"; tail -3 run_inc.log; FAIL=1; }
[ $FAIL -ne 0 ] && exit 1
E1=$(grep -a "TOTAL NUMBER OF CYCLES" mf_0001.out | grep -oE '[0-9]+' | tail -1)
E2=$(grep -a "TOTAL NUMBER OF CYCLES" inc_0001.out | grep -oE '[0-9]+' | tail -1)
if [ "$E1" != "$E2" ]; then echo "SIGO CHECK FAILED (cycles $E1 vs $E2)"; exit 1; fi
OUT=$(/usr/bin/python3 "$HERE/../../../tools/mfrontrun.py" frames . inc . mf)
echo "$OUT"
echo "$OUT" | grep -q "max rel diff 0.000%" && echo "SIGO CHECK PASSED" || { echo "SIGO CHECK FAILED"; FAIL=1; }
exit $FAIL
