#!/bin/bash
declare -A E
export OPENRADIOSS_PATH=/home/fernando/Build/OpenRadioss
export RAD_CFG_PATH=$OPENRADIOSS_PATH/hm_cfg_files
export RAD_H3D_PATH=$OPENRADIOSS_PATH/extlib/h3d/lib/linux64
export LD_LIBRARY_PATH="$OPENRADIOSS_PATH/extlib/h3d/lib/linux64:$OPENRADIOSS_PATH/extlib/hm_reader/linux64/:$LD_LIBRARY_PATH"
export OMP_NUM_THREADS=1
export FC=gfortran
STARTER=$OPENRADIOSS_PATH/exec/starter_linux64_gf
ENGINE=$OPENRADIOSS_PATH/exec/engine_linux64_gf
A2V=$OPENRADIOSS_PATH/Tools/exec/anim_to_vtk_linux64_gf
B=/home/fernando/Build/or_test/behaviours/JCRK.mfront
MFRONT=/home/fernando/Build/tfel-build/mfront/src/mfront
SDKROOT=/home/fernando/Build/OpenRadioss/Tools/userlib_sdk/userlib_sdk
SDK=$SDKROOT/linux64_gfortran

rm -rf wk && mkdir wk && cd wk
cp ../mfront_0000.rad .
cp ../mfront_phase1_0001.rad mfront_0001.rad


# build the library once
$MFRONT --build $B --interface=OpenRadioss --search-path="$SDK" -I "$SDK" > build.log 2>&1 || { echo "BUILD FAILED"; tail -3 build.log; exit 1; }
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

# starter
$STARTER -i mfront_0000.rad -np 1 > /dev/null 2>&1
[ -f mfront_0000_0001.rst ] || { echo "STARTER FAILED"; exit 1; }

# phase 1: engine deck named mfront (root must match), Tstop=0.0005
mkdir -p p1 && cp mfront_0001.rad p1/mfront_0001.rad
python3 -c "
s=open('p1/mfront_0001.rad').read()
s=s.replace('/RUN/mfront/1\n        0.001','/RUN/mfront/1\n        0.0005')
open('p1/mfront_0001.rad','w').write(s)"
cp mfront_0000_0001.rst libraduser_linux64.so p1/
cd p1
$ENGINE -nt 1 -i mfront_0001.rad > p1.log 2>&1
grep -a "TERMINATION" p1.log | head -1
C1=$(grep -a "TOTAL NUMBER OF CYCLES" mfront_0001.out | grep -oE "[0-9]+" | tail -1)
cd ..

# phase 2: restart from p1 rst (root mfront), full time
mkdir -p p2 && cp mfront_0000_0001.rst p2/ && cp mfront_0001.rad p2/mfront_0001.rad
python3 -c "
s=open('p2/mfront_0001.rad').read()
pass
open('p2/mfront_0001.rad','w').write(s)"
cp libraduser_linux64.so p2/
cd p2
$ENGINE -nt 1 -i mfront_0001.rad > p2.log 2>&1
grep -a "TERMINATION" p2.log | head -1
C2=$(grep -a "TOTAL NUMBER OF CYCLES" mfront_0001.out | grep -oE "[0-9]+" | tail -1)
cd ..

# full reference run
mkdir -p pf && cp mfront_0001.rad pf/mfront_0001.rad
cp mfront_0000_0001.rst libraduser_linux64.so pf/
cd pf
$ENGINE -nt 1 -i mfront_0001.rad > pf.log 2>&1
grep -a "TERMINATION" pf.log | head -1
CF=$(grep -a "TOTAL NUMBER OF CYCLES" mfront_0001.out | grep -oE "[0-9]+" | tail -1)
cd ..
echo "cycles: p1=$C1 p2=$C2 full=$CF"
# compare final stress + energy: restarted vs full
for d in p2 pf; do
  LASTA=$(ls -v $d/mfrontA[0-9][0-9][0-9] 2>/dev/null | tail -1)
  $A2V $LASTA > $d.vtk 2>/dev/null
  E[$d]=$(grep -aE "^ +[0-9]+ " $d/mfront_0001.out | tail -1 | awk '{print $7}')
done
s1=$(grep -aA3 "TENSORS 3DELEM_Stress" p2.vtk | tail -3 | tr -s ' ' '\n' | grep -v '^$' | tr '\n' ' ')
s2=$(grep -aA3 "TENSORS 3DELEM_Stress" pf.vtk | tail -3 | tr -s ' ' '\n' | grep -v '^$' | tr '\n' ' ')
python3 - "$s1" "$s2" "${E[p2]}" "${E[pf]}" <<'PY'
import sys
s1, s2 = sys.argv[1].split(), sys.argv[2].split()
e1, e2 = float(sys.argv[3]), float(sys.argv[4])
ds = [abs(float(a)-float(b))/max(abs(float(b)), 1e-30)*100 for a, b in zip(s1, s2) if b != 0 or a != 0]
print(f'I-ENERGY: restart={e1:.6g} full={e2:.6g} (diff {abs(e1-e2)/max(abs(e2),1e-30)*100:.4f}%)')
print(f'stress: max rel diff {max(ds) if ds else 0.0:.6f}% over {len(s1)} comps')
PY
