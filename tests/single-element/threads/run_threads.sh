#!/bin/bash
declare -A E S CYC
R=/home/fernando/Build/or_test/run_test.sh
A2V=/home/fernando/Build/OpenRadioss/Tools/exec/anim_to_vtk_linux64_gf
for nt in 1 4; do
  rm -rf wk && mkdir wk && cd wk
  cp ../mfront_0000.rad mfront_0000.rad
  cp ../mfront_0001.rad mfront_0001.rad
  OMP_NUM_THREADS=$nt $R /home/fernando/Build/or_test/behaviours/JCRK.mfront mfront_0000.rad mfront_0001.rad . > run.log 2>&1
  [ $? -ne 0 ] && { echo "nt=$nt FAILED:"; tail -3 run.log; cd ..; exit 1; }
  CYC[$nt]=$(grep -a "TOTAL NUMBER OF CYCLES" mfront_0001.out | grep -oE "[0-9]+" | tail -1)
  E[$nt]=$(grep -aE "^ +[0-9]+ " mfront_0001.out | tail -1 | awk '{print $7}')
  LASTA=$(ls -v mfrontA[0-9][0-9][0-9] | tail -1)
  $A2V $LASTA > nt$nt.vtk 2>/dev/null
  S[$nt]=$(grep -aA3 "TENSORS 3DELEM_Stress" nt$nt.vtk | tail -3 | tr -s ' ' '\n' | grep -v '^$' | tr '\n' ' ')
  cp $LASTA ../nt$nt.anim 2>/dev/null
  cd ..
done
python3 - "${S[1]}" "${S[4]}" "${E[1]}" "${E[4]}" "${CYC[1]}" "${CYC[4]}" <<'PY'
import sys
s1, s2 = sys.argv[1].split(), sys.argv[2].split()
e1, e2 = float(sys.argv[3]), float(sys.argv[4])
c1, c2 = sys.argv[5], sys.argv[6]
ds = [abs(float(a)-float(b)) for a, b in zip(s1, s2)]
print(f'cycles: nt1={c1} nt4={c2} | I-ENERGY {e1} vs {e2} (abs diff {abs(e1-e2):.3g})')
print(f'stress: max abs diff {max(ds) if ds else 0.0:.4g} MPa over {len(s1)} comps')
PY
