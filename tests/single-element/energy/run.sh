#!/bin/bash
# Runtime regression for the OpenRadioss interface energy scratch storage.
#
# The generic behaviour integration computes internal/dissipated energy
# when the behaviour defines the corresponding methods.  The Radioss
# user-law API has no energy channel, so the interface must still provide
# valid scratch storage instead of null pointers.  EnergyLaw declares both
# @InternalEnergy and @DissipatedEnergy; a null pointer would crash the
# engine before it reaches normal termination.
OR_TEST_ROOT="${OR_TEST_ROOT:-$(git -C "$(dirname "${BASH_SOURCE[0]}")" rev-parse --show-toplevel 2>/dev/null)}"
if [ -z "$OR_TEST_ROOT" ]; then
    echo "or_test: cannot locate the repository root; run from a git checkout" >&2
    return 1 2>/dev/null || exit 1
fi
. "$OR_TEST_ROOT/tests/lib/env.sh"
set -u

or_require_mfront || exit 1
or_require_solver || exit 1
or_require_sdk || exit 1

HERE="$(cd "$(dirname "$0")" && pwd)"
WORK="$HERE/wk"
rm -rf "$WORK"
mkdir -p "$WORK"
cp "$HERE/energy_0000.rad" "$HERE/energy_0001.rad" "$WORK/"

if ! bash "$OR_TEST_ROOT/run_test.sh" \
      "$HERE/EnergyLaw.mfront" energy_0000.rad energy_0001.rad "$WORK" \
      > "$WORK/run.log" 2>&1; then
    tail -20 "$WORK/run.log"
    grep -a "ERROR" "$WORK"/energy_0001.out 2>/dev/null | tail -5
    exit 1
fi

if ! grep -aq "TOTAL NUMBER OF CYCLES" "$WORK/energy_0001.out"; then
    echo "energy: no cycle table in the engine output"
    exit 1
fi

line=$("$PYTHON" "$OR_TEST_ROOT/tests/tools/mfrontrun.py" \
         metrics "$WORK/energy_0001.out" 2>/dev/null)
[ -n "$line" ] || { echo "energy: no metrics"; exit 1; }
cycles=$(sed -n 's/.*cycles=\([0-9][0-9]*\).*/\1/p' <<<"$line")
energy=$(sed -n 's/.*energy=\([^ ]*\).*/\1/p' <<<"$line")
[ -n "$cycles" ] && [ "$cycles" -gt 0 ] || { echo "energy: bad cycles ($line)"; exit 1; }
"$PYTHON" - "$energy" <<'PY'
import math
import sys
value = float(sys.argv[1])
if not math.isfinite(value) or value == 0.0:
    raise SystemExit(f"energy: bad internal energy {value}")
PY
grep -aq "stored_energy" "$WORK/src/luser01-interface.cxx" || {
    echo "energy: wrapper has no energy scratch storage"
    exit 1
}

echo "energy: PASSED ($line)"
