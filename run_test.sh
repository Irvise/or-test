#!/bin/bash
# OpenRadioss/MFront interface test runner
#
# Usage:
#   ./run_test.sh <behaviour.mfront> <starter.rad> <engine.rad> [workdir]
#
# Prerequisites:
#   - MFront built with OpenRadioss interface (this branch)
#   - OpenRadioss starter/engine in $OPENRADIOSS_PATH/exec/
#   - userlib_sdk built (RAD_USERLIB_SDK_PATH/RAD_USERLIB_ARCH set)

# --- environment -------------------------------------------------------
export OPENRADIOSS_PATH="${OPENRADIOSS_PATH:-/home/fernando/Build/OpenRadioss}"
export RAD_CFG_PATH="$OPENRADIOSS_PATH/hm_cfg_files"
export RAD_H3D_PATH="$OPENRADIOSS_PATH/extlib/h3d/lib/linux64"
export RAD_USERLIB_SDK_PATH="${RAD_USERLIB_SDK_PATH:-$OPENRADIOSS_PATH/Tools/userlib_sdk/userlib_sdk}"
export RAD_USERLIB_ARCH="${RAD_USERLIB_ARCH:-linux64_gfortran}"
export FC=gfortran
export OMP_STACKSIZE=400m
# default 8: the geometry cases (dogbone, polycrystal) scale with
# threads; single-element cases are unaffected (verified bit-exact
# across thread counts by single-element/threads and crystal-robust)
export OMP_NUM_THREADS="${OMP_NUM_THREADS:-8}"
export LD_LIBRARY_PATH="$OPENRADIOSS_PATH/extlib/h3d/lib/linux64:$OPENRADIOSS_PATH/extlib/hm_reader/linux64/:${LD_LIBRARY_PATH:-}"

MFRONT_BIN="${MFRONT_BIN:-/home/fernando/Build/tfel-build/mfront/src/mfront}"
STARTER="$OPENRADIOSS_PATH/exec/starter_linux64_gf"
ENGINE="$OPENRADIOSS_PATH/exec/engine_linux64_gf"
SDK_LIBS="$RAD_USERLIB_SDK_PATH/$RAD_USERLIB_ARCH"
TFEL_LINK="-L$(tfel-config --library-path) -lMFrontProfiling -lTFELMaterial -lTFELMath -lTFELUtilities -lTFELException -lTFELNUMODIS"

if [ $# -lt 3 ]; then
  echo "Usage: $0 <behaviour.mfront> <starter.rad> <engine.rad> [workdir]"
  exit 1
fi

MFRONT_FILE="$1"; STARTER_RAD="$2"; ENGINE_RAD="$3"
WORKDIR="${4:-}"

if [ -n "$WORKDIR" ]; then
  MFRONT_FILE=$(realpath "$MFRONT_FILE")
  cd "$WORKDIR"
fi
STARTER_RAD=$(basename "$STARTER_RAD")
ENGINE_RAD=$(basename "$ENGINE_RAD")
ROOT="${STARTER_RAD%_0000.rad}"

# --- [1/4] build behaviour ---------------------------------------------
echo "=== [1/4] Building behaviour: $(basename $MFRONT_FILE) ==="
rm -rf src include
$MFRONT_BIN --build "$MFRONT_FILE" \
  --interface=OpenRadioss \
  --search-path="$SDK_LIBS" -I "$SDK_LIBS" \
  > build.log 2>&1
if [ $? -ne 0 ]; then
  echo "FAILED: mfront --build"; tail -5 build.log; exit 1
fi
echo "  OK"

# --- [2/4] build user library -------------------------------------------
echo "=== [2/4] Building user library ==="
cd src

# collect behaviour objects (skip the Fortran stubs recompiled by build_userlib)
OBJS=""
for f in *.o; do
  case "$f" in
    lecmuser01.o|luser01.o) ;;
    *) OBJS="$OBJS $f" ;;
  esac
done

rm -f mfront.a
ar -rs mfront.a $OBJS
$SDK_LIBS/build_userlib.bash \
  starter=lecmuser01.f engine=luser01.f \
  library=mfront.a link_flags="$TFEL_LINK" \
  > build_userlib.log 2>&1

if [ ! -f libraduser_linux64.so ]; then
  echo "FAILED: build_userlib.bash"; tail -5 build_userlib.log; exit 1
fi
echo "  OK"
cp libraduser_linux64.so ..
cd ..

# optional wall-clock guard in seconds (MAXTIME=600 ./run_test.sh ...);
# empty by default = no timeout
MAXTIME="${MAXTIME:-}"
if [ -n "$MAXTIME" ]; then
  RUN="timeout $MAXTIME"
else
  RUN=""
fi

# --- [3/4] run starter ---------------------------------------------------
echo "=== [3/4] Running Radioss starter ==="
$RUN $STARTER -i "$STARTER_RAD" -np 1 > starter.log 2>&1
if [ ! -f "${ROOT}_0000_0001.rst" ]; then
  echo "FAILED: no restart file"
  [ -f "${ROOT}_0000.out" ] && grep -a "ERROR" "${ROOT}_0000.out" | tail -3
  tail -3 starter.log
  exit 1
fi
echo "  OK"

# --- [4/4] run engine ------------------------------------------------------
echo "=== [4/4] Running Radioss engine ==="
$RUN $ENGINE -nt "$OMP_NUM_THREADS" -i "$ENGINE_RAD" > engine.log 2>&1
ENGINE_EXIT=$?
if [ $ENGINE_EXIT -eq 124 ]; then
  echo "FAILED: engine timed out after ${MAXTIME}s"
  exit 1
fi
if [ $ENGINE_EXIT -ne 0 ]; then
  echo "FAILED: engine exit $ENGINE_EXIT"
  grep -a "ERROR" engine.log | tail -3
  exit 1
fi
CYCLES=$(grep -a "TOTAL NUMBER OF CYCLES" engine.log | grep -oE '[0-9]+' | tail -1)
echo "  OK (normal termination, $CYCLES cycles)"
echo "=== Done: $ROOT ==="
