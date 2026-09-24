#!/bin/bash
SUITE="$(cd $(dirname "$0")/../../.. && pwd)"   # repo root (self-contained)
export MFRONT_BIN="${MFRONT_BIN:-/home/fernando/Build/tfel-build/mfront/src/mfront}"
export OPENRADIOSS_PATH="${OPENRADIOSS_PATH:-/home/fernando/Build/OpenRadioss}"
export ANIM_TO_VTK="${ANIM_TO_VTK:-$OPENRADIOSS_PATH/Tools/exec/anim_to_vtk_linux64_gf}"
set -u
export OPENRADIOSS_PATH="${OPENRADIOSS_PATH:-/home/fernando/Build/OpenRadioss}"
export RAD_CFG_PATH="$OPENRADIOSS_PATH/hm_cfg_files"
export RAD_USERLIB_SDK_PATH="$OPENRADIOSS_PATH/Tools/userlib_sdk/userlib_sdk"
export RAD_USERLIB_ARCH=linux64_gfortran
export LD_LIBRARY_PATH="$OPENRADIOSS_PATH/extlib/h3d/lib/linux64:$OPENRADIOSS_PATH/extlib/hm_reader/linux64/:${LD_LIBRARY_PATH:-}"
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
$SDK_LIBS/build_userlib.bash starter=lecmuser01.f engine=luser01.f \
  library=mfront.a link_flags="$TFEL_LINK" > build_userlib.log 2>&1
[ -f libraduser_linux64.so ] || { echo BUILD FAILED; tail -5 build_userlib.log; exit 1; }
cp libraduser_linux64.so ..
cd ..
timeout 300 $OPENRADIOSS_PATH/exec/engine_linux64_gf -nt 1 -i bulkv_0001.rad > engine2.log 2>&1 || true
grep -a "BULKVDUMP" engine2.log engine.log 2>/dev/null | head -1
