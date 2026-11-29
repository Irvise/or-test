#!/bin/bash
OR_TEST_ROOT="${OR_TEST_ROOT:-$(git -C "$(dirname "${BASH_SOURCE[0]}")" rev-parse --show-toplevel 2>/dev/null)}"
if [ -z "$OR_TEST_ROOT" ]; then
    echo "or_test: cannot locate the repository root; run from a git checkout" >&2
    return 1 2>/dev/null || exit 1
fi
. "$OR_TEST_ROOT/tests/lib/env.sh"
# Rate sweep r0..r3 (5e5 .. 5e2 /s): mfront vs native comparison.
# Run from the rates/ directory (or anywhere; self-locating).
declare -A E S CYC
HERE="$(cd "$(dirname "$0")" && pwd)"
SUITE="$OR_TEST_ROOT"
TOOL="$SUITE/tests/tools/mfrontrun.py"
R="$SUITE/run_test.sh"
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
