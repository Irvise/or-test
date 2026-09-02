#!/bin/bash
declare -A CYC
R=/home/fernando/Build/or_test/run_test.sh
A2V=/home/fernando/Build/OpenRadioss/Tools/exec/anim_to_vtk_linux64_gf
for side in mfront native; do
  rm -rf wk && mkdir wk && cd wk
  cp ../${side}_0000.rad ${side}_0000.rad; cp ../${side}_0001.rad ${side}_0001.rad
  $R /home/fernando/Build/or_test/behaviours/JCRK.mfront ${side}_0000.rad ${side}_0001.rad . > run.log 2>&1
  [ $? -ne 0 ] && { echo "$side FAILED:"; tail -3 run.log; cd ..; exit 1; }
  CYC[$side]=$(grep -a "TOTAL NUMBER OF CYCLES" ${side}_0001.out | grep -oE "[0-9]+" | tail -1)
  mkdir -p ../${side}_anim && cp ${side}A[0-9]* ../${side}_anim/ 2>/dev/null; cp ${side}_0001.out ../${side}_anim/
  cd ..
done
echo "cycles: mfront=${CYC[mfront]} native=${CYC[native]}"
# compare stress at every frame
mx=0.0; nf=0
for a in $(ls -v mfront_anim/mfrontA[0-9][0-9][0-9]); do
  n=$(basename $a | grep -oE "[0-9]+")
  na=native_anim/nativeA$n
  [ -f "$na" ] || continue
  $A2V $a > /tmp/opencode/m.vtk 2>/dev/null
  $A2V $na > /tmp/opencode/n.vtk 2>/dev/null
  s1=$(grep -aA3 "TENSORS 3DELEM_Stress" /tmp/opencode/m.vtk | tail -3 | tr -s ' ' '\n' | grep -v '^$' | tr '\n' ' ')
  s2=$(grep -aA3 "TENSORS 3DELEM_Stress" /tmp/opencode/n.vtk | tail -3 | tr -s ' ' '\n' | grep -v '^$' | tr '\n' ' ')
  [ -z "$s1" ] && continue
  d=$(python3 -c "
s1='$s1'.split(); s2='$s2'.split()
diffs=[abs(float(a)-float(b))/max(abs(float(b)),1e-30)*100 for a,b in zip(s1,s2) if float(b)!=0 or float(a)!=0]
print(max(diffs) if diffs else 0.0)")
  nf=$((nf+1)); mx=$(python3 -c "import sys; print(max(float(sys.argv[1]), float(sys.argv[2])))" "$mx" "$d")
done
python3 -c "import sys; print(f'per-frame stress: max rel diff {float(sys.argv[1]):.6f}% over {sys.argv[2]} frames')" "$mx" "$nf"
