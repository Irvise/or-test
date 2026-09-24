#!/bin/bash
# Huang crystal law + native /FAIL/JOHNSON erosion pair:
#   plain  : huang_001 single brick, 10ms / 2mm uniaxial-strain ramp,
#            no /FAIL (runs to natural completion, 6032 cycles)
#   erode  : the same deck with /FAIL/JOHNSON consuming the law's DPLA
#            (gc, cumulative viscoplastic slip, wired through
#            gc.setGlossaryName("EquivalentViscoplasticStrain")).
#            D1=3e-05 matches the PHYSICAL gc scale of this loading
#            (gc peaks at ~5e-5, measured via the MFRONT_OR_DEBUG isv
#            dump); the criterion deletes the element right after yield
#            onset (~cycle 140).
# Gate: the erosion run terminates EARLY (element deleted) vs the plain
# run's natural cycle count, and neither run may trigger /DT/NODA/CST
# mass scaling. Demonstrates the crystal-law -> DPLA -> failure-model
# channel end to end on a physical trajectory.
#
# History: the original deck drove a FREE top face (no BCs) and blew up
# at yield onset (+134% added mass); its "early termination" was the
# blow-up tripping the failure model on garbage strains, and D=0.02
# could never fire on the physical gc (~5e-5). Deck fixed to the
# all-nodes-BC-fixed style 2026-09; see tests/deck_audit.py.
SUITE="$(cd $(dirname "$0")/../../.. && pwd)"   # repo root (self-contained)
export MFRONT_BIN="${MFRONT_BIN:-/home/fernando/Build/tfel-build/mfront/src/mfront}"
export OPENRADIOSS_PATH="${OPENRADIOSS_PATH:-/home/fernando/Build/OpenRadioss}"
export ANIM_TO_VTK="${ANIM_TO_VTK:-$OPENRADIOSS_PATH/Tools/exec/anim_to_vtk_linux64_gf}"
R=$SUITE/run_test.sh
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
# health check: no mass-scaling triggered in either run
for root in huang_001 huerode; do
  /usr/bin/python3 - "$root" <<'PY'
import re, sys
root = sys.argv[1]
out = open(f"{root}_0001.out", errors="ignore").read()
rows = re.findall(r"^ +\d+ +\S+ +\S+ NODE .*$", out, re.M)
mas = [float(r.split()[10]) for r in rows if len(r.split()) > 10]
if mas and max(abs(m) for m in mas) > 1e-12:
    print(f"{root}: MASS SCALING TRIGGERED (max {max(abs(m) for m in mas)})")
    sys.exit(1)
PY
  [ $? -ne 0 ] && FAIL=1
done
exit $FAIL