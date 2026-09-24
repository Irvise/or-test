#!/bin/bash
# rebuild_and_run.sh — rebuild the (possibly patched) user library and run
# starter+engine in the current directory. Usage: ./rebuild_and_run.sh [root]
# root = starter deck root (default mf)
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
SUITE="$(cd "$HERE/../../.." && pwd)"   # repo root
export MFRONT_BIN="${MFRONT_BIN:-/home/fernando/Build/tfel-build/mfront/src/mfront}"
export OPENRADIOSS_PATH="${OPENRADIOSS_PATH:-/home/fernando/Build/OpenRadioss}"
export ANIM_TO_VTK="${ANIM_TO_VTK:-$OPENRADIOSS_PATH/Tools/exec/anim_to_vtk_linux64_gf}"

. "$HERE/env.sh"
ROOT="${1:-mf}"
cd "$HERE"
cd src
SDK_LIBS="$RAD_USERLIB_SDK_PATH/$RAD_USERLIB_ARCH"
TFEL_LINK="-L$(tfel-config --library-path) -lMFrontProfiling -lTFELMaterial -lTFELMath -lTFELUtilities -lTFELException -lTFELNUMODIS"
OBJS=""
for f in *.o; do
  case "$f" in
    lecmuser01.o|luser01.o) ;;
    *) OBJS="$OBJS $f" ;;
  esac
done
rm -f mfront.a
ar -rs mfront.a $OBJS
$SDK_LIBS/build_userlib.bash starter=lecmuser01.f engine=luser01.f \
  library=mfront.a link_flags="$TFEL_LINK" > build_userlib.log 2>&1
if [ ! -f libraduser_linux64.so ]; then
  echo "FAILED: build_userlib.bash"; tail -5 build_userlib.log; exit 1
fi
cp libraduser_linux64.so ..
cd ..
rm -f frame_dump.dat
timeout 300 $OPENRADIOSS_PATH/exec/starter_linux64_gf -i "${ROOT}_0000.rad" -np 1 > starter.log 2>&1
if [ ! -f "${ROOT}_0000_0001.rst" ]; then
  echo "FAILED: no restart file"; grep -a ERROR "${ROOT}_0000.out" | head -3; exit 1
fi
timeout 300 $OPENRADIOSS_PATH/exec/engine_linux64_gf -nt 1 -i "${ROOT}_0001.rad" > engine.log 2>&1
if [ $? -ne 0 ]; then
  echo "FAILED: engine"; grep -a ERROR engine.log | head -3; exit 1
fi
echo "OK: $(grep -a 'TOTAL NUMBER OF CYCLES' engine.log | grep -oE '[0-9]+' | tail -1) cycles"