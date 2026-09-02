#!/bin/bash
# Rate sweep r0..r3 (5e5 .. 5e2 /s): mfront vs native comparison.
# Run from the rates/ directory.
declare -A E S CYC
cd "$(dirname "$0")"
for c in r0 r1 r2 r3; do
  R=/home/fernando/Build/or_test/run_test.sh
  A2V=/home/fernando/Build/OpenRadioss/Tools/exec/anim_to_vtk_linux64_gf
  for side in mfront native; do
    rm -rf wk && mkdir wk && cd wk
    cp ../${side}_${c}_0000.rad ${side}_0000.rad
    cp ../${side}_${c}_0001.rad ${side}_0001.rad
    $R /home/fernando/Build/or_test/behaviours/JCRK.mfront ${side}_0000.rad ${side}_0001.rad . > run.log 2>&1
    [ $? -ne 0 ] && { echo "$side FAILED:"; tail -3 run.log; cd ..; exit 1; }
    E[$side]=$(grep -a "0.000" ${side}_0001.out | grep -aE "^ +[0-9]+ +0\." | tail -1 | awk '{print $7}')
    LASTA=$(ls -v ${side}A[0-9][0-9][0-9] | tail -1)
    $A2V $LASTA > $side.vtk 2>/dev/null
    S[$side]=$(grep -aA3 "TENSORS 3DELEM_Stress" $side.vtk | tail -3 | tr -s ' ' '\n' | grep -v '^$' | tr '\n' ' ')
    CYC[$side]=$(grep -a "TOTAL NUMBER OF CYCLES" ${side}_0001.out | grep -oE "[0-9]+" | tail -1)
    cd ..
  done
  python3 - <<PY
e1,e2=${E[mfront]},${E[native]}
d=abs(e1-e2)/max(abs(e2),1e-30)*100
s1="${S[mfront]}".split(); s2="${S[native]}".split()
diffs=[abs(float(a)-float(b))/max(abs(float(b)),1e-30)*100 for a,b in zip(s1,s2) if float(b)!=0 or float(a)!=0]
mx=max(diffs) if diffs else 0.0
rate=[5e5,5e4,5e3,5e2]
print(f"$c ({rate['r0 r1 r2 r3'.split().index('$c')]:.0e}/s): cycles ${CYC[mfront]} vs ${CYC[native]} | "
      f"I-ENERGY {e1:.6g} vs {e2:.6g} ({d:.4f}%) | stress max diff {mx:.6f}%")
PY
done
