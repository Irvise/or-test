#!/bin/bash
SUITE="$(cd $(dirname "$0")/../../.. && pwd)"   # repo root (self-contained)
export MFRONT_BIN="${MFRONT_BIN:-/home/fernando/Build/tfel-build/mfront/src/mfront}"
export OPENRADIOSS_PATH="${OPENRADIOSS_PATH:-/home/fernando/Build/OpenRadioss}"
export ANIM_TO_VTK="${ANIM_TO_VTK:-$OPENRADIOSS_PATH/Tools/exec/anim_to_vtk_linux64_gf}"
# Polycrystal RVE runner: TWO crystal laws (FCC USER01 + numbered BCC
# USER02, @OpenRadiossMaterialNumber) in ONE dynamic user library,
# 8 oriented grains through /PROP/TYPE6 + /SKEW/FIX.
export OPENRADIOSS_PATH="${OPENRADIOSS_PATH:-/home/fernando/Build/OpenRadioss}"
export RAD_CFG_PATH=$OPENRADIOSS_PATH/hm_cfg_files
export RAD_USERLIB_SDK_PATH="${RAD_USERLIB_SDK_PATH:-$OPENRADIOSS_PATH/Tools/userlib_sdk/userlib_sdk}"
export RAD_USERLIB_ARCH="${RAD_USERLIB_ARCH:-linux64_gfortran}"
export FC=gfortran
export OMP_NUM_THREADS="${OMP_NUM_THREADS:-8}"
export OMP_STACKSIZE=400m
export LD_LIBRARY_PATH="$OPENRADIOSS_PATH/extlib/h3d/lib/linux64:$OPENRADIOSS_PATH/extlib/hm_reader/linux64/:${LD_LIBRARY_PATH:-}"

MFRONT_BIN="${MFRONT_BIN:-/home/fernando/Build/tfel-build/mfront/src/mfront}"
STARTER=$OPENRADIOSS_PATH/exec/starter_linux64_gf
ENGINE=$OPENRADIOSS_PATH/exec/engine_linux64_gf
SDK_LIBS=$RAD_USERLIB_SDK_PATH/$RAD_USERLIB_ARCH
BEH=$SUITE/behaviours
TFEL_LINK="-L$(tfel-config --library-path) -lMFrontProfiling -lTFELMaterial -lTFELMath -lTFELUtilities -lTFELException -lTFELNUMODIS"

rm -rf wk && mkdir wk && cd wk || exit 1
cp ../polycrystal_0000.rad ../polycrystal_0001.rad .

echo "=== [1/3] building both crystal laws (FCC=USER01, BCC-N2=USER02) ==="
$MFRONT_BIN --build $BEH/MericCailletaudSingleCrystal.mfront \
  $BEH/MericCailletaudBCCSingleCrystalN2.mfront \
  --interface=OpenRadioss --search-path="$SDK_LIBS" -I "$SDK_LIBS" \
  > build.log 2>&1
[ $? -ne 0 ] && { echo "FAILED: mfront --build"; tail -5 build.log; exit 1; }

cd src
echo "=== [2/3] building the multi-material user library ==="
rm -f mfront.a
ar -rs mfront.a *.o 2>/dev/null
RAD_USERLIB_SDK_PATH=$RAD_USERLIB_SDK_PATH RAD_USERLIB_ARCH=$RAD_USERLIB_ARCH \
  bash $SDK_LIBS/build_userlib.bash \
  starter="lecmuser01.f lecmuser02.f" engine="luser01.f luser02.f" \
  library=mfront.a link_flags="$TFEL_LINK" > build_userlib.log 2>&1
[ -f libraduser_linux64.so ] || { echo "FAILED: build_userlib"; tail -5 build_userlib.log; exit 1; }
cp libraduser_linux64.so ..; cd ..

echo "=== [3/3] running starter + engine ==="
$STARTER -i polycrystal_0000.rad -np 1 > starter.log 2>&1
[ -f polycrystal_0000_0001.rst ] || { echo "FAILED: starter"; grep -a ERROR polycrystal_0000.out | head -5; exit 1; }
MAXTIME="${MAXTIME:-}"
if [ -n "$MAXTIME" ]; then RUN="timeout $MAXTIME"; else RUN=""; fi
$RUN $ENGINE -nt "$OMP_NUM_THREADS" -i polycrystal_0001.rad > engine.log 2>&1
[ $? -ne 0 ] && [ -z "$MAXTIME" ] && { echo "FAILED: engine"; grep -a ERROR polycrystal_0001.out | head -5; exit 1; }
grep -a "TOTAL NUMBER OF CYCLES" polycrystal_0001.out | tail -1
cd ..
echo "=== done ==="

echo "=== physics check ==="
/usr/bin/python3 check.py
