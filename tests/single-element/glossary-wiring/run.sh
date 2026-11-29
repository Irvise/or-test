#!/bin/bash
OR_TEST_ROOT="${OR_TEST_ROOT:-$(git -C "$(dirname "${BASH_SOURCE[0]}")" rev-parse --show-toplevel 2>/dev/null)}"
if [ -z "$OR_TEST_ROOT" ]; then
    echo "or_test: cannot locate the repository root; run from a git checkout" >&2
    return 1 2>/dev/null || exit 1
fi
. "$OR_TEST_ROOT/tests/lib/env.sh"
# Combined glossary-wiring gate: ONE law wiring all four failure
# channels (p->DPLA, Broken, Damage, YieldStress->SIGY). The deck drives
# the element past the Broken threshold; /FAIL/JOHNSON consumes DPLA
# concurrently. Gate: the pre-deletion stress matches the hardening law
# and the element deletes via Broken.
SUITE="$OR_TEST_ROOT"
R=$SUITE/run_test.sh
HERE="$(cd "$(dirname "$0")" && pwd)"

cd "$HERE" || exit 1
timeout 400 $R "$HERE/../../../behaviours/FullWiring.mfront" \
  glwire_0000.rad glwire_0001.rad . > run.log 2>&1
[ $? -ne 0 ] && { echo "GLWIRE RUN FAILED"; tail -3 run.log; exit 1; }
"$PYTHON" "$HERE/glossary_check.py"
