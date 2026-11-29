#!/bin/bash
OR_TEST_ROOT="${OR_TEST_ROOT:-$(git -C "$(dirname "${BASH_SOURCE[0]}")" rev-parse --show-toplevel 2>/dev/null)}"
if [ -z "$OR_TEST_ROOT" ]; then
    echo "or_test: cannot locate the repository root; run from a git checkout" >&2
    return 1 2>/dev/null || exit 1
fi
. "$OR_TEST_ROOT/tests/lib/env.sh"
# Crystal relaxation suite: build decks (idempotent), run both law
# variants, gate the relaxation physics.
SUITE="$OR_TEST_ROOT"
R=$SUITE/run_test.sh
HERE="$(cd "$(dirname "$0")" && pwd)"

cd "$HERE" || exit 1
FAIL=0
"$PYTHON" "$HERE/gen_decks.py" > /dev/null
../../../run_test.sh ../../../behaviours/MericCailletaudSingleCrystal.mfront \
  crystal_relax_n10_0000.rad crystal_relax_n10_0001.rad . > run_n10.log 2>&1
[ $? -ne 0 ] && { echo "crystal_relax_n10 FAILED"; tail -3 run_n10.log; FAIL=1; }
../../../run_test.sh ../../../behaviours/MericCailletaudSingleCrystalN30.mfront \
  crystal_relax_n30_0000.rad crystal_relax_n30_0001.rad . > run_n30.log 2>&1
[ $? -ne 0 ] && { echo "crystal_relax_n30 FAILED"; tail -3 run_n30.log; FAIL=1; }
"$PYTHON" "$HERE/check.py"
[ $? -ne 0 ] && FAIL=1

if or_have_mtest_module; then
    # independent MTest cross-check (Gap 3): capture the n10 run's exact
    # per-call history (MFRONT_OR_DEBUG) and replay it through the generic
    # interface - the engine's relaxation must match the law's exact
    # integration at machine precision (the self-referential gates above
    # become an independent one)
    CAP=$(cd "$HERE/../../mtest-replay" && pwd)
    rm -rf capwk && mkdir capwk && cd capwk || exit 1
    cp ../crystal_relax_n10_0000.rad ../crystal_relax_n10_0001.rad .
    timeout 900 bash "$CAP/capture.sh" \
      "$HERE/../../../behaviours/MericCailletaudSingleCrystal.mfront" \
      crystal_relax_n10_0000.rad crystal_relax_n10_0001.rad \
      "$HERE/relax_timeline.json" > capture.log 2>&1
    [ $? -ne 0 ] && { echo "relax capture FAILED"; tail -3 capture.log; exit 1; }
    mkdir -p genlib && cd genlib
    timeout 400 "$MFRONT_BIN" --obuild --interface=generic \
      "$HERE/../../../behaviours/MericCailletaudSingleCrystal.mfront" \
      > build.log 2>&1
    [ -f src/libBehaviour.so ] || { echo "generic build FAILED"; tail -3 build.log; exit 1; }
    cd ..
    GENERIC_LIB="$PWD/genlib/src/libBehaviour.so" \
    BEHAVIOUR_NAME=MericCailletaudFiniteStrainSingleCrystalViscoPlasticity \
    "$PYTHON" "$CAP/replay.py" "$HERE/relax_timeline.json" \
      "$HERE/relax_mtest.dat" > replay.log 2>&1
    [ $? -ne 0 ] && { echo "relax replay FAILED"; tail -3 replay.log; exit 1; }
    OUT=$("$PYTHON" "$CAP/compare.py" "$HERE/relax_timeline.json" \
      "$HERE/relax_mtest.dat" 1e-8)
    echo "relax MTest cross-check: $OUT"
    echo "$OUT" | grep -q "PASS" || FAIL=1
else
    echo "crystal-relax MTest cross-check: SKIPPED (Python mtest module not available)"
fi
cd "$HERE"
exit $FAIL
