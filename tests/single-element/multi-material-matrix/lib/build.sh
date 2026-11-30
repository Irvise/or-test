#!/bin/bash
OR_TEST_ROOT="${OR_TEST_ROOT:-$(git -C "$(dirname "${BASH_SOURCE[0]}")" rev-parse --show-toplevel 2>/dev/null)}"
if [ -z "$OR_TEST_ROOT" ]; then
    echo "or_test: cannot locate the repository root; run from a git checkout" >&2
    return 1 2>/dev/null || exit 1
fi
. "$OR_TEST_ROOT/tests/lib/env.sh"
or_require_mfront || exit 1
or_require_sdk || exit 1
# Build the multi-material MATRIX user library: three numbered behaviours
# with mixed formulations (USER01 small-strain elasticity, USER02
# finite-strain Ogden hyperelasticity, USER03 orthotropic elasticity) in
# ONE libraduser_linux64.so.
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"

cd "$HERE"
SDK="$RAD_USERLIB_SDK_PATH/$RAD_USERLIB_ARCH"
TFEL_LINK=$(or_tfel_link_flags) || exit 1

# 1. generate and compile the three behaviours with the SDK module path.
#    The generated Makefile picks up the Fortran modules through the
#    search path, so no manual compiler flags are needed.
rm -rf src include
"$MFRONT_BIN" --build --interface=OpenRadioss \
  --search-path="$SDK" -I "$SDK" \
  ElasticityN1.mfront OgdenN2.mfront OrthoHookeN3.mfront \
  > build.log 2>&1 \
  || { echo "mfront build FAILED"; tail -5 build.log; exit 1; }

# 2. collect the behaviour objects; build_userlib.bash recompiles the
#    starter/engine Fortran sources itself.  Keep the generated C++
#    wrappers (luserNN-interface.o) in the archive.
cd src
OBJS=""
for f in *.o; do
  case "$f" in
    lecmuser01.o|luser01.o|lecmuser02.o|luser02.o|lecmuser03.o|luser03.o) ;;
    *) OBJS="$OBJS $f" ;;
  esac
done
ar -rs mfront.a $OBJS

# 3. link the dynamic user library with ALL THREE starter/engine entries
bash "$SDK/build_userlib.bash" \
  starter="lecmuser01.f lecmuser02.f lecmuser03.f" \
  engine="luser01.f luser02.f luser03.f" \
  library=mfront.a link_flags="$TFEL_LINK" > build_userlib.log 2>&1

cp -f libraduser_linux64.so ../..
{
  "$MFRONT_BIN" --version
  printf 'mfront=%s\n' "$MFRONT_BIN"
} > "$HERE/.mfront-build-stamp" 2>/dev/null || true
echo "multi-material-matrix library built OK"
