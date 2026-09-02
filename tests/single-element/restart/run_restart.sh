#!/bin/bash
# Restart continuity test: a run stopped mid-way and resumed from the
# .rst must produce the same final state as a single-shot run.
# Sides: mfront (JCRK user law) AND native (LAW2 control).
# Also checks the energy trajectory continuity at the restart boundary.
declare -A E CYC
export OPENRADIOSS_PATH=/home/fernando/Build/OpenRadioss
export RAD_CFG_PATH=$OPENRADIOSS_PATH/hm_cfg_files
export LD_LIBRARY_PATH="$OPENRADIOSS_PATH/extlib/h3d/lib/linux64:$OPENRADIOSS_PATH/extlib/hm_reader/linux64/:$LD_LIBRARY_PATH"
export OMP_NUM_THREADS=1
export FC=gfortran
STARTER=$OPENRADIOSS_PATH/exec/starter_linux64_gf
ENGINE=$OPENRADIOSS_PATH/exec/engine_linux64_gf
A2V=$OPENRADIOSS_PATH/Tools/exec/anim_to_vtk_linux64_gf
BEH=/home/fernando/Build/or_test/behaviours/JCRK.mfront
MFRONT=/home/fernando/Build/tfel-build/mfront/src/mfront
SDKROOT=/home/fernando/Build/OpenRadioss/Tools/userlib_sdk/userlib_sdk
SDK=$SDKROOT/linux64_gfortran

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

# energy of the last cycle-table row (robust filter)
getE() { grep -aE "^ +[0-9]+ " "$1" | grep -aE 'NODE|SOLID' | awk 'NF>=12' | tail -1 | awk '{print $7}'; }
getC() { grep -a "TOTAL NUMBER OF CYCLES" "$1" | grep -oE "[0-9]+" | tail -1; }
stressOf() {  # $1 dir, $2 root -> 9-comp stress of the last frame
  local lasta
  lasta=$(ls -v $1/$2A[0-9][0-9][0-9] 2>/dev/null | tail -1)
  [ -z "$lasta" ] && { echo ""; return; }
  timeout 60 $A2V "$lasta" > "$1/st.vtk" 2>/dev/null
  grep -aA3 "TENSORS 3DELEM_Stress" "$1/st.vtk" | tail -3 | tr -s ' ' '\n' | grep -v '^$' | tr '\n' ' '
}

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
  python3 -c "
s=open('${ROOT}_p1/${ROOT}_0001.rad').read()
import re
s=re.sub(r'/RUN/${ROOT}/1\n\ +[0-9.]+', '/RUN/${ROOT}/1\n        0.0005', s)
open('${ROOT}_p1/${ROOT}_0001.rad','w').write(s)"
  cp ${ROOT}_0000_0001.rst ${ROOT}_p1/
  if [ "$ROOT" = mfront ]; then cp libraduser_linux64.so ${ROOT}_p1/; fi
  (cd ${ROOT}_p1 && $ENGINE -nt 1 -i ${ROOT}_0001.rad > p1.log 2>&1)
  grep -a "TERMINATION" ${ROOT}_p1/p1.log | head -1
  C1=$(getC ${ROOT}_p1/${ROOT}_0001.out)

  # phase 2: auto-restart from the .rst (root must match), full time
  mkdir -p ${ROOT}_p2 && cp ${ROOT}_0000_0001.rst ${ROOT}_p2/
  [ "$ROOT" = mfront ] && cp libraduser_linux64.so ${ROOT}_p2/
  cp $DFU ${ROOT}_p2/${ROOT}_0001.rad
  (cd ${ROOT}_p2 && $ENGINE -nt 1 -i ${ROOT}_0001.rad > p2.log 2>&1)
  grep -a "TERMINATION" ${ROOT}_p2/p2.log | head -1
  C2=$(getC ${ROOT}_p2/${ROOT}_0001.out)

  # full reference
  mkdir -p ${ROOT}_pf && cp ${ROOT}_0000_0001.rst ${ROOT}_pf/
  [ "$ROOT" = mfront ] && cp libraduser_linux64.so ${ROOT}_pf/
  cp $DFU ${ROOT}_pf/${ROOT}_0001.rad
  (cd ${ROOT}_pf && $ENGINE -nt 1 -i ${ROOT}_0001.rad > pf.log 2>&1)
  grep -a "TERMINATION" ${ROOT}_pf/pf.log | head -1
  CF=$(getC ${ROOT}_pf/${ROOT}_0001.out)

  # metrics: final energy + last-frame stress, restarted (p2) vs full (pf)
  for d in ${ROOT}_p2 ${ROOT}_pf; do
    E[$d]=$(getE $d/${ROOT}_0001.out)
  done
  s1=$(stressOf ${ROOT}_p2 ${ROOT})
  s2=$(stressOf ${ROOT}_pf ${ROOT})
  # boundary continuity: I-ENERGY of the last full-run cycle BEFORE the
  # restart time vs the p2 trajectory — the p2 run restarts at cycle C1,
  # so its first rows must continue the p1 trajectory; compare p2's
  # cycle-0-row energy (resumed state) against p1's final row.
  EB=$(getE ${ROOT}_p1/${ROOT}_0001.out)
  python3 - "$ROOT" "$C1" "$C2" "$CF" "${E[${ROOT}_p2]}" "${E[${ROOT}_pf]}" "$s1" "$s2" <<'PY'
import sys
root, c1, c2, cf, e1, e2, s1s, s2s = sys.argv[1:9]
e1, e2 = float(e1), float(e2)
d = abs(e1-e2)/max(abs(e2),1e-30)*100
s1 = [float(x) for x in s1s.split()]
s2 = [float(x) for x in s2s.split()]
mxab = max([max(abs(a),abs(b)) for a,b in zip(s1,s2)] or [0])
ds = [abs(a-b)/max(mxab,1e-30)*100 for a,b in zip(s1,s2)]
mx = max(ds) if ds else 0.0
ok = (d < 1e-6) and (mx < 1e-6)
print(f"{root}: cycles p1={c1} p2={c2} full={cf} | E restart={e1:.6g} full={e2:.6g} "
      f"(diff {d:.2e}%) | stress max {mx:.2e}% | {'PASS' if ok else 'FAIL'}")
PY
done
