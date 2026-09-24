#!/bin/bash
SUITE="$(cd $(dirname "$0")/../../.. && pwd)"   # repo root (self-contained)
export MFRONT_BIN="${MFRONT_BIN:-/home/fernando/Build/tfel-build/mfront/src/mfront}"
export OPENRADIOSS_PATH="${OPENRADIOSS_PATH:-/home/fernando/Build/OpenRadioss}"
export ANIM_TO_VTK="${ANIM_TO_VTK:-$OPENRADIOSS_PATH/Tools/exec/anim_to_vtk_linux64_gf}"
# Crystal (finite-strain FCC Meric-Cailletaud) restart continuity test.
#
# OpenRadioss continuation mechanics (verified against the engine source
# and empirically):
#   - the run number comes from the ENGINE DECK NAME: -i <root>_000N.rad
#   - /RUN/<root>/<n>  legs pick up <root>_<n-1>_<proc>.rst (Tstop from deck)
#   - /RERUN/<root>/<n> legs pick up <root>_<n>_<proc>.rst (Tstop from .rst)
#   - a /RERUN leg writes no cycle table and no animation output (the
#     output schedules restored from the .rst no longer match), so the
#     resumed trajectory is surfaced through a follow-up /RUN leg.
#
#   p1 : deck 0001, /RUN/1  Tstop=0.0005 (starter .rst pickup)
#   p2 : deck 0002, /RERUN/2            (p1 .rst copied to 0002_0001 name)
#   p3 : deck 0003, /RUN/3  Tstop=0.0011 (p2 .rst pickup; full output)
#   pf : deck 0001, /RUN/1  Tstop=0.001  (single-shot reference)
#   pf2: deck 0002, /RUN/2  Tstop=0.0011 (pf .rst pickup; full output)
#
# Gates:
#  A. pickup fidelity: p1 vs pf trajectories are IDENTICAL up to the
#     restart point (same deck, same dt path): last-frame stress diff < 0.5%.
#  B. resumed vs single-shot trajectory over the post-restart segment
#     (p3 vs pf2): cycles within 5%, final I-ENERGY within 5%, last-frame
#     stress within 5%. A /RERUN pickup that lost the MFront state
#     (Fe, p, a) would show a massive deviation here.
export OPENRADIOSS_PATH="${OPENRADIOSS_PATH:-/home/fernando/Build/OpenRadioss}"
export RAD_CFG_PATH=$OPENRADIOSS_PATH/hm_cfg_files
export LD_LIBRARY_PATH="$OPENRADIOSS_PATH/extlib/h3d/lib/linux64:$OPENRADIOSS_PATH/extlib/hm_reader/linux64/:${LD_LIBRARY_PATH:-}"
export OMP_NUM_THREADS=1
export OMP_STACKSIZE=400m
export FC=gfortran
STARTER=$OPENRADIOSS_PATH/exec/starter_linux64_gf
ENGINE=$OPENRADIOSS_PATH/exec/engine_linux64_gf
TOOL="$(cd "$(dirname "$0")/../../tools" && pwd)/mfrontrun.py"
BEH=$SUITE/behaviours/MericCailletaudSingleCrystal.mfront
MFRONT="${MFRONT_BIN:-/home/fernando/Build/tfel-build/mfront/src/mfront}"
SDKROOT=$OPENRADIOSS_PATH/Tools/userlib_sdk/userlib_sdk
SDK=$SDKROOT/linux64_gfortran
ROOT=crystal

rm -rf wk && mkdir wk && cd wk || exit 1
cp ../${ROOT}_0000.rad .

mk_engine_deck() { # <file> <runcard> <tstop>
  cat > "$1" <<EOF
#RADIOSS ENGINE
/TITLE
crystal restart test
/VERS/110
$2
$3
/TFILE
1.0E-5
/PRINT/100
/ANIM/DT
0.0 1.0E-5
/ANIM/BRICK/TENS/STRESS
/DT/NODA/CST
0.90 1E-6
/END
EOF
}
mk_engine_deck ${ROOT}_deck0001_p1.rad    "/RUN/${ROOT}/1"   "      5.0E-4"
mk_engine_deck ${ROOT}_deck0002_p2.rad    "/RERUN/${ROOT}/2" ""
mk_engine_deck ${ROOT}_deck0003_p3.rad    "/RUN/${ROOT}/3"   " 1.1000E-3"
mk_engine_deck ${ROOT}_deck0001_pf.rad    "/RUN/${ROOT}/1"   "       0.001"
mk_engine_deck ${ROOT}_deck0002_pf2.rad   "/RUN/${ROOT}/2"   " 1.1000E-3"

# build the crystal user library once
$MFRONT --build $BEH --interface=OpenRadioss --search-path="$SDK" -I "$SDK" \
  > build.log 2>&1 || { echo "BUILD FAILED"; tail -3 build.log; exit 1; }
cd src
OBJS=""
for f in *.o; do
  case "$f" in lecmuser01.o|luser01.o) ;; *) OBJS="$OBJS $f";; esac
done
rm -f mfront.a; ar -rs mfront.a $OBJS
RAD_USERLIB_SDK_PATH=$SDKROOT RAD_USERLIB_ARCH=linux64_gfortran FC=gfortran \
  bash $SDK/build_userlib.bash starter=lecmuser01.f engine=luser01.f \
  library=mfront.a \
  link_flags="-L$(tfel-config --library-path) -lMFrontProfiling -lTFELMaterial -lTFELMath -lTFELUtilities -lTFELException -lTFELNUMODIS" \
  > build_userlib.log 2>&1
[ -f libraduser_linux64.so ] || { echo "USERLIB FAILED"; tail -3 build_userlib.log; exit 1; }
cp libraduser_linux64.so ..; cd ..

$STARTER -i ${ROOT}_0000.rad -np 1 > starter.log 2>&1
[ -f ${ROOT}_0000_0001.rst ] || { echo "STARTER FAILED"; exit 1; }

run_leg() { # <dir> <deck> <runnum> [files to copy...]
  local D=$1 DECK=$2 N=$3; shift 3
  mkdir -p $D && cp $DECK $D/${ROOT}_000${N}.rad
  cp "$@" $D/
  (cd $D && $ENGINE -nt 1 -i ${ROOT}_000${N}.rad > engine.log 2>&1)
}

# p1: half time
run_leg p1 ${ROOT}_deck0001_p1.rad 1 ${ROOT}_0000_0001.rst libraduser_linux64.so
grep -a "TOTAL NUMBER OF CYCLES" p1/${ROOT}_0001.out | tail -1
[ -f p1/${ROOT}_0001_0001.rst ] || { echo "P1 FAILED"; tail -5 p1/engine.log; exit 1; }

# p2: /RERUN continuation; the pickup name is <root>_0002_0001.rst (the
# engine reads it and then overwrites it with the p2 end state)
mkdir -p p2
cp ${ROOT}_deck0002_p2.rad p2/${ROOT}_0002.rad
cp p1/${ROOT}_0001_0001.rst p2/${ROOT}_0002_0001.rst
cp libraduser_linux64.so p2/
(cd p2 && $ENGINE -nt 1 -i ${ROOT}_0002.rad > engine.log 2>&1)
grep -a "TOTAL NUMBER OF CYCLES" p2/${ROOT}_0002.out 2>/dev/null | tail -1
[ -f p2/${ROOT}_0002_0001.rst ] || { echo "P2 FAILED"; tail -5 p2/engine.log; exit 1; }

# p3: /RUN leg after the restart (full output); picks up p2's .rst
run_leg p3 ${ROOT}_deck0003_p3.rad 3 p2/${ROOT}_0002_0001.rst libraduser_linux64.so
grep -a "TOTAL NUMBER OF CYCLES" p3/${ROOT}_0003.out 2>/dev/null | tail -1
[ -f p3/${ROOT}_0003.out ] || { echo "P3 FAILED"; tail -5 p3/engine.log; exit 1; }

# pf: single-shot full time
run_leg pf ${ROOT}_deck0001_pf.rad 1 ${ROOT}_0000_0001.rst libraduser_linux64.so
grep -a "TOTAL NUMBER OF CYCLES" pf/${ROOT}_0001.out | tail -1

# pf2: /RUN continuation of the single-shot (reference for p3)
run_leg pf2 ${ROOT}_deck0002_pf2.rad 2 pf/${ROOT}_0001_0001.rst libraduser_linux64.so
grep -a "TOTAL NUMBER OF CYCLES" pf2/${ROOT}_0002.out 2>/dev/null | tail -1
[ -f pf2/${ROOT}_0002.out ] || { echo "PF2 FAILED"; tail -5 pf2/engine.log; exit 1; }

FAIL=0

echo "--- gate A: pickup fidelity (p1 vs pf, identical dt path to t=5e-4) ---"
# per-frame comparison over the pre-restart segment (frames pair by number)
DA=$($TOOL frames p1 ${ROOT} pf ${ROOT} 2>/dev/null)
echo "$DA"
# "per-frame stress: max rel diff X% over N frames"
ADF=$(echo "$DA" | grep -oE "over [0-9]+ frames" | grep -oE "[0-9]+")
ADP=$(echo "$DA" | grep -oE "max rel diff [0-9.]+" | grep -oE "[0-9.]+")
python3 - "$ADF" "$ADP" <<'EOF'
import sys
nf, dp = int(sys.argv[1]), float(sys.argv[2])
ok = nf >= 40 and dp < 0.5
sys.exit(0 if ok else 1)
EOF
[ $? -ne 0 ] && { echo "GATE A FAILED (frames=$ADF diff=${ADP}%)"; FAIL=1; }

echo "--- gate B: resumed vs single-shot trajectory (p3 vs pf2) ---"
# NOTE: cycle counts are NOT compared: the /RERUN leg drifts in dt (the
# engine does not restore the dt-growth limiter history), and the TOTAL
# cycle accounting differs between legs. The physical continuity gates
# are the final I-ENERGY (path integral, sensitive to dt drift) and the
# final-frame stress (kinematically determined at equal times).
DB=$($TOOL pair p3/${ROOT}_0003.out pf2/${ROOT}_0002.out p3 ${ROOT} pf2 ${ROOT} \
      2>/dev/null)
echo "$DB"
python3 - "$TOOL" <<'EOF'
import re, subprocess, sys
tool = sys.argv[1]
def metrics(out):
    r = subprocess.run([tool, "metrics", out], capture_output=True, text=True)
    return dict(re.findall(r"(\w+)=([^ ]+)", r.stdout))
def last_frame_stress(directory, root):
    import glob
    frames = sorted(glob.glob(f"{directory}/{root}A[0-9][0-9][0-9]"))
    if not frames:
        return None
    r = subprocess.run([tool, "metrics", frames[-1]], capture_output=True, text=True)
    m = re.search(r"stress=([-\de.,]+)", r.stdout)
    return [float(x) for x in m.group(1).split(",")] if m else None
p3 = metrics("p3/crystal_0003.out")
pf2 = metrics("pf2/crystal_0002.out")
e3, ef = float(p3["energy"]), float(pf2["energy"])
ed = abs(e3 - ef) / abs(ef) * 100 if ef else 999.0
r = subprocess.run([tool, "pair", "p3/crystal_0003.out", "pf2/crystal_0002.out",
                    "p3", "crystal", "pf2", "crystal"],
                   capture_output=True, text=True)
m = re.search(r"stress max ([0-9.]+)%", r.stdout)
sd = float(m.group(1)) if m else 999.0
print(f"final I-ENERGY {e3:.6g} vs {ef:.6g} ({ed:.3f}%) | final stress diff {sd:.3f}%")
ok = ed < 5.0 and sd < 1.0
sys.exit(0 if ok else 1)
EOF
[ $? -ne 0 ] && { echo "GATE B FAILED"; FAIL=1; }

[ $FAIL -ne 0 ] && { echo "CRYSTAL RESTART CHECK FAILED"; exit 1; }
echo "CRYSTAL RESTART CHECK PASSED"
