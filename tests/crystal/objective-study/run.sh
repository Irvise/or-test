#!/bin/bash
# objective-policy finite-strain coverage (A2):
#  1. the crystal law with @OpenRadiossFramePolicy objective under
#     /PROP/TYPE6 (Ismstr=10, rotating frame, confined tension+shear)
#     vs the legacy build: per-frame stress agreement
#  2. restart pickup with the frame R stored in UVAR: a split run
#     (Tstop 5e-4, then /RUN root/2) must reproduce the single-shot
#     final stress exactly
SUITE="$(cd $(dirname "$0")/../../.. && pwd)"   # repo root (self-contained)
export MFRONT_BIN="${MFRONT_BIN:-/home/fernando/Build/tfel-build/mfront/src/mfront}"
export OPENRADIOSS_PATH="${OPENRADIOSS_PATH:-/home/fernando/Build/OpenRadioss}"
export ANIM_TO_VTK="${ANIM_TO_VTK:-$OPENRADIOSS_PATH/Tools/exec/anim_to_vtk_linux64_gf}"
R=$SUITE/run_test.sh
HERE="$(cd "$(dirname "$0")" && pwd)"

OBJ=$HERE/MericCailletaudSingleCrystalObj.mfront
LEG=$HERE/../../../behaviours/MericCailletaudSingleCrystal.mfront
FAIL=0

# 1. objective vs legacy on the rotating TYPE6 shear deck
timeout 1500 $R "$OBJ" objs_0000.rad objs_0001.rad . > run_obj.log 2>&1
[ $? -ne 0 ] && { echo "objective run FAILED"; tail -3 run_obj.log; FAIL=1; }
timeout 1500 $R "$LEG" objs_0000.rad objs_0001.rad . > run_leg.log 2>&1
[ $? -ne 0 ] && { echo "legacy run FAILED"; tail -3 run_leg.log; FAIL=1; }
[ $FAIL -ne 0 ] && exit 1
OUT=$(/usr/bin/python3 "$HERE/../../tools/mfrontrun.py" frames . objs . objs)
echo "objective-vs-legacy: $OUT"
echo "$OUT" | grep -q "max rel diff 0.000%" || { echo "OBJ/LEGACY CHECK FAILED"; FAIL=1; }

# 2. restart pickup (frame R in UVAR)
rm -rf leg && mkdir leg && cd leg || exit 1
cp ../objs_0000.rad objs2_0000.rad
cp ../objs2_0001.rad ../objs2_0002.rad .
timeout 900 $R "$OBJ" objs2_0000.rad objs2_0001.rad . > run_leg1.log 2>&1
[ $? -ne 0 ] && { echo "leg1 FAILED"; tail -3 run_leg1.log; exit 1; }
timeout 900 $OPENRADIOSS_PATH/exec/engine_linux64_gf -nt 8 \
  -i objs2_0002.rad > leg2.log 2>&1
[ $? -ne 0 ] && { echo "leg2 FAILED"; tail -3 leg2.log; exit 1; }
# match frames by TIME (the restarted run adds one extra final frame
# and its frame counter restarts, so index-based comparison is wrong)
/usr/bin/python3 - "$HERE" <<'PY' || FAIL=1
import glob, subprocess, sys
here = sys.argv[1]
anim = os.environ.get("ANIM_TO_VTK", os.path.join(os.environ.get("OPENRADIOSS_PATH", "/home/fernando/Build/OpenRadioss"), "Tools", "exec", "anim_to_vtk_linux64_gf"))

def frames(spec):
    out = []
    for a in sorted(glob.glob(spec)):
        txt = subprocess.run([anim, a], capture_output=True).stdout.decode()
        i = txt.find("TIME")
        t = float(txt[i:].split("\n")[1])
        i = txt.find("TENSORS 3DELEM_Stress")
        vals = []
        lines = txt[i:].split("\n")[1:]
        k = 0
        while len(vals) < 9:
            if lines[k].strip():
                vals += [float(x) for x in lines[k].split()]
            k += 1
        out.append((t, vals))
    return out

ref = frames(f"{here}/objsA[0-9][0-9][0-9]")
new = frames(f"{here}/leg/objs2A[0-9][0-9][0-9]")
worst = 0.0
for t, s in new:
    tr, sr = min(ref, key=lambda r: abs(r[0] - t))
    if abs(tr - t) > 1e-9:
        continue  # the extra final frame of the restarted run
    d = max(abs(a - b) / max(1.0, abs(b)) for a, b in zip(s, sr))
    worst = max(worst, d)
print(f"restart pickup: worst matched-time stress diff {worst:.2e}")
sys.exit(0 if worst == 0.0 else 1)
PY
exit $FAIL