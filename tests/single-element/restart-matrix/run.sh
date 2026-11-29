#!/bin/bash
OR_TEST_ROOT="${OR_TEST_ROOT:-$(git -C "$(dirname "${BASH_SOURCE[0]}")" rev-parse --show-toplevel 2>/dev/null)}"
if [ -z "$OR_TEST_ROOT" ]; then
    echo "or_test: cannot locate the repository root; run from a git checkout" >&2
    return 1 2>/dev/null || exit 1
fi
. "$OR_TEST_ROOT/tests/lib/env.sh"
# Restart-continuity matrix for the MFront/OpenRadioss interface.
#
# For each formulation the run is stopped half-way, resumed from the
# phase-1 .rst, and compared with a single-shot full run:
#
#   p1 : starter + phase engine deck (/RUN Tstop = phase time), built and
#        run through the standard run_test.sh harness.  Produces the
#        half-time state <root>_0001_0001.rst.
#   p2 : engine restart from p1's end state (the phase .rst is renamed to
#        the <root>_0000_0001.rst pickup name of /RUN/<root>/1), full Tstop
#   pf : engine single-shot full run from the starter's .rst (reference)
#
# Gates per case:
#   - p2 vs pf through mfrontrun.py pair: final I-ENERGY and final-frame
#     stress must agree.  The cycle counts are NOT comparable (a restarted
#     engine numbers the cycle table from zero for the new leg), so the
#     pair cycle tolerance is left wide and the cumulative accounting is
#     checked explicitly: cycles(p1) + cycles(p2) == cycles(pf).
#   - the comparison legs set /PRINT/1 so the last cycle-table row is the
#     final state; the pair energy metric reads that row.
#   - damage: p2's engine log must contain the element-deletion message.
#
# The work trees live in wk/<case>/ (p1 files at the top, p2/ and pf/
# below) so failures can be inspected after the run.
SUITE="$OR_TEST_ROOT"
HERE="$(cd "$(dirname "$0")" && pwd)"
TOOL="$SUITE/tests/tools/mfrontrun.py"
RT="$SUITE/run_test.sh"
set -u
set -o pipefail

# The single-element cases are thread-independent; pin one thread so the
# p2 and pf leg outputs are directly comparable.
export OMP_NUM_THREADS=1

or_require_mfront || exit 1
or_require_solver || exit 1
or_require_sdk || exit 1

STARTER="$OPENRADIOSS_PATH/exec/starter_linux64_gf"
ENGINE="$OPENRADIOSS_PATH/exec/engine_linux64_gf"

cd "$HERE" || exit 1

# Serialize invocations: wk/ is a fixed path, so a manual run overlapping
# the suite would delete the other run's work tree mid-flight.
if command -v flock >/dev/null 2>&1; then
  LOCK="${TMPDIR:-/tmp}/or-restart-matrix.$(printf '%s' "$HERE" | cksum | cut -d' ' -f1).lock"
  exec 9>"$LOCK"
  flock -w 2400 9 || { echo "restart-matrix: another run holds $LOCK"; exit 1; }
fi

rm -rf wk
mkdir -p wk || exit 1
FAIL=0

# Generate the phase-1 engine deck from the full one: only the Tstop line
# that follows /RUN/<root>/1 is replaced.
mk_phase_deck() { # <full-engine-deck> <phase-tstop> <out>
  awk -v t="$2" '
    /^\/RUN\// { print; want = 1; next }
    want       { print t; want = 0; next }
    { print }
  ' "$1" > "$3"
}

# Copy the full deck and print the cycle table every cycle.  The restarted
# leg and the single-shot reference then both end on a table row at the
# final time, which is what the pair energy metric reads.
mk_cmp_deck() { # <full-engine-deck> <out>
  awk '
    /^\/PRINT\// { print "/PRINT/1"; next }
    { print }
  ' "$1" > "$2"
}

cycles_of() { # <out>
  grep -a "TOTAL NUMBER OF CYCLES" "$1" | grep -oE '[0-9]+' | tail -1
}

run_case() { # <case> <behaviour> <root> <starter.rad> <full-engine.rad> <phase-tstop> [check-deletion]
  local case=$1 beh=$2 root=$3 starter=$4 full=$5 tphase=$6 checkdel=${7:-}
  local W="wk/$case"
  local p2="$W/p2"
  local pf="$W/pf"

  echo "=== $case : phase t=$tphase, full deck $(basename "$full") ==="
  mkdir -p "$W" "$p2" "$pf" || { echo "$case: cannot create work dirs"; return 1; }

  cp "$starter" "$W/${root}_0000.rad" || return 1
  mk_phase_deck "$full" "$tphase" "$W/${root}_0001.rad" || return 1

  # --- p1: build the user library, run starter + phase engine ----------
  if ! "$RT" "$beh" "${root}_0000.rad" "${root}_0001.rad" "$W" \
        > "$W/p1.log" 2>&1; then
    echo "$case: p1 FAILED"
    tail -6 "$W/p1.log"
    return 1
  fi
  local p1_rst="$W/${root}_0001_0001.rst"
  if [ ! -f "$p1_rst" ]; then
    echo "$case: p1 produced no restart file"
    tail -6 "$W/p1.log"
    return 1
  fi
  local c1
  c1=$(cycles_of "$W/${root}_0001.out")
  echo "  p1: $(grep -a 'TOTAL NUMBER OF CYCLES' "$W/${root}_0001.out" | tail -1 | tr -s ' ')"

  # --- p2: engine restart from the phase-1 end state -------------------
  cp "$W/libraduser_linux64.so" "$p2/" || return 1
  mk_cmp_deck "$full" "$p2/${root}_0001.rad" || return 1
  cp "$p1_rst" "$p2/${root}_0000_0001.rst" || return 1
  if ! ( cd "$p2" && "$ENGINE" -nt 1 -i "${root}_0001.rad" > engine.log 2>&1 ); then
    echo "$case: p2 engine FAILED"
    tail -6 "$p2/engine.log"
    return 1
  fi
  local c2
  c2=$(cycles_of "$p2/${root}_0001.out")
  echo "  p2: $(grep -a 'TOTAL NUMBER OF CYCLES' "$p2/${root}_0001.out" | tail -1 | tr -s ' ') (leg-local)"

  # --- pf: single-shot full run from the starter .rst ------------------
  cp "$W/libraduser_linux64.so" "$pf/" || return 1
  mk_cmp_deck "$full" "$pf/${root}_0001.rad" || return 1
  cp "$W/${root}_0000_0001.rst" "$pf/${root}_0000_0001.rst" || return 1
  if ! ( cd "$pf" && "$ENGINE" -nt 1 -i "${root}_0001.rad" > engine.log 2>&1 ); then
    echo "$case: pf engine FAILED"
    tail -6 "$pf/engine.log"
    return 1
  fi
  local cf
  cf=$(cycles_of "$pf/${root}_0001.out")
  echo "  pf: $(grep -a 'TOTAL NUMBER OF CYCLES' "$pf/${root}_0001.out" | tail -1 | tr -s ' ')"

  # --- gates -----------------------------------------------------------
  local ok=0
  echo "  pair (p2 vs pf, energy/stress; cycles leg-local):"
  # 100% cycle tolerance disables pair's cycle gate only; the cumulative
  # accounting is enforced just below.
  if ! "$TOOL" pair "$p2/${root}_0001.out" "$pf/${root}_0001.out" \
        "$p2" "$root" "$pf" "$root" --tol 5,5,100; then
    echo "$case: pair FAILED"
    ok=1
  fi

  # leg-local cycle counters must add up to the single-shot run
  local csum=$((c1 + c2))
  local cdiff=$((csum - cf))
  [ $cdiff -lt 0 ] && cdiff=$((-cdiff))
  # allow 1% (and at least 2 cycles) of drift at the restart boundary
  local callow=$((cf / 100))
  [ $callow -lt 2 ] && callow=2
  if [ $cdiff -le $callow ]; then
    echo "  cycles: p1 ${c1} + p2 ${c2} = ${csum} vs pf ${cf} (diff ${cdiff}) PASS"
  else
    echo "  cycles: p1 ${c1} + p2 ${c2} = ${csum} vs pf ${cf} (diff ${cdiff} > ${callow}) FAIL"
    ok=1
  fi

  if [ -n "$checkdel" ]; then
    if grep -aq "deleted (Damage reached 1)" "$p2/engine.log"; then
      echo "  deletion: confirmed in p2 engine log"
    else
      echo "  deletion: MISSING from p2 engine log"
      ok=1
    fi
  fi

  if [ $ok -ne 0 ]; then
    echo "$case: FAILED"
    return 1
  fi
  echo "$case: PASSED"
  return 0
}

# 1. finite strain (Ogden, Ismstr=10)
run_case ogden-fs "$SUITE/behaviours/Ogden.mfront" mfront \
  "$SUITE/tests/single-element/ogden-fs/mfront_0000.rad" \
  "$SUITE/tests/single-element/ogden-fs/mfront_0001.rad" \
  0.025 || FAIL=1

# 2. orthotropic (OrthoHooke)
run_case ortho "$SUITE/behaviours/OrthoHooke.mfront" ortho \
  "$SUITE/tests/single-element/ortho-law/ortho_0000.rad" \
  "$SUITE/tests/single-element/ortho-law/ortho_0001.rad" \
  0.0005 || FAIL=1

# 3. damage/erosion (the full run deletes the element)
run_case damage "$SUITE/behaviours/IsotropicDamageHookeOR.mfront" dmg \
  "$SUITE/tests/single-element/damage/dmg_0000.rad" \
  "$SUITE/tests/single-element/damage/dmg_0001.rad" \
  5.0e-4 check-deletion || FAIL=1

if [ $FAIL -ne 0 ]; then
  echo "RESTART MATRIX CHECK FAILED"
  exit 1
fi
echo "RESTART MATRIX CHECK PASSED"
exit 0
