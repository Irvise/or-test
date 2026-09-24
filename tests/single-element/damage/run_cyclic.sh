#!/bin/bash
# Cyclic-damage gate: tension-compression-tension with growing amplitude
# (+0.6%, -0.8%, +1.0%) on the isotropic-damage law. The damage (von Mises
# equivalent strain, signless) grows monotonically across the reversals;
# the per-frame stress must match the analytic (1-d) E eps through both
# sign reversals (the interface reversal path), and the segment peaks
# must match at their own measured strain.
R=/home/fernando/Build/or_test/run_test.sh
HERE="$(cd "$(dirname "$0")" && pwd)"
cd "$HERE" || exit 1
timeout 400 $R "$HERE/../../../behaviours/IsotropicDamageHookeOR.mfront" \
  dmgcyc_0000.rad dmgcyc_0001.rad . > run_cyc.log 2>&1
[ $? -ne 0 ] && { echo "CYCLIC RUN FAILED"; tail -3 run_cyc.log; exit 1; }
/usr/bin/python3 "$HERE/cyclic_check.py"
