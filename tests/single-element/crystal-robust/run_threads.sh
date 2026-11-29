#!/bin/bash
OR_TEST_ROOT="${OR_TEST_ROOT:-$(git -C "$(dirname "${BASH_SOURCE[0]}")" rev-parse --show-toplevel 2>/dev/null)}"
if [ -z "$OR_TEST_ROOT" ]; then
    echo "or_test: cannot locate the repository root; run from a git checkout" >&2
    return 1 2>/dev/null || exit 1
fi
. "$OR_TEST_ROOT/tests/lib/env.sh"
SUITE="$OR_TEST_ROOT"
# Thread determinism for the finite-strain crystal law (FCC Meric-Cailletaud):
# -nt 1 vs -nt 4, bit-identical last animation files. The crystal law has a
# large per-element state (Fe 9 + p[12] + a[12] + interface F 9) and a
# 12-system Newton — a stronger threading-regression probe than the JCRK case.
R=$SUITE/run_test.sh
BEH=$SUITE/behaviours/MericCailletaudSingleCrystal.mfront
for nt in 1 4; do
  rm -rf wk && mkdir wk && cd wk
  cp ../crystal_0000.rad crystal_0000.rad
  cp ../crystal_0001.rad.template crystal_0001.rad
  OMP_NUM_THREADS=$nt $R $BEH crystal_0000.rad crystal_0001.rad . > run.log 2>&1
  [ $? -ne 0 ] && { echo "nt=$nt FAILED:"; tail -3 run.log; cd ..; exit 1; }
  CYC=$(grep -a "TOTAL NUMBER OF CYCLES" crystal_0001.out | grep -oE "[0-9]+" | tail -1)
  cp $(ls -v crystalA[0-9][0-9][0-9] | tail -1) ../nt$nt.anim
  cd ..
done
if cmp -s nt1.anim nt4.anim; then
  echo "crystal threads: BIT-IDENTICAL animation files (nt1 vs nt4, $CYC cycles)"
  exit 0
fi
echo "crystal threads: animation files DIFFER"
exit 1
