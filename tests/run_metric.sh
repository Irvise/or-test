#!/bin/bash
# Run one test case and emit a metrics line for the golden baseline.
#
# Usage: ./run_metric.sh <case>
# Run from tests/ (or any dir). Conventions in AGENTS.md.
#
# Standard cases are declared in the CASES table below (one line per
# case: name|dir|behaviour|starter|engine|timeout — dir relative to
# tests/, behaviour relative to behaviours/, timeout for run_test.sh).
# Everything runs in a fresh metric_wk/ under the case directory.
# Special cases (their own multi-run / abort-expecting logic) stay in
# the case statement at the bottom.
#
# Emits: "<case> cycles=<N> energy=<E> stress=<9 comma-separated
# floats>" (special branches: "abort-ok", mdiff pairs, dispatch check).
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
SUITE="$(cd "$HERE/.." && pwd)"   # repo root
export MFRONT_BIN="${MFRONT_BIN:-/home/fernando/Build/tfel-build/mfront/src/mfront}"
export OPENRADIOSS_PATH="${OPENRADIOSS_PATH:-/home/fernando/Build/OpenRadioss}"
export ANIM_TO_VTK="${ANIM_TO_VTK:-$OPENRADIOSS_PATH/Tools/exec/anim_to_vtk_linux64_gf}"

R="$HERE/../run_test.sh"
TOOL="$HERE/tools/mfrontrun.py"
BEH="$HERE/../behaviours"
BASE="$HERE"
CASE="$1"

# metrics: extract cycles / final I-ENERGY / last-frame stress for ROOT
metrics() {
  local lasta
  lasta=$(ls -v ${ROOT}A[0-9][0-9][0-9] 2>/dev/null | tail -1)
  if [ -n "$lasta" ]; then
    $TOOL metrics ${ROOT}_0001.out "$lasta"
  else
    $TOOL metrics ${ROOT}_0001.out
  fi
}

# ---- standard cases -----------------------------------------------------
# name|dir|behaviour|starter|engine|timeout
# Timeouts >280s: the geometry cases (build + 1000 explicit cycles on
# 6k-10k elements) exceed the 280s default (symptom: SIGTERM at
# ~cycle 850, "User or system abort").
CASES='
kin|single-element/kin|ElasticTest.mfront|small_plast_0000.rad|small_plast_0001.rad|280
law44-shear|single-element/law44-shear|CowperSymondsPlasticity.mfront|mfront_0000.rad|mfront_0001.rad|280
law2-jc|single-element/law2-jc|JCRK.mfront|mfront_0000.rad|mfront_0001.rad|280
maxwell|single-element/maxwell|GeneralizedMaxwell.mfront|mfront_0000.rad|mfront_0001.rad|280
temperature|single-element/temperature|TemperatureCheck.mfront|temperature_0000.rad|temperature_0001.rad|280
crystal|single-element/crystal|MericCailletaudSingleCrystal.mfront|crystal_0000.rad|crystal_0001.rad|280
crystal-bcc|single-element/crystal-schmid|MericCailletaudBCCSingleCrystal.mfront|bcc_001_0000.rad|bcc_001_0001.rad|280
crystal-schmid-fcc|single-element/crystal-schmid|MericCailletaudSingleCrystal.mfront|fcc_001_0000.rad|fcc_001_0001.rad|280
ortho-law|single-element/ortho-law|OrthotropicLinearHardeningOpenRadioss.mfront|ortho_0000.rad|ortho_0001.rad|280
dogbone-fcc|crystal/dogbone-fcc|MericCailletaudSingleCrystal.mfront|dogbone_ax001_0000.rad|dogbone_ax001_0001.rad|1200
dogbone-fcc111|crystal/dogbone-fcc|MericCailletaudSingleCrystal.mfront|dogbone_ax111_0000.rad|dogbone_ax111_0001.rad|1200
hexbar-001|crystal/dogbone-hexa|MericCailletaudSingleCrystal.mfront|hexbar_ax001_0000.rad|hexbar_ax001_0001.rad|1200
hexbar-111|crystal/dogbone-hexa|MericCailletaudSingleCrystal.mfront|hexbar_ax111_0000.rad|hexbar_ax111_0001.rad|1200
defstr-mfront|single-element/defstr|JCRK.mfront|mfront_0000.rad|mfront_0001.rad|280
ogden-fs|single-element/ogden-fs|Ogden.mfront|mfront_0000.rad|mfront_0001.rad|280
huangbar-001|crystal/dogbone-hexa|HuangSingleCrystal.mfront|hexbar_ax001_0000.rad|hexbar_ax001_0001.rad|1200
huangbar-111|crystal/dogbone-hexa|HuangSingleCrystal.mfront|hexbar_ax111_0000.rad|hexbar_ax111_0001.rad|1200
hcpbar-001|crystal/dogbone-hexa|MericCailletaudHCPSingleCrystal.mfront|hexbar_ax001_0000.rad|hexbar_ax001_0001.rad|1200
hcpbar-111|crystal/dogbone-hexa|MericCailletaudHCPSingleCrystal.mfront|hexbar_ax111_0000.rad|hexbar_ax111_0001.rad|1200
'

ROW=$(echo "$CASES" | grep -E "^$CASE\|" || true)

if [ -n "$ROW" ]; then
  IFS='|' read -r _ DREL B S E T <<< "$ROW"
  D="$BASE/$DREL"
  cd "$D" || exit 1
  rm -rf metric_wk && mkdir metric_wk && cd metric_wk
  # keep the original deck names: the engine /RUN root must match the
  # starter root
  cp "../$S" "../$E" .
  ROOT="${S%_0000.rad}"
  timeout "$T" $R "$BEH/$B" "$S" "$E" . > run.log 2>&1
  if [ $? -ne 0 ]; then
    echo "$CASE FAILED"; tail -3 run.log; exit 1
  fi
  echo "$CASE $(metrics)"
  exit 0
fi

# ---- special cases -------------------------------------------------------
case "$CASE" in
  nan-probe)
    D="$BASE/single-element/nan-probe"; B=$BEH/NaNProbe.mfront
    S=NaNProbe_0000.rad; E=NaNProbe_0001.rad
    cd "$D" || exit 1
    rm -rf metric_wk && mkdir metric_wk && cd metric_wk
    cp "../$S" "../$E" .
    # pinned to 1 thread: the engine's error-exit path segfaults under
    # OpenMP threads and the unflushed engine.log then hides the NaN
    # diagnostic this gate greps for (the detection itself is
    # thread-independent - the diagnostic fires identically)
    OMP_NUM_THREADS=1 timeout 280 $R "$B" "$S" "$E" . > run.log 2>&1
    if [ $? -eq 0 ]; then
      echo "$CASE UNEXPECTED-SUCCESS"; exit 1
    fi
    # the probe is expected to abort with the NaN diagnostic
    if grep -aq "MFront/OpenRadioss error: NaN" engine.log 2>/dev/null; then
      echo "$CASE abort-ok"
      exit 0
    fi
    echo "$CASE FAILED (no NaN diagnostic)"; tail -3 run.log; exit 1
    ;;
  extreme-*)
    D="$BASE/single-element/extreme"
    P=${CASE#extreme-}
    B=$BEH/JCRK.mfront
    case $P in s*) B=$BEH/CowperSymondsPlasticity.mfront;; esac
    cd "$D" || exit 1
    rm -rf metric_wk && mkdir metric_wk && cd metric_wk
    for side in mfront native; do
      rm -rf s_$side && mkdir s_$side && cd s_$side
      cp ../../${side}_${P}_0000.rad ${side}_0000.rad
      cp ../../${side}_${P}_0001.rad ${side}_0001.rad
      timeout 280 $R "$B" ${side}_0000.rad ${side}_0001.rad . > run.log 2>&1
      [ $? -ne 0 ] && { echo "$CASE $side FAILED"; tail -3 run.log; exit 1; }
      cd ..
    done
    # thread-agnostic: the trailing element id in the cycle table varies
    # with thread scheduling (the energies do not). Anchored on the
    # 13-column cycle-table row and fail-checked: an unanchored regex
    # returning empty used to PASS silently with a bogus mdiff (the
    # vacuous-regex class that hit the crystal-rates MAS.ERR gate).
    E1=$(grep -aE "^ +[0-9]+ +[0-9]\.[0-9]+E-[0-9]+ +[0-9]\.[0-9]+E-[0-9]+ +NODE .*$" s_mfront/mfront_0001.out | tail -1 | awk '{print $7}')
    E2=$(grep -aE "^ +[0-9]+ +[0-9]\.[0-9]+E-[0-9]+ +[0-9]\.[0-9]+E-[0-9]+ +NODE .*$" s_native/native_0001.out | tail -1 | awk '{print $7}')
    C1=$(grep -a 'TOTAL NUMBER OF CYCLES' s_mfront/mfront_0001.out | grep -oE '[0-9]+' | tail -1)
    C2=$(grep -a 'TOTAL NUMBER OF CYCLES' s_native/native_0001.out | grep -oE '[0-9]+' | tail -1)
    if [ -z "$E1" ] || [ -z "$E2" ] || [ -z "$C1" ] || [ -z "$C2" ]; then
      echo "$CASE FAILED (metric extraction empty: E1=$E1 E2=$E2 C1=$C1 C2=$C2)"
      exit 1
    fi
    if [ "$C1" != "$C2" ]; then echo "$CASE FAILED (cycles $C1 vs $C2)"; exit 1; fi
    echo "$CASE cycles=$C1 energy=$E1 mdiff=$(/usr/bin/python3 -c "print(f'{abs($E1-$E2)/max(abs($E2),1e-30)*100:.2e}')")"
    ;;
  multi-material)
    # two numbered behaviours (USER7 + USER12) prebuilt into lib/;
    # rebuild if missing, then run starter+engine directly (the deck
    # references two /MAT/USER cards, no single behaviour rebuild
    # applies)
    D="$BASE/single-element/multi-material"
    if [ ! -f "$D/libraduser_linux64.so" ]; then
      (cd "$D/lib" && ./build.sh) > /dev/null 2>&1 \
        || { echo "$CASE FAILED (library build)"; exit 1; }
    fi
    cd "$D" || exit 1
    export OPENRADIOSS_PATH="${OPENRADIOSS_PATH:-/home/fernando/Build/OpenRadioss}"
    export LD_LIBRARY_PATH="$OPENRADIOSS_PATH/extlib/h3d/lib/linux64:$OPENRADIOSS_PATH/extlib/hm_reader/linux64/:${LD_LIBRARY_PATH:-}"
    export RAD_CFG_PATH="$OPENRADIOSS_PATH/hm_cfg_files"
    export OMP_NUM_THREADS=1
    rm -f multi_0000.out multi_0001.out multi_0000_0001.rst multi_0001_0001.rst \
          multiA[0-9][0-9][0-9] multiT01
    # also drop stale committed/old run artifacts: a previous run with
    # more animation frames would otherwise feed the metrics
    timeout 120 "$OPENRADIOSS_PATH/exec/starter_linux64_gf" -i multi_0000.rad -np 1 > starter.log 2>&1
    if [ ! -f multi_0000_0001.rst ]; then
      echo "$CASE FAILED (starter)"; grep -a ERROR multi_0000.out | tail -2; exit 1
    fi
    timeout 280 "$OPENRADIOSS_PATH/exec/engine_linux64_gf" -nt 1 -i multi_0001.rad > engine.log 2>&1
    if [ $? -ne 0 ]; then
      echo "$CASE FAILED (engine)"; grep -a ERROR multi_0001.out | tail -2; exit 1
    fi
    lasta=$(ls -v multiA[0-9][0-9][0-9] 2>/dev/null | tail -1)
    if [ -n "$lasta" ]; then
      echo "$CASE $($TOOL metrics multi_0001.out "$lasta")"
    else
      echo "$CASE $($TOOL metrics multi_0001.out)"
    fi
    exit 0
    ;;
  dispatch)
    # per-card law-number dispatch gate: the same single-brick deck is
    # run twice with only the /MAT/USER law number changed (USER07 =
    # elastic, USER12 = Cowper-Symonds plasticity). If dispatch is
    # broken, both runs resolve the same generated routine and the
    # final stresses coincide. Uses the library built by the
    # multi-material case (lib/build.sh).
    D="$BASE/single-element/multi-material/dispatch"
    if [ ! -f "$D/../libraduser_linux64.so" ]; then
      (cd "$D/.." && lib/build.sh) > /dev/null 2>&1 \
        || { echo "$CASE FAILED (library build)"; exit 1; }
    fi
    cd "$D" || exit 1
    export OPENRADIOSS_PATH="${OPENRADIOSS_PATH:-/home/fernando/Build/OpenRadioss}"
    export LD_LIBRARY_PATH="$OPENRADIOSS_PATH/extlib/h3d/lib/linux64:$OPENRADIOSS_PATH/extlib/hm_reader/linux64/:${LD_LIBRARY_PATH:-}"
    export RAD_CFG_PATH="$OPENRADIOSS_PATH/hm_cfg_files"
    export OMP_NUM_THREADS=1
    # the solvers resolve the user library from the working directory:
    # link the shared library here
    ln -sf ../libraduser_linux64.so .
    run_one() {
      local n="$1"
      rm -f ${n}_0000.out ${n}_0001.out ${n}_0000_0001.rst ${n}_0001_0001.rst ${n}A[0-9][0-9][0-9]
      timeout 120 "$OPENRADIOSS_PATH/exec/starter_linux64_gf" -i ${n}_0000.rad -np 1 > ${n}_starter.log 2>&1
      if [ ! -f ${n}_0000_0001.rst ]; then
        echo "$CASE FAILED (${n} starter)"; grep -a ERROR ${n}_0000.out | tail -2; exit 1
      fi
      timeout 280 "$OPENRADIOSS_PATH/exec/engine_linux64_gf" -nt 1 -i ${n}_0001.rad > ${n}_engine.log 2>&1
      if [ $? -ne 0 ]; then
        echo "$CASE FAILED (${n} engine)"; grep -a ERROR ${n}_0001.out | tail -2; exit 1
      fi
      local lasta
      lasta=$(ls -v ${n}A[0-9][0-9][0-9] 2>/dev/null | tail -1)
      $TOOL metrics ${n}_0001.out "$lasta"
    }
    R7=$(run_one single07) || exit 1
    R12=$(run_one single12) || exit 1
    S7=$(echo "$R7" | sed -n 's/.*stress=\([^,]*\),.*/\1/p')
    S12=$(echo "$R12" | sed -n 's/.*stress=\([^,]*\),.*/\1/p')
    if [ -z "$S7" ] || [ -z "$S12" ]; then
      echo "$CASE FAILED (no stress metric)"; echo "  $R7"; echo "  $R12"; exit 1
    fi
    # elastic vs plastic: the sigma_xx values must clearly differ
    D=$(python3 -c "print(f'{abs($S7-$S12)/max(abs($S7),1e-30)*100:.1f}')")
    if python3 -c "exit(0 if abs($S7-$S12) > 0.2*max(abs($S7),abs($S12)) else 1)"; then
      echo "$CASE ok (single07 stress=$S7 vs single12 stress=$S12, ${D}% apart)"
      exit 0
    fi
    echo "$CASE FAILED (stresses too close: $S7 vs $S12 — dispatch may be broken)"
    exit 1
    ;;
  polycrystal)
    # two crystal laws (USER01 + USER02) in one library; build + run via
    # the dedicated runner (the metric timeout is much larger: the
    # two-law mfront build alone takes minutes)
    D="$BASE/crystal/polycrystal"
    cd "$D" || exit 1
    T=2400 MAXTIME=2400 ./run.sh > run_metric.log 2>&1
    if [ $? -ne 0 ]; then
      echo "$CASE FAILED"; tail -3 run_metric.log; exit 1
    fi
    lasta=$(ls -v wk/polycrystalA[0-9][0-9][0-9] 2>/dev/null | tail -1)
    echo "$CASE $($TOOL metrics wk/polycrystal_0001.out ${lasta:+$lasta})"
    ;;
  *)
    echo "unknown case: $CASE (not in the run_metric.sh CASES table or special branches)"
    exit 1
    ;;
esac