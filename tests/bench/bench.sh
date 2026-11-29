#!/bin/bash
OR_TEST_ROOT="${OR_TEST_ROOT:-$(git -C "$(dirname "${BASH_SOURCE[0]}")" rev-parse --show-toplevel 2>/dev/null)}"
if [ -z "$OR_TEST_ROOT" ]; then
    echo "or_test: cannot locate the repository root; run from a git checkout" >&2
    return 1 2>/dev/null || exit 1
fi
. "$OR_TEST_ROOT/tests/lib/env.sh"
# Performance benchmark: native Radioss laws vs their MFront equivalents.
#
# Cases (identical decks except the material card):
#   cube10  : 10x10x10 hex cube (1000 bricks), JCRK (MFront LAW2-equivalent,
#             RungeKutta) vs native /MAT/LAW2 (Johnson-Cook)
#   dogbone : 12k tet4 tension sample, CowperSymonds (MFront LAW44-equivalent,
#             implicit Newton) vs native /MAT/LAW44
#
# Metrics: STARTER/ENGINE runtimes as printed in the _0001.out listings,
# plus wall clock. The user-library build time is reported separately
# (one-off cost per simulation).
declare -A RES
# Thread count under test. The README table records 1-thread numbers;
# use BENCH_THREADS=8 for a scaling row.
BENCH_THREADS="${BENCH_THREADS:-1}"
export OMP_NUM_THREADS="$BENCH_THREADS"
HERE="$(cd "$(dirname "$0")" && pwd)"
SUITE="$OR_TEST_ROOT"

export BENCH_DIR="$HERE"
TOOL=$SUITE/tests/tools/mfrontrun.py
R="$HERE/../../run_test.sh"
BEH="$HERE/../../behaviours"

# --- cube10: JCRK vs LAW2 ------------------------------------------------
cd "$HERE" || exit 1
t0=$(date +%s.%N)
for side in mfront native; do
  rm -rf wk_cube_$side && mkdir wk_cube_$side && cd wk_cube_$side
  cp ../${side}_cube_0000.rad ${side}_0000.rad
  cp ../${side}_cube_0001.rad ${side}_0001.rad
  B=$BEH/JCRK.mfront
  timeout 280 $R "$B" ${side}_0000.rad ${side}_0001.rad . > run.log 2>&1
  [ $? -ne 0 ] && { echo "cube10 $side FAILED:"; tail -3 run.log; exit 1; }
  E[$side]=$(grep -a "ENGINE RUNTIME" ${side}_0001.out | grep -oE "[0-9]+\.[0-9]+" | head -1)
  S[$side]=$(grep -a "STARTER RUNTIME" ${side}_0001.out | grep -oE "[0-9]+\.[0-9]+" | head -1)
  CYC[$side]=$($TOOL metrics ${side}_0001.out | grep -oE "cycles=[0-9]+" | cut -d= -f2)
  cd ..
done
t1=$(date +%s.%N)
RES[cube10_wall]=$t1-$t0
# --- dogbone: CowperSymonds (implicit) + CSRK (explicit) vs LAW44 ----------
cd "$HERE/../dogbone/tet4" || exit 1
for side in mfront native csrk; do
  rm -rf wk_bench_$side && mkdir wk_bench_$side && cd wk_bench_$side
  SRC=../${side}_0000.rad; SRC2=../${side}_0001.rad
  if [ "$side" = csrk ]; then SRC=../mfront_0000.rad; SRC2=../mfront_0001.rad; fi
  cp $SRC ${side}_0000.rad
  cp $SRC2 ${side}_0001.rad
  cp ../*.rad . 2>/dev/null || true
  B=$BEH/CowperSymondsPlasticity.mfront
  [ "$side" = csrk ] && B=$BEH/CSRK.mfront
  DS=${side}_0000.rad; DE=${side}_0001.rad
  timeout 280 $R "$B" $DS $DE . > run.log 2>&1
  [ $? -ne 0 ] && { echo "dogbone $side FAILED:"; tail -3 run.log; exit 1; }
  OUT=$DE
  E[$side]=$(grep -a "ENGINE RUNTIME" $OUT | grep -oE "[0-9]+\.[0-9]+" | head -1)
  S[$side]=$(grep -a "STARTER RUNTIME" $OUT | grep -oE "[0-9]+\.[0-9]+" | head -1)
  CYC[$side]=$($TOOL metrics $OUT | grep -oE "cycles=[0-9]+" | cut -d= -f2)
  cd ..
done

"$PYTHON" - <<'PY'
import subprocess
# extract measured values by re-reading the run dirs (bash arrays with string
# subscripts would collapse; read the files instead)
import glob, os, re
import os as _os
BENCH = _os.environ['BENCH_DIR']
def grab(pat):
    out = {}
    for d in glob.glob(os.path.abspath(os.path.join(BENCH, pat))):
        side = os.path.basename(d).split('wk_bench_')[-1]
        if 'cube' in pat:
            side = 'mfront' if 'mfront' in side else 'native'
        outs = glob.glob(os.path.join(d, '*_0001.out'))
        if not outs: continue
        txt = open(outs[0], errors='ignore').read()
        e = re.search(r'ENGINE RUNTIME =\s+([0-9.]+)s', txt)
        s = re.search(r'STARTER RUNTIME =\s+([0-9.]+)s', txt)
        c = re.search(r'TOTAL NUMBER OF CYCLES\s+:\s+(\d+)', txt)
        out[side] = (float(s.group(1)), float(e.group(1)), int(c.group(1)) if c else 0)
    return out
print(f"{'case':<10} {'side':<8} {'starter':>8} {'engine':>8} {'cycles':>7}")
cube = grab('wk_cube_*')
dog = grab(os.path.join(BENCH, '..', 'dogbone', 'tet4', 'wk_bench_*'))
for name, data in (('cube10', cube), ('dogbone', dog)):
    for side in ('native', 'mfront', 'csrk'):
        if side in data:
            s, e, c = data[side]
            print(f"{name:<10} {side:<8} {s:>7.2f}s {e:>7.2f}s {c:>7}")
    if 'native' in data and 'mfront' in data:
        sn, en, _ = data['native']; sm, em, _ = data['mfront']
        print(f"{name:<10} {'ratio':<8} {'':>8} {em/en:>7.2f}x")
    if 'csrk' in data:
        sn, en, _ = data['native']; sc, ec, _ = data['csrk']
        print(f"{name:<10} {'ratio(csrk)':<12} {'':>8} {ec/en:>7.2f}x")
PY
