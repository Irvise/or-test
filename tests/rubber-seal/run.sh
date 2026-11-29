#!/bin/bash
OR_TEST_ROOT="${OR_TEST_ROOT:-$(git -C "$(dirname "${BASH_SOURCE[0]}")" rev-parse --show-toplevel 2>/dev/null)}"
if [ -z "$OR_TEST_ROOT" ]; then
    echo "or_test: cannot locate the repository root; run from a git checkout" >&2
    return 1 2>/dev/null || exit 1
fi
. "$OR_TEST_ROOT/tests/lib/env.sh"
# Rubber-seal geometry test: Ogden hyperelastic rubber (USER01) against
# a shell surface with /INTER/TYPE7 contact, a per-node geometric
# joint-setting displacement (/IMPDISP/FGEO), then the 4 ms settling.
# First wiring (2026-09): gates on normal termination + zero nodal
# mass scaling + a finite final stress; no analytic reference yet.
HERE="$(cd "$(dirname "$0")" && pwd)"
SUITE="$OR_TEST_ROOT"
set -o pipefail
cd "$HERE" || exit 1
rm -rf wk && mkdir wk && cd wk || exit 1
cp ../RUBBER_SEAL_IMPDISP_GEOM_0000.rad rs_0000.rad
cp ../RUBBER_SEAL_IMPDISP_GEOM_0001.rad rs_0001.rad
timeout 3600 "$SUITE/run_test.sh" ../Ogden.mfront rs_0000.rad rs_0001.rad . > run.log 2>&1
rc=$?
if [ $rc -ne 0 ]; then
  echo "RUBBER-SEAL FAILED"; tail -3 run.log; exit 1
fi
N=$(grep -a "TOTAL NUMBER OF CYCLES" rs_0001.out | grep -oE '[0-9]+' | tail -1)
echo "seal cycles=$N"
# health check: no nodal mass scaling (a hyperelastic contact run must
# not be tamed by /DT/NODA/CST)
"$PYTHON" - <<'PY' || exit 1
import re, sys
out = open("rs_0001.out", errors="ignore").read()
rows = re.findall(r"^ +\d+ +\S+ +\S+ NODE .*$", out, re.M)
mas = [float(r.split()[10]) for r in rows if len(r.split()) > 10]
if mas and max(abs(m) for m in mas) > 1e-12:
    print(f"RUBBER-SEAL FAILED: mass scaling triggered "
          f"(max {max(abs(m) for m in mas)})")
    sys.exit(1)
# final stress must be finite
last = rows[-1].split()
ien = float(last[6])
if ien != ien or abs(ien) > 1e30:
    print("RUBBER-SEAL FAILED: non-final energy")
    sys.exit(1)
print(f"final I-ENERGY={ien:.5g} EXT-WORK={last[9]}")
PY
echo "RUBBER-SEAL CHECK PASSED"
