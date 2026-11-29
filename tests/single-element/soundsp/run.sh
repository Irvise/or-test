#!/bin/bash
OR_TEST_ROOT="${OR_TEST_ROOT:-$(git -C "$(dirname "${BASH_SOURCE[0]}")" rev-parse --show-toplevel 2>/dev/null)}"
if [ -z "$OR_TEST_ROOT" ]; then
    echo "or_test: cannot locate the repository root; run from a git checkout" >&2
    return 1 2>/dev/null || exit 1
fi
. "$OR_TEST_ROOT/tests/lib/env.sh"
# Sound-speed gate: base (interface-computed v) vs override
# (@SpeedOfSound = 2x analytic). Gate: the post-first-call engine dt of
# the override run is exactly half the baseline's; the cycle-0 dt
# (pre-law, STIFINT-based) is identical in both.
SUITE="$OR_TEST_ROOT"
R=$SUITE/run_test.sh
HERE="$(cd "$(dirname "$0")" && pwd)"

cd "$HERE" || exit 1
FAIL=0
for v in base over; do
  timeout 400 $R "$HERE/../../../behaviours/SoundSp${v^}.mfront" \
    ss${v}_0000.rad ss${v}_0001.rad . > run_${v}.log 2>&1
  [ $? -ne 0 ] && { echo "ss$v FAILED"; tail -3 run_${v}.log; FAIL=1; }
done
[ $FAIL -ne 0 ] && exit 1
"$PYTHON" "$HERE/soundsp_check.py" || FAIL=1
exit $FAIL
