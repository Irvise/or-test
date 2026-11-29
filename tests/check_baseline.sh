#!/bin/bash
OR_TEST_ROOT="${OR_TEST_ROOT:-$(git -C "$(dirname "${BASH_SOURCE[0]}")" rev-parse --show-toplevel 2>/dev/null)}"
if [ -z "$OR_TEST_ROOT" ]; then
    echo "or_test: cannot locate the repository root; run from a git checkout" >&2
    return 1 2>/dev/null || exit 1
fi
. "$OR_TEST_ROOT/tests/lib/env.sh"
# Strict golden-baseline check: re-runs the fast case set and compares the
# metrics against baseline/results.txt.
#
# Usage:
#   ./check_baseline.sh                  # check (exit non-zero on drift)
#   ./check_baseline.sh --update         # regenerate the baseline after INTENDED
#                                        # behaviour/interface changes
#   ./check_baseline.sh --cases a,b      # check only the listed cases
#   ./check_baseline.sh --update --cases a,b
#                                        # re-run only the listed cases and
#                                        # replace their baseline lines in place
#                                        # (avoids a full regeneration after an
#                                        # intended change to a few cases)
#
# Tolerances:
#   cycles: exact
#   energy / stress: 1e-4 relative (values are 4-6 significant digits)
#   extreme-case mdiff (mfront-vs-native): 10.0 absolute percentage
#   points (NOT percent-relative — see the unit note; the law-level
#   differences vs native (CowperSymonds rate-factor treatment, volumetric
#   formulation at large strain) dominate; the baseline guards against
#   DRIFT of these numbers, not against the native gap itself.
#   dispatch is deliberately NOT baselined: its line is not a metric
#   line and its gate (>20% apart) is enforced in run_metric.sh.
set -u
or_require_mfront || exit 1
or_require_solver || exit 1
or_require_sdk || exit 1
or_require_anim_to_vtk || exit 1
HERE="$(cd "$(dirname "$0")" && pwd)"

BASE="$HERE/baseline/results.txt"

# optional --cases LIST filter (comma-separated case names)
CASES=""
UPDATE=0
prev=""
for a in "$@"; do
  case "$a" in
    --update) UPDATE=1 ;;
    --cases)  : ;;
    --cases=*) CASES="${a#--cases=}" ;;
    *) if [ -z "$CASES" ] || [ "$prev" = "--cases" ]; then CASES="$a"; fi ;;
  esac
  prev="$a"
done

# case -> timeout (the slow geometry cases need more)
timeout_for() {
  case "$1" in
    dogbone-fcc|dogbone-fcc111|polycrystal|hexbar-001|hexbar-111|huangbar-001|huangbar-111|hcpbar-001|hcpbar-111) echo 2400 ;;
    *) echo 280 ;;
  esac
}

if [ "$UPDATE" = 1 ]; then
  if [ -n "$CASES" ]; then
    # targeted regeneration: replace the listed cases' lines in place
    TMP="$BASE.tmp"
    : > "$TMP"
    while read -r line; do
      case=$(echo "$line" | awk '{print $1}')
      keep=1
      for c in $(echo "$CASES" | tr ',' ' '); do
        [ "$case" = "$c" ] && keep=0
      done
      if [ $keep = 1 ]; then
        echo "$line" >> "$TMP"
      else
        timeout "$(timeout_for "$case")" "$HERE/run_metric.sh" "$case" >> "$TMP"
      fi
    done < "$BASE"
    mv "$TMP" "$BASE"
    echo "baseline updated (cases: $CASES)"
    exit 0
  fi
  rm -f "$BASE"
  for c in kin law44-shear law2-jc maxwell nan-probe temperature crystal ortho-law multi-material extreme-x300 extreme-xA5 \
           extreme-xA10 extreme-xA20 extreme-s200 extreme-x50ts extreme-s60ts \
           extreme-x300ts extreme-s200ts extreme-x50c extreme-x90c extreme-x50cs \
           crystal-schmid-fcc crystal-bcc defstr-mfront ogden-fs; do
    timeout 280 "$HERE/run_metric.sh" "$c" | tee -a "$BASE"
  done
  # slow geometry cases (crystal laws on meshes): dedicated timeouts
  for c in dogbone-fcc dogbone-fcc111 polycrystal hexbar-001 hexbar-111 huangbar-001 huangbar-111 hcpbar-001 hcpbar-111; do
    timeout 2400 "$HERE/run_metric.sh" "$c" | tee -a "$BASE"
  done
  echo "baseline updated"
  exit 0
fi

[ -f "$BASE" ] || { echo "no baseline file; run with --update"; exit 1; }

fails=0
while read -r line; do
  case=$(echo "$line" | awk '{print $1}')
  if [ -n "$CASES" ]; then
    skip=1
    for c in $(echo "$CASES" | tr ',' ' '); do
      [ "$case" = "$c" ] && skip=0
    done
    [ $skip = 1 ] && continue
  fi
  new=$("$HERE/run_metric.sh" "$case")
  echo "$new"
  if ! drift=$("$PYTHON" "$HERE/baseline_diff.py" --old "$line" "$new" 2>&1); then
    echo "  -> DRIFT (baseline: $line)"
    [ -n "$drift" ] && echo "     $drift"
    fails=$((fails+1))
  fi
done < "$BASE"

if [ "$fails" -gt 0 ]; then
  echo "BASELINE CHECK FAILED: $fails case(s) drifted"
  exit 1
fi
echo "BASELINE CHECK PASSED"
