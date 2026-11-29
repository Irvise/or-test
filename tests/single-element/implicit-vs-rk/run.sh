#!/bin/bash
OR_TEST_ROOT="${OR_TEST_ROOT:-$(git -C "$(dirname "${BASH_SOURCE[0]}")" rev-parse --show-toplevel 2>/dev/null)}"
if [ -z "$OR_TEST_ROOT" ]; then
    echo "or_test: cannot locate the repository root; run from a git checkout" >&2
    return 1 2>/dev/null || exit 1
fi
. "$OR_TEST_ROOT/tests/lib/env.sh"
# implicit-vs-rk: the implicit Newton JC law (JohnsonCook-500) vs the
# explicit RungeKutta JC law (JCRK-500) on the SAME stiff viscoplasticity
# deck (dp0=5e4 >> dt).
# DOCUMENTED RESULT (AGENTS.md): the implicit Newton SURVIVES; the
# explicit rk2 DIVERGES - aborting CLEANLY with the wrapper's
# DivergenceException diagnostic. The gate asserts exactly that pair.
SUITE="$OR_TEST_ROOT"
R=$SUITE/run_test.sh
HERE="$(cd "$(dirname "$0")" && pwd)"

cd "$HERE" || exit 1
BEH=$HERE/../../../behaviours
FAIL=0

echo "--- implicit (JohnsonCook-500) ---"
timeout 900 $R "$BEH/JohnsonCook-500.mfront" mfront_0000.rad mfront_0001.rad . \
  > run_imp.log 2>&1
if [ $? -ne 0 ]; then
  echo "IMPLICIT-VS-RK CHECK FAILED (implicit law must survive)"; tail -3 run_imp.log; exit 1
fi
C_IMP=$(grep -a "TOTAL NUMBER OF CYCLES" mfront_0001.out | grep -oE '[0-9]+' | tail -1)
echo "  implicit: $C_IMP cycles"

echo "--- rk (JCRK-500) ---"
timeout 900 $R "$BEH/JCRK-500.mfront" mfront_0000.rad mfront_0001.rad . \
  > run_rk.log 2>&1
if grep -aq "DivergenceException" engine.log 2>/dev/null; then
  echo "  rk: clean DivergenceException abort (documented)"
else
  echo "IMPLICIT-VS-RK CHECK FAILED (rk must abort cleanly with DivergenceException)"
  tail -3 run_rk.log; exit 1
fi

echo "IMPLICIT-VS-RK CHECK PASSED (implicit survives where rk2 diverges)"
exit $FAIL