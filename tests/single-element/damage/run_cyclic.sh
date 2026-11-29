#!/bin/bash
OR_TEST_ROOT="${OR_TEST_ROOT:-$(git -C "$(dirname "${BASH_SOURCE[0]}")" rev-parse --show-toplevel 2>/dev/null)}"
if [ -z "$OR_TEST_ROOT" ]; then
    echo "or_test: cannot locate the repository root; run from a git checkout" >&2
    return 1 2>/dev/null || exit 1
fi
. "$OR_TEST_ROOT/tests/lib/env.sh"
# Cyclic-damage gate: tension-compression-tension with growing amplitude
# (+0.6%, -0.8%, +1.0%) on the isotropic-damage law. The damage (von Mises
# equivalent strain, signless) grows monotonically across the reversals;
# the per-frame stress must match the analytic (1-d) E eps through both
# sign reversals (the interface reversal path), and the segment peaks
# must match at their own measured strain.
SUITE="$OR_TEST_ROOT"
R=$SUITE/run_test.sh
HERE="$(cd "$(dirname "$0")" && pwd)"

cd "$HERE" || exit 1
timeout 400 $R "$HERE/../../../behaviours/IsotropicDamageHookeOR.mfront" \
  dmgcyc_0000.rad dmgcyc_0001.rad . > run_cyc.log 2>&1
[ $? -ne 0 ] && { echo "CYCLIC RUN FAILED"; tail -3 run_cyc.log; exit 1; }
"$PYTHON" "$HERE/cyclic_check.py"
