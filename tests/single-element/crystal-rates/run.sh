#!/bin/bash
# Strain-rate sweep on the FCC single-crystal brick (MericCailletaud law):
# 50, 100, 200 and 500 /s, all with the crystal-test BC style (all nodes
# BC-fixed + /IMPDISP on the top face). Gates: every run completes with
# zero mass-scaling (no /DT/NODA/CST activation), and the stress at the
# same strain (4%) is monotone in the rate (the Norton factor m=10 gives
# a weak but measurable power law).
#
# NOTE: earlier revisions of these decks held only the bottom face and
# left the top nodes dynamically free under /IMPDISP; those runs blew up
# shortly after yield onset and "recovered" into post-explosion states
# (bogus stresses, CST mass artifacts). Any imposed-displacement node
# must also be BC-fixed -- see tests/README.md.
SUITE="$(cd $(dirname "$0")/../../.. && pwd)"   # repo root (self-contained)
export MFRONT_BIN="${MFRONT_BIN:-/home/fernando/Build/tfel-build/mfront/src/mfront}"
export OPENRADIOSS_PATH="${OPENRADIOSS_PATH:-/home/fernando/Build/OpenRadioss}"
export ANIM_TO_VTK="${ANIM_TO_VTK:-$OPENRADIOSS_PATH/Tools/exec/anim_to_vtk_linux64_gf}"
R=$SUITE/run_test.sh
HERE="$(cd "$(dirname "$0")" && pwd)"

cd "$HERE" || exit 1
BEH=$HERE/../../../behaviours/MericCailletaudSingleCrystal.mfront
FAIL=0
declare -A SIG
for name in r50 r1e2 r2e2 r5e2; do
  echo "--- crystal_$name ---"
  rm -f crystal_${name}A[0-9][0-9][0-9] crystal_${name}T01
  timeout 900 $R "$BEH" crystal_${name}_0000.rad crystal_${name}_0001.rad . \
    > run_${name}.log 2>&1
  [ $? -ne 0 ] && { echo "crystal_$name FAILED"; tail -3 run_${name}.log; FAIL=1; continue; }
  SIG[$name]=$(python3 - "$HERE" "$name" <<'PY'
import glob, subprocess, sys, os
here, name = sys.argv[1], sys.argv[2]
os.chdir(here)
anims = sorted(glob.glob(f"crystal_{name}A[0-9][0-9][0-9]"))
if not anims:
    print(0); sys.exit()
out = subprocess.run([os.environ.get("ANIM_TO_VTK", os.path.join(os.environ.get("OPENRADIOSS_PATH", "/home/fernando/Build/OpenRadioss"), "Tools", "exec", "anim_to_vtk_linux64_gf")), anims[-1]],
                     capture_output=True).stdout.decode()
lines = out.splitlines()
i = next((k for k, l in enumerate(lines) if "3DELEM_Stress" in l), None)
if i is None:
    print(0); sys.exit()
sv = []
k = i + 1
while len(sv) < 9:
    try: sv += [float(x) for x in lines[k].split()]
    except ValueError: pass
    k += 1
print(f"{sv[8]:.6g}")
PY
)
  echo "  final sig_zz = ${SIG[$name]}"
done
# same-strain comparison: the stress at eps ~= 4% per run (the rate
# response at the SAME deformation state), then the stability gate
python3 - "$HERE" <<'PY'
import glob, subprocess, sys, os, re
here = sys.argv[1]
os.chdir(here)
names = ["r50", "r1e2", "r2e2", "r5e2"]
res = {}
for name in names:
    anims = sorted(glob.glob(f"crystal_{name}A[0-9][0-9][0-9]"))
    best = None
    for a in anims:
        out = subprocess.run([os.environ.get("ANIM_TO_VTK", os.path.join(os.environ.get("OPENRADIOSS_PATH", "/home/fernando/Build/OpenRadioss"), "Tools", "exec", "anim_to_vtk_linux64_gf")), a],
                             capture_output=True).stdout.decode()
        lines = out.splitlines()
        try:
            i = next(k for k, l in enumerate(lines) if l.startswith("POINTS"))
        except StopIteration:
            continue
        npts = int(lines[i].split()[1])
        nums = []
        k = i + 1
        while len(nums) < 3*npts:
            try: nums += [float(x) for x in lines[k].split()]
            except ValueError: pass
            k += 1
        eps = max(nums[2::3])/10. - 1.
        if "3DELEM_Stress" not in out:
            continue
        i = next(k for k, l in enumerate(lines) if "3DELEM_Stress" in l)
        sv = []
        k = i + 1
        while len(sv) < 9:
            try: sv += [float(x) for x in lines[k].split()]
            except ValueError: pass
            k += 1
        if best is None or abs(eps - 0.04) < abs(best[1] - 0.04):
            best = (a, eps, sv[8])
    res[name] = best
print("stress at eps~4%:")
ok = True
prev = None
for name in names:
    b = res[name]
    if b is None:
        print(f"  {name}: NO FRAME"); ok = False; continue
    print(f"  {name}: eps={b[1]:.4f} sig_zz={b[2]:.5g}")
    if prev is not None and b[2] < prev * 0.95:
        ok = False
    prev = b[2]
# health check: no mass-scaling triggered in any run (a nonzero MAS.ERR
# would indicate a dynamic blow-up tamed by /DT/NODA/CST)
import re
for name in names:
    out = open(f"crystal_{name}_0001.out", errors="ignore").read()
    rows = re.findall(r"^ +\d+ +\S+ +\S+ NODE .*$", out, re.M)
    mas = [float(r.split()[10]) for r in rows if len(r.split()) > 10]
    if mas and max(abs(m) for m in mas) > 1e-12:
        print(f"  {name}: MASS SCALING TRIGGERED (max {max(abs(m) for m in mas)})")
        ok = False
print("CRYSTAL RATE SWEEP " + ("PASSED" if ok else "FAILED"))
sys.exit(0 if ok else 1)
PY
[ $? -ne 0 ] && FAIL=1
exit $FAIL