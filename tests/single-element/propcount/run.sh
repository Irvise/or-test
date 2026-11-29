#!/bin/bash
OR_TEST_ROOT="${OR_TEST_ROOT:-$(git -C "$(dirname "${BASH_SOURCE[0]}")" rev-parse --show-toplevel 2>/dev/null)}"
if [ -z "$OR_TEST_ROOT" ]; then
    echo "or_test: cannot locate the repository root; run from a git checkout" >&2
    return 1 2>/dev/null || exit 1
fi
. "$OR_TEST_ROOT/tests/lib/env.sh"
# Property-count stress test: 40 material properties as one array, the
# deck values crossing the list-directed READ line boundary repeatedly.
# Gate: the index-weighted sum is order-sensitive (f = sum(i*q[i])/sref);
# the final-frame stress must match the analytic elastic response.
SUITE="$OR_TEST_ROOT"
R=$SUITE/run_test.sh
HERE="$(cd "$(dirname "$0")" && pwd)"

cd "$HERE" || exit 1
timeout 400 $R "$HERE/../../../behaviours/ManyProps.mfront" \
  propcount_0000.rad propcount_0001.rad . > run.log 2>&1
[ $? -ne 0 ] && { echo "PROPCOUNT RUN FAILED"; tail -3 run.log; exit 1; }
"$PYTHON" "$HERE/propcount_check.py"
