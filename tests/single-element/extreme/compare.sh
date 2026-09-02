#!/bin/bash
# Compare MFront vs native for one extreme test case
# Usage: ./compare.sh <prefix> <behaviour.mfront>
# Expects <prefix>_0000.rad for both mfront_ and native_ in CWD.
# Metrics: final-cycle I-ENERGY + element stress tensor of last animation frame
declare -A E S CYC
P="$1"; B="$2"
R=/home/fernando/Build/or_test/run_test.sh
A2V=/home/fernando/Build/OpenRadioss/Tools/exec/anim_to_vtk_linux64_gf

for side in mfront native; do
  rm -rf build_wk && mkdir build_wk && cd build_wk
  cp ../${side}_${P}_0000.rad ${side}_0000.rad
  cp ../${side}_${P}_0001.rad ${side}_0001.rad
  $R "$B" ${side}_0000.rad ${side}_0001.rad . > run.log 2>&1
  if [ $? -ne 0 ]; then
    echo "$side FAILED:"; tail -3 run.log; cd ..; exit 1
  fi
  # last cycle-table row: 11+ numeric fields, cycle col then time in E-notation
  E[$side]=$(grep -aE "^ +[0-9]+ +[0-9]\.[0-9]+E-[0-9]+ +[0-9]\.[0-9]+E-[0-9]+ +NODE +1 " ${side}_0001.out | tail -1 | awk '{print $7}')
  # last animation frame -> vtk -> element stress tensor
  LASTA=$(ls -v ${side}A[0-9][0-9][0-9] | tail -1)
  $A2V $LASTA > $side.vtk 2>/dev/null
  S[$side]=$(grep -aA3 "TENSORS 3DELEM_Stress" $side.vtk | tail -3 | tr -s ' ' '\n' | grep -v '^$' | tr '\n' ' ')
  CYC[$side]=$(grep -a "TOTAL NUMBER OF CYCLES" ${side}_0001.out | grep -oE "[0-9]+" | tail -1)
  cd ..
done

if [ -z "${E[mfront]}" ] || [ -z "${E[native]}" ]; then
  echo "$P: energy extraction FAILED (no cycle-table row found)"; exit 1
fi
python3 - <<PY
e1,e2=${E[mfront]},${E[native]}
d=abs(e1-e2)/max(abs(e2),1e-30)*100
s1="${S[mfront]}".split(); s2="${S[native]}".split()
mxab = max([max(abs(float(a)),abs(float(b))) for a,b in zip(s1,s2)] or [0])
diffs=[abs(float(a)-float(b))/max(abs(float(b)),1e-30)*100 for a,b in zip(s1,s2) if max(abs(float(a)),abs(float(b))) > 1e-9*mxab]
mx=max(diffs) if diffs else 0.0
print(f"$P: cycles mfront=${CYC[mfront]} native=${CYC[native]} | "
      f"I-ENERGY {e1:.6g} vs {e2:.6g} (diff {d:.4f}%) | "
      f"stress: max rel diff {mx:.6f}% over {len(s1)} comps")
PY
