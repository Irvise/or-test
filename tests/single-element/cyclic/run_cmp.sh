#!/bin/bash
OR_TEST_ROOT="${OR_TEST_ROOT:-$(git -C "$(dirname "${BASH_SOURCE[0]}")" rev-parse --show-toplevel 2>/dev/null)}"
if [ -z "$OR_TEST_ROOT" ]; then
    echo "or_test: cannot locate the repository root; run from a git checkout" >&2
    return 1 2>/dev/null || exit 1
fi
. "$OR_TEST_ROOT/tests/lib/env.sh"
# Cyclic load-unload-reload: mfront vs native, per-frame stress comparison.
declare -A CYC
HERE="$(cd "$(dirname "$0")" && pwd)"
SUITE="$OR_TEST_ROOT"
R="$SUITE/run_test.sh"
TOOL="$SUITE/tests/tools/mfrontrun.py"
set -o pipefail
for side in mfront native; do
  rm -rf wk && mkdir wk && cd wk
  cp ../${side}_0000.rad ${side}_0000.rad; cp ../${side}_0001.rad ${side}_0001.rad
  $R "$SUITE/behaviours/JCRK.mfront" ${side}_0000.rad ${side}_0001.rad . > run.log 2>&1
  [ $? -ne 0 ] && { echo "$side FAILED:"; tail -3 run.log; cd ..; exit 1; }
  mkdir -p ../${side}_anim && cp ${side}A[0-9][0-9][0-9] ../${side}_anim/ 2>/dev/null
  cd ..
done
timeout 600 $TOOL frames mfront_anim mfront native_anim native --tol 5
rc=$?
rm -rf mfront_anim native_anim
exit $rc
