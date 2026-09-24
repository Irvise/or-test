#!/bin/bash
# implicit-vs-rk: the implicit Newton JC law (JohnsonCook-500) vs the
# explicit RungeKutta JC law (JCRK-500) on the SAME stiff viscoplasticity
# deck (dp0=5e4 >> dt).
# DOCUMENTED RESULT (AGENTS.md): the implicit Newton SURVIVES; the
# explicit rk2 DIVERGES - aborting CLEANLY with the wrapper's
# DivergenceException diagnostic. The gate asserts exactly that pair.
SUITE="$(cd $(dirname "$0")/../../.. && pwd)"   # repo root (self-contained)
export MFRONT_BIN="${MFRONT_BIN:-/home/fernando/Build/tfel-build/mfront/src/mfront}"
export OPENRADIOSS_PATH="${OPENRADIOSS_PATH:-/home/fernando/Build/OpenRadioss}"
export ANIM_TO_VTK="${ANIM_TO_VTK:-$OPENRADIOSS_PATH/Tools/exec/anim_to_vtk_linux64_gf}"
R=$SUITE/run_test.sh
HERE="$(cd "$(dirname "$0")" && pwd)"

cd "$HERE" || exit 1
BEH=$HERE/../../../behaviours
FAIL=0

echo "--- implicit (JohnsonCook-500) ---"
timeout 900 $R "$BEH/JohnsonCook-500.mfront" mfront_0000.rad mfront_0001.rad . \
  > run_imp.log 2>&1
if [ $? -ne 0 ]; then
  echo "IMPLICIT-VS-RK CHECK FAILED (implicit law must survive)"; tail -3 run_imp.log; exit 1
fi
C_IMP=$(grep -a "TOTAL NUMBER OF CYCLES" mfront_0001.out | grep -oE '[0-9]+' | tail -1)
echo "  implicit: $C_IMP cycles"

echo "--- rk (JCRK-500) ---"
timeout 900 $R "$BEH/JCRK-500.mfront" mfront_0000.rad mfront_0001.rad . \
  > run_rk.log 2>&1
if grep -aq "DivergenceException" engine.log 2>/dev/null; then
  echo "  rk: clean DivergenceException abort (documented)"
else
  echo "IMPLICIT-VS-RK CHECK FAILED (rk must abort cleanly with DivergenceException)"
  tail -3 run_rk.log; exit 1
fi

echo "IMPLICIT-VS-RK CHECK PASSED (implicit survives where rk2 diverges)"
exit $FAIL