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
TFEL_LINK="-L$(tfel-config --library-path) -lMFrontProfiling -lTFELMaterial -lTFELMath -lTFELUtilities -lTFELException -lTFELNUMODIS"


# 1. generate the two behaviours (mfront --build tries to compile the
#    library itself, which fails without the SDK module path in the
#    generated Makefile; the sources are complete, so ignore that
#    failure and compile explicitly below)
rm -rf src include
$MFRONT_BIN --build --interface=OpenRadioss ElasticN7.mfront > b1.log 2>&1 || true
$MFRONT_BIN --build --interface=OpenRadioss CowperN12.mfront > b2.log 2>&1 || true

# 2. compile everything (the generated Makefile.mfront needs the SDK
#    module path; build explicitly here for reproducibility)
cd src
"$FC" -fintrinsic-modules-path "$SDK" -fPIC -O2 -fopenmp \
  -DMYREAL8 -DR8 -ffixed-line-length-132 \
  -c lecmuser07.f luser07.f lecmuser12.f luser12.f
"$CXX" -fPIC -O2 -std=c++20 \
  -c ElasticN7.cxx TestElasticElasticN7-OpenRadioss.cxx \
     CowperN12.cxx CowperN12-OpenRadioss.cxx \
     luser07-interface.cxx luser12-interface.cxx \
  -I ../include
ar -rs mfront.a *.o

# 3. link the dynamic user library with BOTH starter/engine entries
bash "$SDK/build_userlib.bash" \
  starter="lecmuser07.f lecmuser12.f" \
  engine="luser07.f luser12.f" \
  library=mfront.a link_flags="$TFEL_LINK" > build_userlib.log 2>&1

cp -f libraduser_linux64.so ../..
echo "multi-material library built OK"
