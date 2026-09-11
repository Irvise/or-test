#!/bin/bash
# Crystal relaxation suite: build decks (idempotent), run both law
# variants, gate the relaxation physics.
R=/home/fernando/Build/or_test/run_test.sh
HERE="$(cd "$(dirname "$0")" && pwd)"
FAIL=0
/usr/bin/python3 "$HERE/gen_decks.py" > /dev/null
../../../run_test.sh ../../../behaviours/MericCailletaudSingleCrystal.mfront \
  crystal_relax_n10_0000.rad crystal_relax_n10_0001.rad . > run_n10.log 2>&1
[ $? -ne 0 ] && { echo "crystal_relax_n10 FAILED"; tail -3 run_n10.log; FAIL=1; }
../../../run_test.sh ../../../behaviours/MericCailletaudSingleCrystalN30.mfront \
  crystal_relax_n30_0000.rad crystal_relax_n30_0001.rad . > run_n30.log 2>&1
[ $? -ne 0 ] && { echo "crystal_relax_n30 FAILED"; tail -3 run_n30.log; FAIL=1; }
/usr/bin/python3 "$HERE/check.py"
[ $? -ne 0 ] && FAIL=1
exit $FAIL
