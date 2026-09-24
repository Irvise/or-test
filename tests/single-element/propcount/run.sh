#!/bin/bash
# Property-count stress test: 40 material properties as one array, the
# deck values crossing the list-directed READ line boundary repeatedly.
# Gate: the index-weighted sum is order-sensitive (f = sum(i*q[i])/sref);
# the final-frame stress must match the analytic elastic response.
R=/home/fernando/Build/or_test/run_test.sh
HERE="$(cd "$(dirname "$0")" && pwd)"
cd "$HERE" || exit 1
timeout 400 $R "$HERE/../../../behaviours/ManyProps.mfront" \
  propcount_0000.rad propcount_0001.rad . > run.log 2>&1
[ $? -ne 0 ] && { echo "PROPCOUNT RUN FAILED"; tail -3 run.log; exit 1; }
/usr/bin/python3 "$HERE/propcount_check.py"
