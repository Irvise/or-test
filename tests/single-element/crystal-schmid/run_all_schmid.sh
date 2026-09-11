#!/bin/bash
# Run the six crystal-schmid single-element cases (FCC and BCC laws) and
# gate the physics checks (crystallographic duality, [001] uniaxiality,
# cycle-count equality). See check.py for the scope of the gates.
R=/home/fernando/Build/or_test/run_test.sh
HERE="$(cd "$(dirname "$0")" && pwd)"
FCC=$HERE/../../../behaviours/MericCailletaudSingleCrystal.mfront
BCC=$HERE/../../../behaviours/MericCailletaudBCCSingleCrystal.mfront
FAIL=0
for lattice in fcc bcc; do
  BEH=$FCC
  [ "$lattice" = bcc ] && BEH=$BCC
  for axis in 001 011 111; do
    ROOT="${lattice}_${axis}"
    echo "--- $ROOT ---"
    $R "$BEH" ${ROOT}_0000.rad ${ROOT}_0001.rad . > run_${ROOT}.log 2>&1
    [ $? -ne 0 ] && { echo "$ROOT FAILED"; tail -3 run_${ROOT}.log; FAIL=1; }
  done
done
/usr/bin/python3 "$HERE/check.py"
[ $? -ne 0 ] && FAIL=1
exit $FAIL
