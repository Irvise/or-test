#!/bin/bash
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
HERE="$(cd "$(dirname "$0")" && pwd)"
SUITE="$(cd "$HERE/.." && pwd)"   # repo root
export MFRONT_BIN="${MFRONT_BIN:-/home/fernando/Build/tfel-build/mfront/src/mfront}"
export OPENRADIOSS_PATH="${OPENRADIOSS_PATH:-/home/fernando/Build/OpenRadioss}"
export ANIM_TO_VTK="${ANIM_TO_VTK:-$OPENRADIOSS_PATH/Tools/exec/anim_to_vtk_linux64_gf}"

BASE="$HERE/baseline/results.txt"
TOL_E=1e-4
TOL_MDIFF=10.0   # percent

# optional --cases LIST filter (comma-separated case names)
CASES=""
UPDATE=0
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
  ok=$(python3 - "$line" "$new" "$TOL_E" "$TOL_MDIFF" <<'PY'
import sys, re
def parse(line):
    d = {}
    for tok in line.split()[1:]:
        if '=' in tok:
            k, v = tok.split('=', 1)
            d[k] = v
    return d
old, new = parse(sys.argv[1]), parse(sys.argv[2])
tol_e, tol_m = float(sys.argv[3]), float(sys.argv[4])
if 'abort-ok' in old.get('cycles', '') or 'abort-ok' in new.get('cycles', '') or 'abort-ok' in sys.argv[1] or 'abort-ok' in sys.argv[2]:
    print('ok' if ('abort-ok' in sys.argv[1] and 'abort-ok' in sys.argv[2]) else 'DIFF')
    sys.exit()
if old.get('cycles') != new.get('cycles'):
    print('DIFF'); sys.exit()
for key, tol in (('energy', tol_e), ('mdiff', tol_m)):
    o, n = old.get(key), new.get(key)
    if o is None or n is None:
        continue
    o, n = float(o), float(n)
    if key == 'mdiff':
        if abs(n - o) > tol:
            print('DIFF'); sys.exit()
    else:
        if max(abs(n - o), 0) > tol * max(abs(o), 1e-30) and abs(n - o) > 1e-9:
            print('DIFF'); sys.exit()
s1 = [t for t in (old.get('stress') or '').split(',') if t.strip()]
s2 = [t for t in (new.get('stress') or '').split(',') if t.strip()]
if s1 and s2 and len(s1) == len(s2):
    for a, b in zip(s1, s2):
        a, b = float(a), float(b)
        if abs(a - b) > tol_e * max(abs(a), 1e-30) and abs(a - b) > 1e-9:
            print('DIFF'); sys.exit()
print('ok')
PY
)
  if [ "$ok" != "ok" ]; then
    echo "  -> DRIFT (baseline: $line)"
    fails=$((fails+1))
  fi
done < "$BASE"

if [ "$fails" -gt 0 ]; then
  echo "BASELINE CHECK FAILED: $fails case(s) drifted"
  exit 1
fi
echo "BASELINE CHECK PASSED"
