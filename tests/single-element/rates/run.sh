#!/bin/bash
# Rate sweep r0..r3 (5e5 .. 5e2 /s): mfront vs native comparison.
# Run from the rates/ directory (or anywhere; self-locating).
declare -A E S CYC
HERE="$(cd "$(dirname "$0")" && pwd)"
SUITE="$(cd "$HERE/../../.." && pwd)"
TOOL="$SUITE/tests/tools/mfrontrun.py"
R="$SUITE/run_test.sh"
export MFRONT_BIN="${MFRONT_BIN:-/home/fernando/Build/tfel-build/mfront/src/mfront}"
set -o pipefail
cd "$HERE"
for c in r0 r1 r2 r3; do
  for side in mfront native; do
    rm -rf wk && mkdir wk && cd wk
    cp ../${side}_${c}_0000.rad ${side}_0000.rad
    cp ../${side}_${c}_0001.rad ${side}_0001.rad
    $R "$SUITE/behaviours/JCRK.mfront" ${side}_0000.rad ${side}_0001.rad . > run.log 2>&1
    [ $? -ne 0 ] && { echo "$side FAILED:"; tail -3 run.log; cd ..; exit 1; }
    mkdir -p ../out_$side && cp ${side}_0001.out ${side}A[0-9][0-9][0-9] ../out_$side/ 2>/dev/null
    cd ..
  done
  timeout 120 $TOOL pair out_mfront/mfront_0001.out out_native/native_0001.out out_mfront mfront out_native native --tol 5,5,0.5 | \
    sed "s/^out_mfront:/$c/"
  rc=$?
  rm -rf out_mfront out_native
  if [ $rc -ne 0 ]; then echo "RATES CHECK FAILED ($c)"; exit 1; fi
done
