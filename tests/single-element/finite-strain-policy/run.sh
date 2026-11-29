#!/bin/bash
# Finite-strain volumetric-policy matrix.
#
# OgdenLog uses Wv = K/2*(ln J)^2, deliberately different from the
# native K/2*(J-1)^2 pressure.  Running the same law under the default
# 'native' policy (replace the hydrostatic stress by K*(1-rho/rho0)) and
# under '@OpenRadiossVolumetricCorrection behaviour' must therefore give
# measurably different results — this proves the policy is wired.
#
# A second check runs the same finite-strain law with Ismstr=12: the
# engine does not export FPS for that flag, so the interface must abort
# with the FPS/Ismstr=10 diagnostic exactly once.
OR_TEST_ROOT="${OR_TEST_ROOT:-$(git -C "$(dirname "${BASH_SOURCE[0]}")" rev-parse --show-toplevel 2>/dev/null)}"
if [ -z "$OR_TEST_ROOT" ]; then
    echo "or_test: cannot locate the repository root; run from a git checkout" >&2
    return 1 2>/dev/null || exit 1
fi
. "$OR_TEST_ROOT/tests/lib/env.sh"
set -u
or_require_mfront || exit 1
or_require_solver || exit 1
or_require_sdk || exit 1
or_require_anim_to_vtk || exit 1

HERE="$(cd "$(dirname "$0")" && pwd)"
R="$OR_TEST_ROOT/run_test.sh"
TOOL="$OR_TEST_ROOT/tests/tools/mfrontrun.py"
export OMP_NUM_THREADS=1
FAIL=0

metrics() { # dir
    local dir=$1
    local lasta
    lasta=$(ls -v "$dir"/mfrontA[0-9][0-9][0-9] 2>/dev/null | tail -1)
    if [ -n "$lasta" ]; then
        "$PYTHON" "$TOOL" metrics "$dir/mfront_0001.out" "$lasta"
    else
        "$PYTHON" "$TOOL" metrics "$dir/mfront_0001.out"
    fi
}

echo "=== native volumetric policy ==="
if ( cd "$HERE/native" &&
     "$R" "$HERE/OgdenLogNative.mfront" mfront_0000.rad \
         mfront_0001.rad . > run.log 2>&1 ); then
    echo "  run OK"
    NATIVE=$(metrics "$HERE/native")
    echo "  $NATIVE"
else
    echo "  native run FAILED"
    tail -5 "$HERE/native/run.log"
    FAIL=1
fi

echo "=== behaviour volumetric policy ==="
if ( cd "$HERE/behaviour" &&
     "$R" "$HERE/OgdenLogBehaviour.mfront" mfront_0000.rad \
         mfront_0001.rad . > run.log 2>&1 ); then
    echo "  run OK"
    BEHAVIOUR=$(metrics "$HERE/behaviour")
    echo "  $BEHAVIOUR"
else
    echo "  behaviour run FAILED"
    tail -5 "$HERE/behaviour/run.log"
    FAIL=1
fi

if [ -n "${NATIVE:-}" ] && [ -n "${BEHAVIOUR:-}" ]; then
    if "$PYTHON" - "$NATIVE" "$BEHAVIOUR" <<'PY'
import math
import sys

def parse(line):
    d = {}
    for tok in line.split()[1:]:
        if "=" in tok:
            k, v = tok.split("=", 1)
            d[k] = v
    return d

a = parse(sys.argv[1])
b = parse(sys.argv[2])
if a.get("cycles") != b.get("cycles"):
    print(f"  FAILED: cycles differ: {a.get('cycles')} vs {b.get('cycles')}")
    raise SystemExit(1)
e1, e2 = float(a["energy"]), float(b["energy"])
if not (math.isfinite(e1) and math.isfinite(e2)):
    print("  FAILED: non-finite energy")
    raise SystemExit(1)
s1 = [float(x) for x in a["stress"].split(",")]
s2 = [float(x) for x in b["stress"].split(",")]
scale = max(max(abs(x) for x in s1), max(abs(x) for x in s2), 1e-30)
sdiff = max(abs(x - y) for x, y in zip(s1, s2)) / scale * 100.0
ediff = abs(e1 - e2) / max(abs(e1), abs(e2), 1e-30) * 100.0
print(f"  policy difference: energy {ediff:.2f}%, stress {sdiff:.2f}%")
if max(ediff, sdiff) < 2.0:
    print("  FAILED: policy difference is below 2% (policy not observable)")
    raise SystemExit(1)
PY
    then
        echo "  policy is observable: PASS"
    else
        echo "  policy check: FAIL"
        FAIL=1
    fi
fi

echo "=== Ismstr=12 FPS guard ==="
if ( cd "$HERE/ismstr12" &&
     "$R" "$HERE/OgdenLogNative.mfront" mfront_0000.rad \
         mfront_0001.rad . > run.log 2>&1 ); then
    echo "  FAILED: Ismstr=12 run unexpectedly succeeded"
    FAIL=1
else
    n=$(grep -a -c 'deformation gradient (FPS)' "$HERE/ismstr12/engine.log" || true)
    if [ "$n" -eq 1 ] &&
       grep -aq 'ERROR TERMINATION' "$HERE/ismstr12/engine.log" &&
       ! grep -aq 'Segmentation' "$HERE/ismstr12/engine.log"; then
        echo "  Ismstr=12 aborts once with the FPS diagnostic: PASS"
    else
        echo "  FAILED: FPS diagnostic count=$n"
        tail -6 "$HERE/ismstr12/engine.log"
        FAIL=1
    fi
fi

echo
if [ "$FAIL" -ne 0 ]; then
    echo "FINITE-STRAIN-POLICY FAILED"
    exit 1
fi
echo "FINITE-STRAIN-POLICY PASSED"
