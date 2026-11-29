#!/bin/bash
OR_TEST_ROOT="${OR_TEST_ROOT:-$(git -C "$(dirname "${BASH_SOURCE[0]}")" rev-parse --show-toplevel 2>/dev/null)}"
if [ -z "$OR_TEST_ROOT" ]; then
    echo "or_test: cannot locate the repository root; run from a git checkout" >&2
    return 1 2>/dev/null || exit 1
fi
. "$OR_TEST_ROOT/tests/lib/env.sh"
# Structured-hexa single-crystal bar pairs for the whole crystal family:
# crystal [001] along the pull (/PROP/SOLID, Ismstr=10) vs crystal [111]
# along the pull (/PROP/TYPE6 + /SKEW/FIX), per law, then the physics
# checks:
#   FCC / Huang: Schmid ratio sigma111/sigma001 ~ 1.5 (FCC {111}<110>,
#                identical slip geometry; Huang uses the same systems)
#   HCP:         multi-family (basal/prismatic/pyramidal) — no single
#                ideal ratio; gated on the measured band (see check.py)
# Mesh: pure-Python structured hexa8 grid (gen_decks.py).
SUITE="$OR_TEST_ROOT"
R=$SUITE/run_test.sh
HERE="$(cd "$(dirname "$0")" && pwd)"

BEH=$HERE/../../../behaviours
FAIL=0

run_pair() {  # law-file, prefix
  local bf="$1" pre="$2"
  for v in ax001 ax111; do
    echo "--- ${pre}_$v ---"
    # per-law deck roots: the anim files are named after the deck root,
    # so the pairs must not overwrite each other
    sed "s|/RUN/hexbar_|/RUN/${pre}_|" hexbar_${v}_0000.rad > ${pre}_${v}_0000.rad
    sed "s|/RUN/hexbar_|/RUN/${pre}_|" hexbar_${v}_0001.rad > ${pre}_${v}_0001.rad
    $R "$BEH/$bf" ${pre}_${v}_0000.rad ${pre}_${v}_0001.rad . \
      > run_${pre}_$v.log 2>&1
    [ $? -ne 0 ] && { echo "${pre}_$v FAILED"; tail -3 run_${pre}_$v.log; FAIL=1; }
  done
}

run_pair MericCailletaudSingleCrystal.mfront fcc
run_pair HuangSingleCrystal.mfront huang
run_pair MericCailletaudHCPSingleCrystal.mfront hcp

"$PYTHON" "$HERE/check.py"
[ $? -ne 0 ] && FAIL=1
exit $FAIL