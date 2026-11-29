#!/bin/bash
OR_TEST_ROOT="${OR_TEST_ROOT:-$(git -C "$(dirname "${BASH_SOURCE[0]}")" rev-parse --show-toplevel 2>/dev/null)}"
if [ -z "$OR_TEST_ROOT" ]; then
    echo "or_test: cannot locate the repository root; run from a git checkout" >&2
    return 1 2>/dev/null || exit 1
fi
. "$OR_TEST_ROOT/tests/lib/env.sh"
or_require_mfront || exit 1
or_require_mtest || exit 1
HERE="$(cd "$(dirname "$0")" && pwd)"
SUITE="$OR_TEST_ROOT"
# MTest cross-validation of the CowperSymonds law through the generic
# interface (independent of the OpenRadioss path).
cd "$HERE" || exit 1
if [ ! -f src/libBehaviour.so ]; then
  "$MFRONT_BIN" --obuild --interface=generic CowperGeneric.mfront > build.log 2>&1 || {
    echo "generic build FAILED"; tail -3 build.log; exit 1; }
fi
"$MTEST_BIN" shear.mtest > mtest_shear.log 2>&1 && echo "shear.mtest: SUCCESS" || { echo "shear FAILED"; tail -3 mtest_shear.log; exit 1; }
"$MTEST_BIN" uniaxial.mtest > mtest_uniaxial.log 2>&1 && echo "uniaxial.mtest: SUCCESS" || { echo "uniaxial FAILED"; tail -3 mtest_uniaxial.log; exit 1; }
# Hill-in-law analytic gate (OrthotropicLinearHardening, 3 uniaxial axes)
if [ ! -f src_olaw/src/libBehaviour.so ]; then
  mkdir -p src_olaw && cd src_olaw || exit 1
  "$MFRONT_BIN" --obuild --interface=generic \
    "$SUITE/behaviours/OrthotropicLinearHardeningOpenRadioss.mfront" \
    > build.log 2>&1 || { echo "generic build FAILED"; tail -3 build.log; exit 1; }
  cd .. || exit 1
fi
for ax in x y z; do
  "$MTEST_BIN" ortho_law_uni${ax}.mtest > mtest_olaw_${ax}.log 2>&1 \
    && echo "ortho_law_uni${ax}.mtest: SUCCESS" \
    || { echo "ortho_law_uni${ax} FAILED"; tail -3 mtest_olaw_${ax}.log; exit 1; }
done
"$PYTHON" ortho_law_check.py
