#!/bin/bash
OR_TEST_ROOT="${OR_TEST_ROOT:-$(git -C "$(dirname "${BASH_SOURCE[0]}")" rev-parse --show-toplevel 2>/dev/null)}"
if [ -z "$OR_TEST_ROOT" ]; then
    echo "or_test: cannot locate the repository root; run from a git checkout" >&2
    return 1 2>/dev/null || exit 1
fi
. "$OR_TEST_ROOT/tests/lib/env.sh"
or_require_mfront || exit 1
or_require_sdk || exit 1
# Build the multi-material user library: two numbered behaviours
# (USER7 elastic + USER12 Cowper-Symonds) in one libraduser_linux64.so
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"

cd "$HERE"
SDK="$RAD_USERLIB_SDK_PATH/$RAD_USERLIB_ARCH"
TFEL_LINK=$(or_tfel_link_flags) || exit 1

# 1. generate and compile the two behaviours with the SDK module path.
#    The generated Makefile picks up the Fortran modules through the
#    search path, so no manual compiler flags are needed.
rm -rf src include
"$MFRONT_BIN" --build --interface=OpenRadioss \
  --search-path="$SDK" -I "$SDK" \
  ElasticN7.mfront CowperN12.mfront > build.log 2>&1 \
  || { echo "mfront build FAILED"; tail -5 build.log; exit 1; }

# 2. collect the behaviour objects; build_userlib.bash recompiles the
#    starter/engine Fortran sources itself.
cd src
OBJS=""
for f in *.o; do
  case "$f" in
    # the SDK recompiles the starter/engine entry points; keep the
    # generated C++ wrappers (luserNN-interface.o) in the archive
    lecmuser07.o|luser07.o|lecmuser12.o|luser12.o) ;;
    *) OBJS="$OBJS $f" ;;
  esac
done
ar -rs mfront.a $OBJS

# 3. link the dynamic user library with BOTH starter/engine entries
bash "$SDK/build_userlib.bash" \
  starter="lecmuser07.f lecmuser12.f" \
  engine="luser07.f luser12.f" \
  library=mfront.a link_flags="$TFEL_LINK" > build_userlib.log 2>&1

cp -f libraduser_linux64.so ../..
echo "multi-material library built OK"
