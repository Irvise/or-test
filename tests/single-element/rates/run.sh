#!/bin/bash
# Rate sweep r0..r3 (5e5 .. 5e2 /s): mfront vs native comparison.
# Run from the rates/ directory (or anywhere; self-locating).
declare -A E S CYC
TOOL=/home/fernando/Build/or_test/tests/tools/mfrontrun.py
cd "$(dirname "$0")"
for c in r0 r1 r2 r3; do
  R=/home/fernando/Build/or_test/run_test.sh
  for side in mfront native; do
    rm -rf wk && mkdir wk && cd wk
    cp ../${side}_${c}_0000.rad ${side}_0000.rad
    cp ../${side}_${c}_0001.rad ${side}_0001.rad
    $R /home/fernando/Build/or_test/behaviours/JCRK.mfront ${side}_0000.rad ${side}_0001.rad . > run.log 2>&1
    [ $? -ne 0 ] && { echo "$side FAILED:"; tail -3 run.log; cd ..; exit 1; }
    mkdir -p ../out_$side && cp ${side}_0001.out ${side}A[0-9][0-9][0-9] ../out_$side/ 2>/dev/null
    cd ..
  done
  timeout 120 $TOOL pair out_mfront/mfront_0001.out out_native/native_0001.out out_mfront mfront out_native native | \
    sed "s/^out_mfront:/$c/"
  rm -rf out_mfront out_native
done
