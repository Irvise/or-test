#!/bin/bash
# Build the multi-material user library: two numbered behaviours
# (USER7 elastic + USER12 Cowper-Symonds) in one libraduser_linux64.so
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
SUITE="$(cd "$HERE/../../.." && pwd)"   # repo root
export MFRONT_BIN="${MFRONT_BIN:-/home/fernando/Build/tfel-build/mfront/src/mfront}"
export OPENRADIOSS_PATH="${OPENRADIOSS_PATH:-/home/fernando/Build/OpenRadioss}"
export ANIM_TO_VTK="${ANIM_TO_VTK:-$OPENRADIOSS_PATH/Tools/exec/anim_to_vtk_linux64_gf}"

cd "$HERE"
export OPENRADIOSS_PATH="${OPENRADIOSS_PATH:-/home/fernando/Build/OpenRadioss}"
export RAD_USERLIB_SDK_PATH="${RAD_USERLIB_SDK_PATH:-$OPENRADIOSS_PATH/Tools/userlib_sdk/userlib_sdk}"
export RAD_USERLIB_ARCH="${RAD_USERLIB_ARCH:-linux64_gfortran}"
export FC="${FC:-gfortran}"
SDK="$RAD_USERLIB_SDK_PATH/$RAD_USERLIB_ARCH"
TFEL_LINK="-L$(tfel-config --library-path) -lMFrontProfiling -lTFELMaterial -lTFELMath -lTFELUtilities -lTFELException -lTFELNUMODIS"

MFRONT_BIN="${MFRONT_BIN:-/home/fernando/Build/tfel-build/mfront/src/mfront}"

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
gfortran -fintrinsic-modules-path "$SDK" -fPIC -O2 -fopenmp \
  -DMYREAL8 -DR8 -ffixed-line-length-132 \
  -c lecmuser07.f luser07.f lecmuser12.f luser12.f
g++ -fPIC -O2 -std=c++20 \
  -c ElasticN7.cxx TestElasticElasticN7-OpenRadioss.cxx \
     CowperN12.cxx CowperN12-OpenRadioss.cxx \
     luser07-interface.cxx luser12-interface.cxx \
  -I ../include
ar -rs mfront.a *.o

# 3. link the dynamic user library with BOTH starter/engine entries
$SDK/build_userlib.bash \
  starter="lecmuser07.f lecmuser12.f" \
  engine="luser07.f luser12.f" \
  library=mfront.a link_flags="$TFEL_LINK" > build_userlib.log 2>&1

cp -f libraduser_linux64.so ../..
echo "multi-material library built OK"
