#!/bin/bash
OR_TEST_ROOT="${OR_TEST_ROOT:-$(git -C "$(dirname "${BASH_SOURCE[0]}")" rev-parse --show-toplevel 2>/dev/null)}"
if [ -z "$OR_TEST_ROOT" ]; then
    echo "or_test: cannot locate the repository root; run from a git checkout" >&2
    return 1 2>/dev/null || exit 1
fi
. "$OR_TEST_ROOT/tests/lib/env.sh"
SUITE="$OR_TEST_ROOT"
# Compare mfront vs native decks for one case with a given behaviour.
# Usage: ./cmp_pair.sh <prefix> <behaviour.mfront>
declare -A E S CYC
P="$1"; B="$2"
R=$SUITE/run_test.sh
TOOL=$SUITE/tests/tools/mfrontrun.py
for side in mfront native; do
  rm -rf cw_$side && mkdir cw_$side && cd cw_$side
  cp ../${side}_${P}_0000.rad ${side}_0000.rad
  cp ../${side}_${P}_0001.rad ${side}_0001.rad
  timeout 280 $R "$B" ${side}_0000.rad ${side}_0001.rad . > run.log 2>&1
  if [ $? -ne 0 ]; then echo "$side FAILED"; tail -3 run.log; cd ..; exit 1; fi
  cd ..
done
timeout 120 $TOOL pair cw_mfront/mfront_0001.out cw_native/native_0001.out \
  cw_mfront mfront cw_native native
