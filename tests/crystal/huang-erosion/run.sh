#!/bin/bash
# Huang crystal law + native /FAIL/JOHNSON erosion pair:
#   plain  : huang_001 single brick (the schmid [001] deck, no /FAIL)
#   erode  : the same deck with /FAIL/JOHNSON (D=0.02) consuming the
#            law's DPLA (gc, cumulative viscoplastic slip, wired through
#            gc.setGlossaryName("EquivalentViscoplasticStrain"))
# Gate: the erosion run terminates EARLY (element deleted) vs the plain
# run's natural cycle count. Demonstrates the crystal-law -> DPLA ->
# failure-model channel end to end.
R=/home/fernando/Build/or_test/run_test.sh
HERE="$(cd "$(dirname "$0")" && pwd)"
BEH=$HERE/../../../behaviours/HuangSingleCrystal.mfront
FAIL=0
for root in huang_001 huerode; do
  echo "--- $root ---"
  timeout 900 $R "$BEH" ${root}_0000.rad ${root}_0001.rad . > run_${root}.log 2>&1
  [ $? -ne 0 ] && { echo "$root FAILED"; tail -3 run_${root}.log; FAIL=1; }
done
[ $FAIL -ne 0 ] && exit 1
N_PLAIN=$(grep -a "TOTAL NUMBER OF CYCLES" huang_001_0001.out | grep -oE '[0-9]+' | tail -1)
N_ERO=$(grep -a "TOTAL NUMBER OF CYCLES" huerode_0001.out | grep -oE '[0-9]+' | tail -1)
echo "plain cycles=$N_PLAIN  erosion cycles=$N_ERO"
if [ "${N_ERO:-99999}" -lt "$((N_PLAIN * 4 / 5))" ]; then
  echo "EROSION CHECK PASSED"
else
  echo "EROSION CHECK FAILED (no early termination)"
  FAIL=1
fi
exit $FAIL