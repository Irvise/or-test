#!/bin/bash
# capture.sh — capture the per-call law timeline of a single-element deck
# for the MTest replay validation.
#
# Usage: ./capture.sh <law.mfront> <starter.rad> <engine.rad> <out.json>
#
# Builds the law (OpenRadioss interface), recompiles the generated
# wrapper with -DMFRONT_OR_DEBUG (per-call %.17g dumps on stderr),
# runs the deck and parses the dumps into a timeline JSON
# (see parse_debug.py). Must be run from a directory containing the
# decks (e.g. a fresh copy of a crystal-schmid case).
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
SUITE="$(cd "$HERE/.." && pwd)"   # repo root
export MFRONT_BIN="${MFRONT_BIN:-/home/fernando/Build/tfel-build/mfront/src/mfront}"
export OPENRADIOSS_PATH="${OPENRADIOSS_PATH:-/home/fernando/Build/OpenRadioss}"
export ANIM_TO_VTK="${ANIM_TO_VTK:-$OPENRADIOSS_PATH/Tools/exec/anim_to_vtk_linux64_gf}"

R="$HERE/../../run_test.sh"
MFRONT_BIN="${MFRONT_BIN:-/home/fernando/Build/tfel-build/mfront/src/mfront}"
SDK_LIBS="${RAD_USERLIB_SDK_PATH:-$OPENRADIOSS_PATH/Tools/userlib_sdk/userlib_sdk}/linux64_gfortran"

LAW="$(realpath "$1")"; S="$(realpath "$2")"; E="$(realpath "$3")"
OUT="$(realpath -m "$4")"
SNAME="$(basename "$S")"; ENAME="$(basename "$E")"

# workspace in a private temp dir: no capwk/ litter in the caller's
# directory (the former ./capwk habit left scratch in tracked dirs)
CAPWK="$(mktemp -d /tmp/opencode/mfr_capture_XXXX)"
trap 'rm -rf "$CAPWK"' EXIT
cd "$CAPWK"
cp "$S" "$E" .
S="$SNAME"; E="$ENAME"

# 1. normal build + run (captures the engine listing incl. stderr)
timeout 1200 $R "$LAW" "$S" "$E" . > build_run.log 2>&1
if [ $? -ne 0 ]; then
  echo "capture: run FAILED"; tail -5 build_run.log; exit 1
fi

# 2. recompile the wrapper with the debug dump and rebuild the library
# (manual compile: a command-line CXXFLAGS override would drop the
# makefile's include flags)
cd src
INCLUDES="-I../include $(tfel-config --cppflags --compiler-flags) -I$(tfel-config --include-path) -I$SDK_LIBS -I$SDK_LIBS"
g++ $INCLUDES -fPIC -DMFRONT_OR_DEBUG -c luser01-interface.cxx \
  -o luser01-interface.o >> build.log 2>&1
if [ $? -ne 0 ]; then
  echo "capture: debug recompile FAILED"; tail -5 build.log; exit 1
fi
make -f Makefile.mfront >> build.log 2>&1
OBJS=""
for f in *.o; do
  case "$f" in
    lecmuser01.o|luser01.o) ;;
    *) OBJS="$OBJS $f" ;;
  esac
done
rm -f mfront.a
ar -rs mfront.a $OBJS
# build_userlib.bash reads these from the environment (run_test.sh's
# exports do not propagate back to this shell)
export RAD_USERLIB_SDK_PATH="${RAD_USERLIB_SDK_PATH:-$OPENRADIOSS_PATH/Tools/userlib_sdk/userlib_sdk}"
export RAD_USERLIB_ARCH="${RAD_USERLIB_ARCH:-linux64_gfortran}"
TFEL_LINK="-L$(tfel-config --library-path) -lMFrontProfiling -lTFELMaterial -lTFELMath -lTFELUtilities -lTFELException -lTFELNUMODIS"
$SDK_LIBS/build_userlib.bash starter=lecmuser01.f engine=luser01.f \
  library=mfront.a link_flags="$TFEL_LINK" >> build.log 2>&1
if [ ! -f libraduser_linux64.so ]; then
  echo "capture: debug userlib build FAILED"; tail -5 build.log; exit 1
fi
cp libraduser_linux64.so ..
cd ..

# 3. rerun the engine against the debug library (fresh restart files
# from step 1 are reused; the deck is deterministic)
export OPENRADIOSS_PATH="${OPENRADIOSS_PATH:-/home/fernando/Build/OpenRadioss}"
export RAD_CFG_PATH="${RAD_CFG_PATH:-$OPENRADIOSS_PATH/hm_cfg_files}"
export LD_LIBRARY_PATH="$OPENRADIOSS_PATH/extlib/h3d/lib/linux64:$OPENRADIOSS_PATH/extlib/hm_reader/linux64/:${LD_LIBRARY_PATH:-}"
ROOT="${S%_0000.rad}"
rm -f "${ROOT}"A[0-9][0-9][0-9] "${ROOT}_0001_0001.rst"
timeout 1200 $OPENRADIOSS_PATH/exec/engine_linux64_gf -nt 1 \
  -i "$E" > capengine.log 2>&1
if [ $? -ne 0 ]; then
  echo "capture: debug engine run FAILED"; tail -5 capengine.log; exit 1
fi

# 4. parse the debug dumps into the timeline
/usr/bin/python3 "$HERE/parse_debug.py" capengine.log "$OUT"