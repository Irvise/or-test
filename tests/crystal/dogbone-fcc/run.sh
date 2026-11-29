#!/bin/bash
OR_TEST_ROOT="${OR_TEST_ROOT:-$(git -C "$(dirname "${BASH_SOURCE[0]}")" rev-parse --show-toplevel 2>/dev/null)}"
if [ -z "$OR_TEST_ROOT" ]; then
    echo "or_test: cannot locate the repository root; run from a git checkout" >&2
    return 1 2>/dev/null || exit 1
fi
. "$OR_TEST_ROOT/tests/lib/env.sh"
# Single-crystal GMSH dogbone pair: crystal [001] along the pull (no prop)
# vs crystal [111] along the pull (/PROP/TYPE6 + /SKEW/FIX), then the
# Schmid-ratio physics check. Uses the tet10 dogbone mesh from
# ../../dogbone/tet10 (regenerate with gmsh from dogbone.geo there).
SUITE="$OR_TEST_ROOT"
R=$SUITE/run_test.sh
HERE="$(cd "$(dirname "$0")" && pwd)"

BEH=$HERE/../../../behaviours/MericCailletaudSingleCrystal.mfront
FAIL=0
for v in ax001 ax111; do
  echo "--- dogbone_$v ---"
  $R "$BEH" dogbone_${v}_0000.rad dogbone_${v}_0001.rad . > run_$v.log 2>&1
  [ $? -ne 0 ] && { echo "dogbone_$v FAILED"; tail -3 run_$v.log; FAIL=1; }
done
"$PYTHON" "$HERE/check.py"
[ $? -ne 0 ] && FAIL=1
exit $FAIL
