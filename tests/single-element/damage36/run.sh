#!/bin/bash
OR_TEST_ROOT="${OR_TEST_ROOT:-$(git -C "$(dirname "${BASH_SOURCE[0]}")" rev-parse --show-toplevel 2>/dev/null)}"
if [ -z "$OR_TEST_ROOT" ]; then
    echo "or_test: cannot locate the repository root; run from a git checkout" >&2
    return 1 2>/dev/null || exit 1
fi
. "$OR_TEST_ROOT/tests/lib/env.sh"
# LAW36 vs MFront-twin comparison on the tet4 dogbone (Phase: damage
# completeness):
#   native : /MAT/LAW36 (PLAS_TAB), rate-less damage configuration
#   twin   : the MFront Law36Twin (von Mises + closed-form hardening,
#            the yield degraded linearly by the largest principal total
#            strain, erosion via the Broken glossary)
# Pull: 3 mm in 10 ms (quasi-static; faster pulls ring the free-standing
# tet4 mesh and the comparison becomes phase-dependent - see README).
# Gates: identical cycles + erosion counts; the mid-gauge stress within
# 2% per frame (check.py).
SUITE="$OR_TEST_ROOT"
R=$SUITE/run_test.sh
HERE="$(cd "$(dirname "$0")" && pwd)"

FAIL=0

echo "--- native LAW36 ---"
timeout 300 $OPENRADIOSS_PATH/exec/starter_linux64_gf -i law36_0000.rad -np 1 \
  > s36.log 2>&1
[ -f law36_0000_0001.rst ] || { echo "law36 starter FAILED"; tail -3 s36.log; exit 1; }
timeout 1800 $OPENRADIOSS_PATH/exec/engine_linux64_gf -nt 8 -i law36_0001.rad \
  > e36.log 2>&1
[ $? -ne 0 ] && { echo "law36 engine FAILED"; tail -3 e36.log; FAIL=1; }

echo "--- MFront twin ---"
timeout 1200 $R "$HERE/../../../behaviours/Law36Twin.mfront" \
  twin_0000.rad twin_0001.rad . > run_twin.log 2>&1
[ $? -ne 0 ] && { echo "twin FAILED"; tail -3 run_twin.log; FAIL=1; }

"$PYTHON" "$HERE/check.py" || FAIL=1
exit $FAIL