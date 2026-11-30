#!/bin/bash
OR_TEST_ROOT="${OR_TEST_ROOT:-$(git -C "$(dirname "${BASH_SOURCE[0]}")" rev-parse --show-toplevel 2>/dev/null)}"
if [ -z "$OR_TEST_ROOT" ]; then
    echo "or_test: cannot locate the repository root; run from a git checkout" >&2
    return 1 2>/dev/null || exit 1
fi
. "$OR_TEST_ROOT/tests/lib/env.sh"
# Run the fast test suite and print a pass/fail summary.
#
# Usage:
#   ./run_all.sh           # fast subset (~15-20 min)
#   FULL=1 ./run_all.sh    # adds the 12 slow gates: rates-replay,
#                          # dogbone-fcc/hexa, polycrystal, mtest-orient, rubber-seal,
#                          # flow-study, dogbone-tet4, huang-erosion,
#                          # damage36, erosion-block, implicit-vs-rk
#
# Per-family runners are used where they exist (rates/run.sh,
# cyclic/run_cmp.sh, restart/run_restart.sh, threads/run_threads.sh);
# the single-element families and extreme pairs go through
# run_metric.sh (which also produces the golden-baseline metrics).
declare -A STATUS
or_require_mfront || exit 1
or_require_solver || exit 1
or_require_sdk || exit 1
or_require_anim_to_vtk || exit 1
HERE="$(cd "$(dirname "$0")" && pwd)"


record() {  # name, rc
  if [ "$2" -eq 0 ]; then STATUS[$1]="PASS"; else STATUS[$1]="FAIL"; fi
  printf "%-18s %s\n" "$1" "${STATUS[$1]}"
}

record_skip() {  # name, reason
  STATUS[$1]="SKIP"
  printf "%-18s SKIP (%s)\n" "$1" "$2"
}

# --- deck audit: driven-group BC rule (crystal single-element decks) ------
out=$("$PYTHON" "$HERE/deck_audit.py" 2>&1)
rc=$?
record deck-audit $rc
[ $rc -ne 0 ] && echo "$out" | grep -v "^--- deck audit" | tail -5

# --- interface contract and regression gates -----------------------------
out=$(timeout 300 "$HERE/interface-contract/run.sh" 2>&1)
rc=$?
record interface-contract $rc
[ $rc -ne 0 ] && echo "$out" | tail -5

out=$(timeout 1200 "$HERE/single-element/interface-regressions/run.sh" 2>&1)
rc=$?
record interface-regressions $rc
[ $rc -ne 0 ] && echo "$out" | tail -5

out=$(timeout 1200 "$HERE/single-element/energy/run.sh" 2>&1)
rc=$?
record energy $rc
[ $rc -ne 0 ] && echo "$out" | tail -5

out=$(timeout 1200 "$HERE/single-element/multi-material-matrix/run.sh" 2>&1)
rc=$?
record multi-material-matrix $rc
[ $rc -ne 0 ] && echo "$out" | tail -5

out=$(timeout 1200 "$HERE/single-element/finite-strain-policy/run.sh" 2>&1)
rc=$?
record finite-strain-policy $rc
[ $rc -ne 0 ] && echo "$out" | tail -5

out=$(timeout 2400 "$HERE/single-element/restart-matrix/run.sh" 2>&1)
rc=$?
record restart-matrix $rc
[ $rc -ne 0 ] && echo "$out" | tail -5

# --- single-element families + extreme pairs (metrics) -------------------
# each metric line is diffed against tests/baseline/results.txt inline,
# so drift detection does not require the separate check_baseline.sh
# re-run; its tolerances apply (cycles exact, energy/stress 1e-4 rel,
# extreme mdiff absolute 10 percentage points)
for c in kin law44-shear law2-jc maxwell nan-probe temperature crystal ortho-law multi-material dispatch extreme-xA5 \
         extreme-s200 extreme-x50cs; do
  out=$(timeout 280 "$HERE/run_metric.sh" "$c" 2>&1)
  rc=$?
  record "$c" $rc
  if [ $rc -ne 0 ]; then echo "$out" | tail -3; continue; fi
  line=$(echo "$out" | tail -1)
  drift=$("$PYTHON" "$HERE/baseline_diff.py" "$line" 2>&1)
  brc=$?
  if [ $brc -ne 0 ]; then
    record "$c" 1
    echo "  BASELINE DRIFT: $drift"
  fi
done

# --- MTest replay validation (interface codegen gate) ---------------------
if or_have_mtest_module; then
  out=$(timeout 2400 "$HERE/mtest-replay/check_replay.sh" 2>&1)
  rc=$?
  record mtest-replay $rc
  [ $rc -ne 0 ] && echo "$out" | tail -3
else
  record_skip mtest-replay "Python mtest module not available"
fi

# --- rate sweep -----------------------------------------------------------
out=$(cd "$HERE/single-element/rates" && timeout 900 ./run.sh 2>&1)
rc=$?
record rates $rc
[ $rc -ne 0 ] && echo "$out" | tail -3

# --- cyclic ---------------------------------------------------------------
out=$(cd "$HERE/single-element/cyclic" && timeout 900 ./run_cmp.sh 2>&1)
rc=$?
record cyclic $rc
[ $rc -ne 0 ] && echo "$out" | tail -3

# --- restart --------------------------------------------------------------
out=$(cd "$HERE/single-element/restart" && timeout 900 ./run_restart.sh 2>&1)
rc=$?
record restart $rc
[ $rc -ne 0 ] && echo "$out" | tail -3

# --- threads --------------------------------------------------------------
out=$(cd "$HERE/single-element/threads" && timeout 900 ./run_threads.sh 2>&1)
rc=$?
record threads $rc
[ $rc -ne 0 ] && echo "$out" | tail -3

# --- crystal plasticity suite (see tests/crystal/README.md) ---------------
out=$(cd "$HERE/single-element/crystal-schmid" && timeout 1200 \
      ./run_all_schmid.sh 2>&1)
rc=$?
record crystal-schmid $rc
[ $rc -ne 0 ] && echo "$out" | tail -3

out=$(cd "$HERE/single-element/crystal-robust" && timeout 900 \
      ./run_threads.sh 2>&1)
rc=$?
record crystal-threads $rc
[ $rc -ne 0 ] && echo "$out" | tail -3

out=$(cd "$HERE/single-element/crystal-restart" && timeout 1200 \
      ./run_restart.sh 2>&1)
rc=$?
record crystal-restart $rc
[ $rc -ne 0 ] && echo "$out" | tail -3

# viscoplastic relaxation (ramp+hold, n=10/30)
out=$(cd "$HERE/single-element/crystal-relax" && timeout 2400 \
      ./run.sh 2>&1)
rc=$?
record crystal-relax $rc
[ $rc -ne 0 ] && echo "$out" | tail -3

# native MFront damage mechanism: softening + element deletion
out=$(cd "$HERE/single-element/damage" && timeout 1200 \
      ./run.sh 2>&1)
rc=$?
record damage $rc
[ $rc -ne 0 ] && echo "$out" | tail -3

# hard-divergence probe: sub-stepping exhaustion -> ARRET(2) abort
out=$(cd "$HERE/single-element/divergence-probe" && timeout 600 \
      ./run.sh 2>&1)
rc=$?
record divergence-probe $rc
[ $rc -ne 0 ] && echo "$out" | tail -3

# property-count stress test: 40 properties crossing the READ boundary
out=$(cd "$HERE/single-element/propcount" && timeout 600 ./run.sh 2>&1)
rc=$?
record propcount $rc
[ $rc -ne 0 ] && echo "$out" | tail -3

# sound-speed override gate: @SpeedOfSound drives the engine dt
out=$(cd "$HERE/single-element/soundsp" && timeout 900 ./run.sh 2>&1)
rc=$?
record soundsp $rc
[ $rc -ne 0 ] && echo "$out" | tail -3

# combined glossary wiring: all four failure channels in one law
out=$(cd "$HERE/single-element/glossary-wiring" && timeout 600 ./run.sh 2>&1)
rc=$?
record glossary-wiring $rc
[ $rc -ne 0 ] && echo "$out" | tail -3

# cyclic damage softening: sign reversals + analytic (1-d) response
out=$(cd "$HERE/single-element/damage" && timeout 600 ./run_cyclic.sh 2>&1)
rc=$?
record damage-cyclic $rc
[ $rc -ne 0 ] && echo "$out" | tail -3

# geometry-modelled cases (Gmsh mesh / Python RVE); slower
if [ "${FULL:-0}" = "1" ]; then
  # MTest replay of the rate-sweep extremes (crystal-rates physics gate)
  out=$(timeout 3000 "$HERE/mtest-replay/replay_rates.sh" 2>&1)
  rc=$?
  record rates-replay $rc
  [ $rc -ne 0 ] && echo "$out" | tail -3

  out=$(cd "$HERE/crystal/dogbone-fcc" && timeout 2400 ./run.sh 2>&1)
  rc=$?
  record dogbone-fcc $rc
  [ $rc -ne 0 ] && echo "$out" | tail -3

  # structured-hexa crystal bar (pure-Python mesh, no Gmsh)
  out=$(cd "$HERE/crystal/dogbone-hexa" && timeout 1800 ./run.sh 2>&1)
  rc=$?
  record dogbone-hexa $rc
  [ $rc -ne 0 ] && echo "$out" | tail -3

  out=$(cd "$HERE/crystal/polycrystal" && timeout 2400 ./run.sh 2>&1)
  rc=$?
  record polycrystal $rc
  [ $rc -ne 0 ] && echo "$out" | tail -3

  # law-side crystal-rotation check (MTest, generic interface)
  out=$(cd "$HERE/crystal/mtest-orient" && timeout 1200 \
        "$PYTHON" run_check.py 2>&1)
  rc=$?
  record mtest-orient $rc
  [ $rc -ne 0 ] && echo "$out" | tail -3

  # flow-stress study (MTest confined; open point resolution)
  out=$(cd "$HERE/crystal/flow-study" && timeout 1200 \
        "$PYTHON" flow_study.py 2>&1)
  rc=$?
  record flow-study $rc
  [ $rc -ne 0 ] && echo "$out" | tail -3
fi

# --- dogbone (optional) ---------------------------------------------------
if [ "${FULL:-0}" = "1" ]; then
  out=$(cd "$HERE/dogbone/tet4" && timeout 900 \
        ../../../run_test.sh ../../../behaviours/CowperSymondsPlasticity.mfront \
        mfront_0000.rad mfront_0001.rad . 2>&1)
  rc=$?
  record dogbone-tet4 $rc
  [ $rc -ne 0 ] && echo "$out" | tail -3

  # crystal-law DPLA -> native /FAIL/JOHNSON erosion (single brick)
  out=$(cd "$HERE/crystal/huang-erosion" && timeout 1200 ./run.sh 2>&1)
  rc=$?
  record huang-erosion $rc
  [ $rc -ne 0 ] && echo "$out" | tail -3

  # native /MAT/LAW36 vs the MFront twin on the dogbone (damage
  # comparison, progressive erosion)
  out=$(cd "$HERE/single-element/damage36" && timeout 3600 ./run.sh 2>&1)
  rc=$?
  record damage36 $rc
  [ $rc -ne 0 ] && echo "$out" | tail -3

  # rubber-seal: Ogden hyperelastic + /INTER/TYPE7 contact +
  # per-node joint-setting displacement (first wiring: completion +
  # mass-scaling health gate)
  out=$(cd "$HERE/rubber-seal" && timeout 3600 ./run.sh 2>&1)
  rc=$?
  record rubber-seal $rc
  [ $rc -ne 0 ] && echo "$out" | tail -3

  # Damage-isv -> OFF deletion route (erosion-block, 3/8 elements)
  out=$(cd "$HERE/single-element/erosion-block" && timeout 600 \
        "$PYTHON" erosion_gate.py 2>&1)
  rc=$?
  record erosion-block $rc
  [ $rc -ne 0 ] && echo "$out" | tail -3

  # implicit Newton vs explicit rk2 on stiff viscoplasticity (the rk
  # divergence is the documented result - the gate asserts the pair)
  out=$(cd "$HERE/single-element/implicit-vs-rk" && timeout 2400 \
        ./run.sh 2>&1)
  rc=$?
  record implicit-vs-rk $rc
  [ $rc -ne 0 ] && echo "$out" | tail -3
fi

# --- summary --------------------------------------------------------------
echo "---------------------------"
fails=0
passes=0
skips=0
failed_names=()
skipped_names=()
for k in "${!STATUS[@]}"; do
  case "${STATUS[$k]}" in
    PASS) passes=$((passes+1)) ;;
    FAIL) fails=$((fails+1)); failed_names+=("$k") ;;
    SKIP) skips=$((skips+1)); skipped_names+=("$k") ;;
  esac
done
echo "cases: ${#STATUS[@]}  passed: $passes  failed: $fails  skipped: $skips"
[ "$fails" -ne 0 ] && printf 'failed cases: %s\n' "${failed_names[*]}"
[ "$skips" -ne 0 ] && printf 'skipped cases: %s\n' "${skipped_names[*]}"
[ "$fails" -eq 0 ]
