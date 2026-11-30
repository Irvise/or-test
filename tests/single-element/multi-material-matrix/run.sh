#!/bin/bash
OR_TEST_ROOT="${OR_TEST_ROOT:-$(git -C "$(dirname "${BASH_SOURCE[0]}")" rev-parse --show-toplevel 2>/dev/null)}"
if [ -z "$OR_TEST_ROOT" ]; then
    echo "or_test: cannot locate the repository root; run from a git checkout" >&2
    return 1 2>/dev/null || exit 1
fi
. "$OR_TEST_ROOT/tests/lib/env.sh"
# Multi-material matrix: THREE numbered behaviours with MIXED
# formulations in ONE dynamic user library:
#   USER01 ElasticityN1  - small-strain isotropic elasticity (Ismstr=1)
#   USER02 OgdenN2       - finite-strain Ogden hyperelasticity (Ismstr=10)
#   USER03 OrthoHookeN3  - orthotropic elasticity, 9 constants (Ismstr=1)
# Each law drives its own single-brick deck; the decks are run directly
# with the starter/engine (run_test.sh would rebuild a one-behaviour
# library per deck and overwrite the shared libraduser_linux64.so).
#
# Gates: restart file written by each starter, engine exit 0, cycles > 0,
# all three openradioss_luserNN_interface symbols defined (and none
# undefined), and finite, non-zero, pairwise-distinct final metrics.
set -u
or_require_mfront || exit 1
or_require_solver || exit 1
or_require_sdk || exit 1
or_require_anim_to_vtk || exit 1

HERE="$(cd "$(dirname "$0")" && pwd)"
TOOL="$OR_TEST_ROOT/tests/tools/mfrontrun.py"
STARTER="$OPENRADIOSS_PATH/exec/starter_linux64_gf"
ENGINE="$OPENRADIOSS_PATH/exec/engine_linux64_gf"
LIB="$HERE/libraduser_linux64.so"

# --- [1/2] build the one shared library (if missing or stale) -----------
STAMP="$HERE/lib/.mfront-build-stamp"
if [ "${OR_TEST_REBUILD:-0}" = "1" ] || [ ! -f "$LIB" ] || \
   [ ! -f "$STAMP" ] || [ "$MFRONT_BIN" -nt "$STAMP" ] || \
   [ -n "$(find "$HERE/lib" -maxdepth 1 \( -name '*.mfront' -o -name 'build.sh' \) \
            -newer "$LIB" -print -quit)" ]; then
  echo "=== [1/2] building the multi-material user library ==="
  ( cd "$HERE/lib" && ./build.sh ) || { echo "FAILED: library build"; exit 1; }
else
  echo "=== [1/2] reusing $LIB ==="
fi

# --- [2/2] run the three single-brick decks ------------------------------
declare -A MCYCLES MENERGY MSTRESS
FAIL=0

rm -rf "$HERE/wk"
mkdir -p "$HERE/wk"

run_case() {
  local name=$1 root=$2 law=$3 d="$HERE/wk/$1" rc lasta line
  echo "--- $name ($root, /MAT/USER$law) ---"
  rm -rf "$d"
  mkdir -p "$d"
  cp "$HERE/${root}_0000.rad" "$HERE/${root}_0001.rad" "$d/"
  # the solvers resolve the user library from the working directory
  cp "$LIB" "$d/libraduser_linux64.so"

  ( cd "$d" && "$STARTER" -i "${root}_0000.rad" -np 1 > starter.log 2>&1 )
  if [ ! -f "$d/${root}_0000_0001.rst" ]; then
    echo "  FAILED: no restart file (${root}_0000_0001.rst)"
    grep -a "ERROR" "$d/${root}_0000.out" 2>/dev/null | tail -3
    return 1
  fi
  echo "  starter OK (${root}_0000_0001.rst)"

  ( cd "$d" && "$ENGINE" -nt 1 -i "${root}_0001.rad" > engine.log 2>&1 )
  rc=$?
  if [ "$rc" -ne 0 ]; then
    echo "  FAILED: engine exit $rc"
    grep -a "ERROR" "$d/${root}_0001.out" 2>/dev/null | tail -3
    return 1
  fi
  echo "  engine OK (exit 0)"

  line=$(grep -a "TOTAL NUMBER OF CYCLES" "$d/${root}_0001.out" | tail -1)
  [ -n "$line" ] || { echo "  FAILED: no cycle table"; return 1; }
  echo "  $line"

  lasta=$(ls -v "$d/${root}"A[0-9][0-9][0-9] 2>/dev/null | tail -1)
  if [ -n "$lasta" ]; then
    line=$("$PYTHON" "$TOOL" metrics "$d/${root}_0001.out" "$lasta")
  else
    line=$("$PYTHON" "$TOOL" metrics "$d/${root}_0001.out")
  fi
  [ -n "$line" ] || { echo "  FAILED: no metrics"; return 1; }
  echo "  metrics: $line"

  MCYCLES[$name]=$(sed -n 's/.*cycles=\([0-9][0-9]*\).*/\1/p' <<<"$line")
  MENERGY[$name]=$(sed -n 's/.*energy=\([^ ]*\).*/\1/p' <<<"$line")
  MSTRESS[$name]=$(sed -n 's/.*stress=\(.*\)/\1/p' <<<"$line")
  [ -n "${MCYCLES[$name]}" ] && [ -n "${MENERGY[$name]}" ] && \
    [ -n "${MSTRESS[$name]}" ] || { echo "  FAILED: incomplete metrics"; return 1; }
  return 0
}

for spec in "elastic small_plast 01" "fs mfront 02" "ortho ortho 03"; do
  run_case $spec || FAIL=1
done

# --- law-number resolution ----------------------------------------------
echo "--- /MAT/USER law number resolution ---"
for n in 01 02 03; do
  if nm "$LIB" 2>/dev/null | grep -qE "[tTwW] openradioss_luser${n}_interface$"; then
    echo "  openradioss_luser${n}_interface: defined"
  else
    echo "  FAILED: openradioss_luser${n}_interface is not defined in the library"
    FAIL=1
  fi
done
if nm "$LIB" 2>/dev/null | grep -qE "U openradioss_luser[0-9]+_interface$"; then
  echo "  FAILED: undefined openradioss_luserNN_interface symbol:"
  nm "$LIB" | grep -E "U openradioss_luser[0-9]+_interface$"
  FAIL=1
else
  echo "  no undefined openradioss_luserNN_interface symbol"
fi

# --- final-metric sanity: non-zero, finite, pairwise distinct -----------
echo "--- final metric checks ---"
M_ELASTIC_CYCLES="${MCYCLES[elastic]:-}" M_ELASTIC_ENERGY="${MENERGY[elastic]:-}" M_ELASTIC_STRESS="${MSTRESS[elastic]:-}" \
M_FS_CYCLES="${MCYCLES[fs]:-}" M_FS_ENERGY="${MENERGY[fs]:-}" M_FS_STRESS="${MSTRESS[fs]:-}" \
M_ORTHO_CYCLES="${MCYCLES[ortho]:-}" M_ORTHO_ENERGY="${MENERGY[ortho]:-}" M_ORTHO_STRESS="${MSTRESS[ortho]:-}" \
"$PYTHON" - <<'PY' || FAIL=1
import math
import os

cases = ("elastic", "fs", "ortho")
data = {}
for name in cases:
    try:
        cycles = int(os.environ[f"M_{name.upper()}_CYCLES"])
        energy = float(os.environ[f"M_{name.upper()}_ENERGY"])
        stress = [float(x) for x in
                  os.environ[f"M_{name.upper()}_STRESS"].split(",")]
    except (KeyError, ValueError) as exc:
        print(f"  FAILED: {name}: cannot parse metrics ({exc})")
        raise SystemExit(1)
    if cycles <= 0:
        print(f"  FAILED: {name}: cycles={cycles} (must be > 0)")
        raise SystemExit(1)
    if not math.isfinite(energy) or energy == 0.0:
        print(f"  FAILED: {name}: energy={energy} (must be finite and non-zero)")
        raise SystemExit(1)
    if len(stress) != 9 or not all(math.isfinite(s) for s in stress):
        print(f"  FAILED: {name}: bad stress tensor {stress}")
        raise SystemExit(1)
    if max(abs(s) for s in stress) == 0.0:
        print(f"  FAILED: {name}: all-zero stress tensor")
        raise SystemExit(1)
    print(f"  {name}: cycles={cycles} energy={energy:g} "
          f"max|stress|={max(abs(s) for s in stress):g}")
    data[name] = stress

for i, a in enumerate(cases):
    for b in cases[i + 1:]:
        scale = max(max(abs(s) for s in data[a]),
                    max(abs(s) for s in data[b]))
        diff = max(abs(x - y) for x, y in zip(data[a], data[b]))
        if diff <= 0.01 * scale:
            print(f"  FAILED: {a} and {b} stress tensors are not distinct "
                  f"(max diff {diff:g} vs scale {scale:g})")
            raise SystemExit(1)
        print(f"  {a} vs {b}: stress max difference {diff / scale * 100:.1f}%")
PY

echo
if [ "$FAIL" -ne 0 ]; then
  echo "MULTI-MATERIAL-MATRIX FAILED"
  exit 1
fi
echo "MULTI-MATERIAL-MATRIX PASSED (3 laws, 1 library, 3 decks)"
