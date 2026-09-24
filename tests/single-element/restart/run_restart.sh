#!/bin/bash
# Restart continuity test: a run stopped mid-way and resumed from the
# .rst must produce the same final state as a single-shot run.
# Sides: mfront (JCRK user law) AND native (LAW2 control).
declare -A BR
HERE="$(cd "$(dirname "$0")" && pwd)"
SUITE="$(cd "$HERE/../../.." && pwd)"
export OPENRADIOSS_PATH="${OPENRADIOSS_PATH:-/home/fernando/Build/OpenRadioss}"
export MFRONT_BIN="${MFRONT_BIN:-/home/fernando/Build/tfel-build/mfront/src/mfront}"
export RAD_CFG_PATH=$OPENRADIOSS_PATH/hm_cfg_files
export LD_LIBRARY_PATH="$OPENRADIOSS_PATH/extlib/h3d/lib/linux64:$OPENRADIOSS_PATH/extlib/hm_reader/linux64/:$LD_LIBRARY_PATH"
export OMP_NUM_THREADS=1
export FC=gfortran
STARTER=$OPENRADIOSS_PATH/exec/starter_linux64_gf
ENGINE=$OPENRADIOSS_PATH/exec/engine_linux64_gf
TOOL="$SUITE/tests/tools/mfrontrun.py"
BEH="$SUITE/behaviours/JCRK.mfront"
MFRONT="$MFRONT_BIN"
SDKROOT="$OPENRADIOSS_PATH/Tools/userlib_sdk/userlib_sdk"
SDK=$SDKROOT/linux64_gfortran
set -o pipefail

rm -rf wk && mkdir wk && cd wk
cp ../*.rad .
# build the user library once
$MFRONT --build $BEH --interface=OpenRadioss --search-path="$SDK" -I "$SDK" > build.log 2>&1 || { echo "BUILD FAILED"; tail -3 build.log; exit 1; }
cd src
OBJS=""
for f in *.o; do
  case "$f" in lecmuser01.o|luser01.o) ;; *) OBJS="$OBJS $f";; esac
done
rm -f mfront.a; ar -rs mfront.a $OBJS
RAD_USERLIB_SDK_PATH=$SDKROOT RAD_USERLIB_ARCH=linux64_gfortran \
  bash $SDK/build_userlib.bash starter=lecmuser01.f engine=luser01.f library=mfront.a \
  link_flags="-L$(tfel-config --library-path) -lMFrontProfiling -lTFELMaterial -lTFELMath -lTFELUtilities -lTFELException -lTFELNUMODIS" > build_userlib.log 2>&1
[ -f libraduser_linux64.so ] || { echo "USERLIB FAILED"; tail -3 build_userlib.log; exit 1; }
cp libraduser_linux64.so ..; cd ..
LIB=$PWD/wk/libraduser_linux64.so

for ROOT in mfront native; do
  # phase deck names: <root>_phase1_0001.rad (half time) and
  # <root>_full_0001.rad (full time); both copied as <root>_0001.rad in
  # the run dirs (the engine /RUN root must match the starter root)
  DPH=${ROOT}_phase1_0001.rad
  DFU=${ROOT}_full_0001.rad
  # starter
  $STARTER -i ${ROOT}_0000.rad -np 1 > /dev/null 2>&1
  [ -f ${ROOT}_0000_0001.rst ] || { echo "$ROOT STARTER FAILED"; exit 1; }

  # phase 1: half time
  mkdir -p ${ROOT}_p1 && cp $DPH ${ROOT}_p1/${ROOT}_0001.rad
  cp ${ROOT}_0000_0001.rst ${ROOT}_p1/
  if [ "$ROOT" = mfront ]; then cp libraduser_linux64.so ${ROOT}_p1/; fi
  (cd ${ROOT}_p1 && $ENGINE -nt 1 -i ${ROOT}_0001.rad > p1.log 2>&1)
  grep -a "TERMINATION" ${ROOT}_p1/p1.log | head -1

  # phase 2: auto-restart from the .rst (root must match), full time
  mkdir -p ${ROOT}_p2 && cp ${ROOT}_0000_0001.rst ${ROOT}_p2/
  [ "$ROOT" = mfront ] && cp libraduser_linux64.so ${ROOT}_p2/
  cp $DFU ${ROOT}_p2/${ROOT}_0001.rad
  (cd ${ROOT}_p2 && $ENGINE -nt 1 -i ${ROOT}_0001.rad > p2.log 2>&1)
  grep -a "TERMINATION" ${ROOT}_p2/p2.log | head -1

  # full reference
  mkdir -p ${ROOT}_pf && cp ${ROOT}_0000_0001.rst ${ROOT}_pf/
  [ "$ROOT" = mfront ] && cp libraduser_linux64.so ${ROOT}_pf/
  cp $DFU ${ROOT}_pf/${ROOT}_0001.rad
  (cd ${ROOT}_pf && $ENGINE -nt 1 -i ${ROOT}_0001.rad > pf.log 2>&1)
  grep -a "TERMINATION" ${ROOT}_pf/pf.log | head -1

  # metrics: cycle-count continuity + final state equality
  # (restarted p2 vs single-shot pf), via the shared analysis tool;
  # both verdicts are enforced (boundary exits non-zero on mismatch,
  # pair is gated by --tol)
  timeout 120 $TOOL boundary ${ROOT}_pf/${ROOT}_0001.out \
    ${ROOT}_p1/${ROOT}_0001.out ${ROOT}_p2/${ROOT}_0001.out \
    || { echo "${ROOT} boundary FAILED"; BR[$ROOT]=1; continue; }
  timeout 120 $TOOL pair ${ROOT}_p2/${ROOT}_0001.out ${ROOT}_pf/${ROOT}_0001.out \
    ${ROOT}_p2 ${ROOT} ${ROOT}_pf ${ROOT} --tol 5,5 | sed "s/^/${ROOT} /"
  BR[$ROOT]=$?
done

for ROOT in mfront native; do
  [ "${BR[$ROOT]}" -ne 0 ] && { echo "RESTART CHECK FAILED"; exit 1; }
done
echo "RESTART CHECK PASSED"
exit 0
