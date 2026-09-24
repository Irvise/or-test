#!/bin/bash
# LAW36 vs MFront-twin comparison on the tet4 dogbone (Phase: damage
# completeness):
#   native : /MAT/LAW36 (PLAS_TAB), rate-less damage configuration
#   twin   : the MFront Law36Twin (von Mises + closed-form hardening,
#            the yield degraded linearly by the largest principal total
#            strain, erosion via the Broken glossary)
# Pull: 3 mm in 10 ms (quasi-static; faster pulls ring the free-standing
# tet4 mesh and the comparison becomes phase-dependent - see README).
# Gates: identical cycles + erosion counts; the mid-gauge stress within
# 2% per frame (check.py).
SUITE="$(cd $(dirname "$0")/../../.. && pwd)"   # repo root (self-contained)
export MFRONT_BIN="${MFRONT_BIN:-/home/fernando/Build/tfel-build/mfront/src/mfront}"
export OPENRADIOSS_PATH="${OPENRADIOSS_PATH:-/home/fernando/Build/OpenRadioss}"
export ANIM_TO_VTK="${ANIM_TO_VTK:-$OPENRADIOSS_PATH/Tools/exec/anim_to_vtk_linux64_gf}"
R=$SUITE/run_test.sh
HERE="$(cd "$(dirname "$0")" && pwd)"

export OPENRADIOSS_PATH="${OPENRADIOSS_PATH:-/home/fernando/Build/OpenRadioss}"
export RAD_CFG_PATH="$OPENRADIOSS_PATH/hm_cfg_files"
export LD_LIBRARY_PATH="$OPENRADIOSS_PATH/extlib/h3d/lib/linux64:$OPENRADIOSS_PATH/extlib/hm_reader/linux64/:${LD_LIBRARY_PATH:-}"
FAIL=0

echo "--- native LAW36 ---"
timeout 300 $OPENRADIOSS_PATH/exec/starter_linux64_gf -i law36_0000.rad -np 1 \
  > s36.log 2>&1
[ -f law36_0000_0001.rst ] || { echo "law36 starter FAILED"; tail -3 s36.log; exit 1; }
timeout 1800 $OPENRADIOSS_PATH/exec/engine_linux64_gf -nt 8 -i law36_0001.rad \
  > e36.log 2>&1
[ $? -ne 0 ] && { echo "law36 engine FAILED"; tail -3 e36.log; FAIL=1; }

echo "--- MFront twin ---"
timeout 1200 $R "$HERE/../../../behaviours/Law36Twin.mfront" \
  twin_0000.rad twin_0001.rad . > run_twin.log 2>&1
[ $? -ne 0 ] && { echo "twin FAILED"; tail -3 run_twin.log; FAIL=1; }

/usr/bin/python3 "$HERE/check.py" || FAIL=1
exit $FAIL