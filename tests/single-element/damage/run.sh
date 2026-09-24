#!/bin/bash
# Isotropic-damage behaviour test (native MFront damage mechanism):
#  1. MTest gate: the generic-interface build driven uniaxially
#     (EXX 0 -> 1.2% in 1 ms) vs the analytic softened response
#     sigma = (1-d) E eps with d from the von Mises equivalent strain
#     (e0=0.004, ef=0.01).
#  2. Engine gate: the OpenRadioss-interface build on a single brick
#     pulled in Z: the softening matches the same analytic curve and the
#     element DELETES when the law's Damage reaches 1 (the brick's d
#     carries the Damage glossary - the interface's failure wiring picks
#     it up with no extra keyword).
# Uses the 'behaviour' volumetric-correction policy: the default
# native-style density-pressure replacement would override the damaged
# compressibility with an undamaged bulk modulus.
SUITE="$(cd $(dirname "$0")/../../.. && pwd)"   # repo root (self-contained)
export MFRONT_BIN="${MFRONT_BIN:-/home/fernando/Build/tfel-build/mfront/src/mfront}"
export OPENRADIOSS_PATH="${OPENRADIOSS_PATH:-/home/fernando/Build/OpenRadioss}"
export ANIM_TO_VTK="${ANIM_TO_VTK:-$OPENRADIOSS_PATH/Tools/exec/anim_to_vtk_linux64_gf}"
R=$SUITE/run_test.sh
HERE="$(cd "$(dirname "$0")" && pwd)"

cd "$HERE" || exit 1
FAIL=0

# --- 1. MTest gate --------------------------------------------------------
if [ ! -f gen/src/libBehaviour.so ]; then
  ( cd gen && rm -rf src include && timeout 400 mfront --obuild \
      --interface=generic \
      "$HERE/IsotropicDamageHookeORGeneric.mfront" > build.log 2>&1 ) \
    || { echo "generic build FAILED"; tail -3 gen/build.log; exit 1; }
fi
timeout 300 mtest mtest_gate.mtest > mtest_gate.log 2>&1 \
  || { echo "MTest run FAILED"; tail -3 mtest_gate.log; exit 1; }
/usr/bin/python3 damage_check.py || FAIL=1

# --- 2. engine gate -------------------------------------------------------
timeout 900 $R "$HERE/../../../behaviours/IsotropicDamageHookeOR.mfront" \
  dmg_0000.rad dmg_0001.rad . > run_engine.log 2>&1
[ $? -ne 0 ] && { echo "engine run FAILED"; tail -3 run_engine.log; FAIL=1; }
/usr/bin/python3 engine_check.py || FAIL=1

exit $FAIL