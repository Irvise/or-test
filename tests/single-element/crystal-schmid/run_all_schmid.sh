#!/bin/bash
OR_TEST_ROOT="${OR_TEST_ROOT:-$(git -C "$(dirname "${BASH_SOURCE[0]}")" rev-parse --show-toplevel 2>/dev/null)}"
if [ -z "$OR_TEST_ROOT" ]; then
    echo "or_test: cannot locate the repository root; run from a git checkout" >&2
    return 1 2>/dev/null || exit 1
fi
. "$OR_TEST_ROOT/tests/lib/env.sh"
# Run the crystal-schmid single-element cases (FCC, BCC, HCP and Huang
# laws) and gate the physics checks (crystallographic duality, [001]
# uniaxiality, cycle-count equality). See check.py for the scope.
SUITE="$OR_TEST_ROOT"
R=$SUITE/run_test.sh
HERE="$(cd "$(dirname "$0")" && pwd)"

BEHAVIOURS=$SUITE/behaviours
FAIL=0
for lattice in fcc bcc hcp huang; do
  case $lattice in
    fcc)   B=$BEHAVIOURS/MericCailletaudSingleCrystal.mfront ;;
    bcc)   B=$BEHAVIOURS/MericCailletaudBCCSingleCrystal.mfront ;;
    hcp)   B=$BEHAVIOURS/MericCailletaudHCPSingleCrystal.mfront ;;
    huang) B=$BEHAVIOURS/HuangSingleCrystal.mfront ;;
  esac
  for axis in 001 011 111; do
    [ "$lattice" = "hcp" ] && [ "$axis" != "001" ] && continue
    [ "$lattice" = "huang" ] && [ "$axis" != "001" ] && [ "$axis" != "111" ] && continue
    ROOT="${lattice}_${axis}"
    echo "--- $ROOT ---"
    OMP_NUM_THREADS="${SCHMID_NTHREADS:-8}" \
      $R "$B" ${ROOT}_0000.rad ${ROOT}_0001.rad . > run_${ROOT}.log 2>&1
    [ $? -ne 0 ] && { echo "$ROOT FAILED"; tail -3 run_${ROOT}.log; FAIL=1; }
  done
done
"$PYTHON" "$HERE/check.py"
[ $? -ne 0 ] && FAIL=1
exit $FAIL
