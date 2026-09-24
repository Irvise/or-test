#!/bin/bash
# Cyclic load-unload-reload: mfront vs native, per-frame stress comparison.
declare -A CYC
HERE="$(cd "$(dirname "$0")" && pwd)"
SUITE="$(cd "$HERE/../../.." && pwd)"
R="$SUITE/run_test.sh"
TOOL="$SUITE/tests/tools/mfrontrun.py"
export MFRONT_BIN="${MFRONT_BIN:-/home/fernando/Build/tfel-build/mfront/src/mfront}"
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
