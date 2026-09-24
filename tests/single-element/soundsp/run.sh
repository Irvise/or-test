#!/bin/bash
# Sound-speed gate: base (interface-computed v) vs override
# (@SpeedOfSound = 2x analytic). Gate: the post-first-call engine dt of
# the override run is exactly half the baseline's; the cycle-0 dt
# (pre-law, STIFINT-based) is identical in both.
SUITE="$(cd $(dirname "$0")/../../.. && pwd)"   # repo root (self-contained)
export MFRONT_BIN="${MFRONT_BIN:-/home/fernando/Build/tfel-build/mfront/src/mfront}"
export OPENRADIOSS_PATH="${OPENRADIOSS_PATH:-/home/fernando/Build/OpenRadioss}"
export ANIM_TO_VTK="${ANIM_TO_VTK:-$OPENRADIOSS_PATH/Tools/exec/anim_to_vtk_linux64_gf}"
R=$SUITE/run_test.sh
HERE="$(cd "$(dirname "$0")" && pwd)"

cd "$HERE" || exit 1
FAIL=0
for v in base over; do
  timeout 400 $R "$HERE/../../../behaviours/SoundSp${v^}.mfront" \
    ss${v}_0000.rad ss${v}_0001.rad . > run_${v}.log 2>&1
  [ $? -ne 0 ] && { echo "ss$v FAILED"; tail -3 run_${v}.log; FAIL=1; }
done
[ $FAIL -ne 0 ] && exit 1
/usr/bin/python3 "$HERE/soundsp_check.py" || FAIL=1
exit $FAIL
