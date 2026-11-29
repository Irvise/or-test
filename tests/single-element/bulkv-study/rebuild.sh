#!/bin/bash
OR_TEST_ROOT="${OR_TEST_ROOT:-$(git -C "$(dirname "${BASH_SOURCE[0]}")" rev-parse --show-toplevel 2>/dev/null)}"
if [ -z "$OR_TEST_ROOT" ]; then
    echo "or_test: cannot locate the repository root; run from a git checkout" >&2
    return 1 2>/dev/null || exit 1
fi
. "$OR_TEST_ROOT/tests/lib/env.sh"
or_require_mfront || exit 1
or_require_solver || exit 1
or_require_sdk || exit 1
set -u
export OMP_NUM_THREADS=1
SDK_LIBS="$RAD_USERLIB_SDK_PATH/$RAD_USERLIB_ARCH"
cd src
TFEL_LINK="-L$(tfel-config --library-path) -lMFrontProfiling -lTFELMaterial -lTFELMath -lTFELUtilities -lTFELException -lTFELNUMODIS"
OBJS=""
for f in *.o; do
  case "$f" in lecmuser01.o|luser01.o) ;; *) OBJS="$OBJS $f" ;; esac
done
rm -f mfront.a
ar -rs mfront.a $OBJS
bash "$SDK_LIBS/build_userlib.bash" starter=lecmuser01.f engine=luser01.f \
  library=mfront.a link_flags="$TFEL_LINK" > build_userlib.log 2>&1
[ -f libraduser_linux64.so ] || { echo BUILD FAILED; tail -5 build_userlib.log; exit 1; }
cp libraduser_linux64.so ..
cd ..
timeout 300 $OPENRADIOSS_PATH/exec/engine_linux64_gf -nt 1 -i bulkv_0001.rad > engine2.log 2>&1 || true
grep -a "BULKVDUMP" engine2.log engine.log 2>/dev/null | head -1
