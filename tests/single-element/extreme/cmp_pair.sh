#!/bin/bash
declare -A E S CYC
# Compare mfront vs native decks for one case with a given behaviour.
# Usage: ./cmp_pair.sh <prefix> <behaviour.mfront>
# decks: <prefix>/{mfront,native}_0000.rad etc? Actually mfront_<prefix>_0000.rad
P="$1"; B="$2"
R=/home/fernando/Build/or_test/run_test.sh
A2V=/home/fernando/Build/OpenRadioss/Tools/exec/anim_to_vtk_linux64_gf
for side in mfront native; do
  rm -rf cw_$side && mkdir cw_$side && cd cw_$side
  cp ../${side}_${P}_0000.rad ${side}_0000.rad
  cp ../${side}_${P}_0001.rad ${side}_0001.rad
  timeout 280 $R "$B" ${side}_0000.rad ${side}_0001.rad . > run.log 2>&1
  if [ $? -ne 0 ]; then echo "$side FAILED"; tail -3 run.log; cd ..; exit 1; fi
  E[$side]=$(grep -aE "^ +[0-9]+ " ${side}_0001.out | grep -aE 'NODE' | awk 'NF>=12' | tail -1 | awk '{print $7}')
  LASTA=$(ls -v ${side}A[0-9][0-9][0-9] | tail -1)
  timeout 60 $A2V $LASTA > $side.vtk 2>/dev/null
  S[$side]=$(grep -aA3 "TENSORS 3DELEM_Stress" $side.vtk | tail -3 | tr -s ' ' '\n' | grep -v '^$' | tr '\n' ' ')
  CYC[$side]=$(grep -a "TOTAL NUMBER OF CYCLES" ${side}_0001.out | grep -oE "[0-9]+" | tail -1)
  cd ..
done
python3 - "${P}" "${E[mfront]}" "${E[native]}" "${S[mfront]}" "${S[native]}" "${CYC[mfront]}" "${CYC[native]}" <<'PY'
import sys
p, e1, e2, s1s, s2s, c1, c2 = sys.argv[1:8]
e1, e2 = float(e1), float(e2)
d = abs(e1-e2)/max(abs(e2),1e-30)*100
s1 = [float(x) for x in s1s.split()]
s2 = [float(x) for x in s2s.split()]
mxab = max([max(abs(a),abs(b)) for a,b in zip(s1,s2)] or [0])
diffs = [abs(a-b)/max(mxab,1e-30)*100 for a,b in zip(s1,s2)]
mx = max(diffs) if diffs else 0.0
flag = "" if (d < 5 and mx < 5) else "  <-- CHECK"
print(f"{p}: cycles {c1} vs {c2} | E {e1:.5g} vs {e2:.5g} ({d:.3f}%) | stress max {mx:.3f}%{flag}")
PY
