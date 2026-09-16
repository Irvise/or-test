#!/bin/bash
# Run the crystal-schmid single-element cases (FCC, BCC, HCP and Huang
# laws) and gate the physics checks (crystallographic duality, [001]
# uniaxiality, cycle-count equality). See check.py for the scope.
R=/home/fernando/Build/or_test/run_test.sh
HERE="$(cd "$(dirname "$0")" && pwd)"
BEHAVIOURS=/home/fernando/Build/or_test/behaviours
FAIL=0
for lattice in fcc bcc hcp huang; do
  case $lattice in
    fcc)   B=$BEHAVIOURS/MericCailletaudSingleCrystal.mfront ;;
    bcc)   B=$BEHAVIOURS/MericCailletaudBCCSingleCrystal.mfront ;;
    hcp)   B=$BEHAVIOURS/MericCailletaudHCPSingleCrystal.mfront ;;
    huang) B=$BEHAVIOURS/HuangSingleCrystal.mfront ;;
  esac
  for axis in 001 011 111; do
    [ "$lattice" = "hcp" ] && [ "$axis" != "001" ] && continue
    [ "$lattice" = "huang" ] && [ "$axis" != "001" ] && [ "$axis" != "111" ] && continue
    ROOT="${lattice}_${axis}"
    echo "--- $ROOT ---"
    OMP_NUM_THREADS="${SCHMID_NTHREADS:-8}" \
      $R "$B" ${ROOT}_0000.rad ${ROOT}_0001.rad . > run_${ROOT}.log 2>&1
    [ $? -ne 0 ] && { echo "$ROOT FAILED"; tail -3 run_${ROOT}.log; FAIL=1; }
  done
done
/usr/bin/python3 "$HERE/check.py"
[ $? -ne 0 ] && FAIL=1
exit $FAIL
