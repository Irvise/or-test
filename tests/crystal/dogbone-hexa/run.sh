#!/bin/bash
# Structured-hexa single-crystal bar pair: crystal [001] along the pull
# (/PROP/SOLID, Ismstr=10) vs crystal [111] along the pull
# (/PROP/TYPE6 + /SKEW/FIX), then the Schmid-ratio physics check.
# Mesh: pure-Python structured hexa8 grid (gen_decks.py).
R=/home/fernando/Build/or_test/run_test.sh
HERE="$(cd "$(dirname "$0")" && pwd)"
BEH=$HERE/../../../behaviours/MericCailletaudSingleCrystal.mfront
FAIL=0
for v in ax001 ax111; do
  echo "--- hexbar_$v ---"
  $R "$BEH" hexbar_${v}_0000.rad hexbar_${v}_0001.rad . > run_$v.log 2>&1
  [ $? -ne 0 ] && { echo "hexbar_$v FAILED"; tail -3 run_$v.log; FAIL=1; }
done
/usr/bin/python3 "$HERE/check.py"
[ $? -ne 0 ] && FAIL=1
exit $FAIL