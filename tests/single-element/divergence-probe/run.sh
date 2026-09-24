#!/bin/bash
# Hard-divergence probe gate: the DivergenceProbe law (unsatisfiable
# Newton residual) must abort the run through the SUB-STEPPING
# EXHAUSTION -> ARRET(2) path: "MFront/OpenRadioss: integration failed"
# + clean ERROR TERMINATION (no segfault, no silent continuation).
# Pinned to 1 thread (the OpenMP error-exit caveat).
HERE="$(cd "$(dirname "$0")" && pwd)"
SUITE="$(cd $(dirname "$0")/../../.. && pwd)"   # repo root (self-contained)
export MFRONT_BIN="${MFRONT_BIN:-/home/fernando/Build/tfel-build/mfront/src/mfront}"
export OPENRADIOSS_PATH="${OPENRADIOSS_PATH:-/home/fernando/Build/OpenRadioss}"
export ANIM_TO_VTK="${ANIM_TO_VTK:-$OPENRADIOSS_PATH/Tools/exec/anim_to_vtk_linux64_gf}"

cd "$HERE" || exit 1
FAIL=0
OUT=$(OMP_NUM_THREADS=1 timeout 900 $SUITE/run_test.sh \
  "$HERE/../../../behaviours/DivergenceProbe.mfront" \
  divprobe_0000.rad divprobe_0001.rad . 2>&1)
RC=$?
if [ $RC -eq 0 ]; then
  echo "DIVERGENCE GATE FAILED (the law must abort, not succeed)"
  tail -3 "$HERE/run.log" 2>/dev/null
  exit 1
fi
if [ "$RC" -ge 130 ]; then
  echo "DIVERGENCE GATE FAILED (unclean exit: $RC)"
  exit 1
fi
grep -aq "MFront/OpenRadioss: integration failed" engine.log || {
  echo "DIVERGENCE GATE FAILED (no integration-failure diagnostic)"
  tail -3 engine.log; exit 1
}
grep -aq "ERROR TERMINATION" engine.log || {
  echo "DIVERGENCE GATE FAILED (no clean error termination)"
  tail -3 engine.log; exit 1
}
grep -aq "Segmentation" engine.log && {
  echo "DIVERGENCE GATE FAILED (segfault instead of clean abort)"
  exit 1
}
echo "DIVERGENCE PROBE GATE PASSED (clean ARRET(2) abort, diagnostic present)"
exit $FAIL