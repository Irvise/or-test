#!/bin/bash
# Combined glossary-wiring gate: ONE law wiring all four failure
# channels (p->DPLA, Broken, Damage, YieldStress->SIGY). The deck drives
# the element past the Broken threshold; /FAIL/JOHNSON consumes DPLA
# concurrently. Gate: the pre-deletion stress matches the hardening law
# and the element deletes via Broken.
SUITE="$(cd $(dirname "$0")/../../.. && pwd)"   # repo root (self-contained)
export MFRONT_BIN="${MFRONT_BIN:-/home/fernando/Build/tfel-build/mfront/src/mfront}"
export OPENRADIOSS_PATH="${OPENRADIOSS_PATH:-/home/fernando/Build/OpenRadioss}"
export ANIM_TO_VTK="${ANIM_TO_VTK:-$OPENRADIOSS_PATH/Tools/exec/anim_to_vtk_linux64_gf}"
R=$SUITE/run_test.sh
HERE="$(cd "$(dirname "$0")" && pwd)"

cd "$HERE" || exit 1
timeout 400 $R "$HERE/../../../behaviours/FullWiring.mfront" \
  glwire_0000.rad glwire_0001.rad . > run.log 2>&1
[ $? -ne 0 ] && { echo "GLWIRE RUN FAILED"; tail -3 run.log; exit 1; }
/usr/bin/python3 "$HERE/glossary_check.py"
