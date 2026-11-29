#!/bin/bash
OR_TEST_ROOT="${OR_TEST_ROOT:-$(git -C "$(dirname "${BASH_SOURCE[0]}")" rev-parse --show-toplevel 2>/dev/null)}"
if [ -z "$OR_TEST_ROOT" ]; then
    echo "or_test: cannot locate the repository root; run from a git checkout" >&2
    return 1 2>/dev/null || exit 1
fi
. "$OR_TEST_ROOT/tests/lib/env.sh"
SUITE="$OR_TEST_ROOT"
# Thread determinism: -nt 1 vs -nt 4, bit-identical animation files.
declare -A E S CYC
R=$SUITE/run_test.sh
TOOL=$SUITE/tests/tools/mfrontrun.py
for nt in 1 4; do
  rm -rf wk && mkdir wk && cd wk
  cp ../mfront_0000.rad mfront_0000.rad
  cp ../mfront_0001.rad mfront_0001.rad
  OMP_NUM_THREADS=$nt $R $SUITE/behaviours/JCRK.mfront mfront_0000.rad mfront_0001.rad . > run.log 2>&1
  [ $? -ne 0 ] && { echo "nt=$nt FAILED:"; tail -3 run.log; cd ..; exit 1; }
  CYC[$nt]=$(grep -a "TOTAL NUMBER OF CYCLES" mfront_0001.out | grep -oE "[0-9]+" | tail -1)
  cp $(ls -v mfrontA[0-9][0-9][0-9] | tail -1) ../nt$nt.anim
  cd ..
done
if cmp -s nt1.anim nt4.anim; then
  echo "threads: BIT-IDENTICAL animation files (nt1 vs nt4, ${CYC[1]} cycles)"
  exit 0
fi
echo "threads: animation files DIFFER"
exit 1
