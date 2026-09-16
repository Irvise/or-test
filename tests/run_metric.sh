#!/bin/bash
# Run one test case and emit a metrics line for the golden baseline.
#
# Usage: ./run_metric.sh <case>
# Run from tests/ (or any dir); cases live in sub-directories named
# after the case (e.g. single-element/kin). Conventions in AGENTS.md.
# Emits: "<case> cycles=<N> energy=<E> stress=<9 comma-separated floats>"
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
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

case "$CASE" in
  kin)          D="$BASE/single-element/kin";         B=$BEH/ElasticTest.mfront;            S=small_plast_0000.rad; E=small_plast_0001.rad ;;
  law44-shear)  D="$BASE/single-element/law44-shear"; B=$BEH/CowperSymondsPlasticity.mfront; S=mfront_0000.rad;      E=mfront_0001.rad ;;
  law2-jc)      D="$BASE/single-element/law2-jc";     B=$BEH/JCRK.mfront;                    S=mfront_0000.rad; E=mfront_0001.rad ;;
  maxwell)      D="$BASE/single-element/maxwell";     B=$BEH/GeneralizedMaxwell.mfront;      S=mfront_0000.rad; E=mfront_0001.rad ;;
  temperature)  D="$BASE/single-element/temperature"; B=$BEH/TemperatureCheck.mfront;        S=temperature_0000.rad; E=temperature_0001.rad ;;
  nan-probe)    D="$BASE/single-element/nan-probe";   B=$BEH/NaNProbe.mfront;                S=NaNProbe_0000.rad; E=NaNProbe_0001.rad ;;
  crystal)      D="$BASE/single-element/crystal";     B=$BEH/MericCailletaudSingleCrystal.mfront; S=crystal_0000.rad; E=crystal_0001.rad ;;
  crystal-bcc)  D="$BASE/single-element/crystal-schmid"; B=$BEH/MericCailletaudBCCSingleCrystal.mfront; S=bcc_001_0000.rad; E=bcc_001_0001.rad ;;
  crystal-schmid-fcc) D="$BASE/single-element/crystal-schmid"; B=$BEH/MericCailletaudSingleCrystal.mfront; S=fcc_001_0000.rad; E=fcc_001_0001.rad ;;
  ortho-law)    D="$BASE/single-element/ortho-law";   B=$BEH/OrthotropicLinearHardeningOpenRadioss.mfront; S=ortho_0000.rad; E=ortho_0001.rad ;;
  multi-material) D="$BASE/single-element/multi-material"; B="" ; S=""; E="";;
  dispatch)       D="$BASE/single-element/multi-material/dispatch"; B="" ; S=""; E="";;
  extreme-*)    D="$BASE/single-element/extreme";     B="" ; S=""; E="";;
  dogbone-fcc)   D="$BASE/crystal/dogbone-fcc";  B=$BEH/MericCailletaudSingleCrystal.mfront; S=dogbone_ax001_0000.rad; E=dogbone_ax001_0001.rad ;;
  dogbone-fcc111) D="$BASE/crystal/dogbone-fcc"; B=$BEH/MericCailletaudSingleCrystal.mfront; S=dogbone_ax111_0000.rad; E=dogbone_ax111_0001.rad ;;
  hexbar-001)    D="$BASE/crystal/dogbone-hexa"; B=$BEH/MericCailletaudSingleCrystal.mfront; S=hexbar_ax001_0000.rad; E=hexbar_ax001_0001.rad ;;
  hexbar-111)    D="$BASE/crystal/dogbone-hexa"; B=$BEH/MericCailletaudSingleCrystal.mfront; S=hexbar_ax111_0000.rad; E=hexbar_ax111_0001.rad ;;
  polycrystal)   D="$BASE/crystal/polycrystal";  B="" ; S=""; E="";;
  # T is the run_metric timeout for the generic branch; the 10k-element
  # dogbone crystal runs (build + 1000 explicit cycles) exceed the 280s
  # default (symptom: SIGTERM at ~cycle 850, "User or system abort")
  dogbone-fcc*)  T=1200 ;;
  hexbar-*)      T=1200 ;;
  *) echo "unknown case: $CASE"; exit 1 ;;
esac

cd "$D" || exit 1
rm -rf metric_wk && mkdir metric_wk && cd metric_wk
# keep the original deck names: the engine /RUN root must match the starter root
if [ -n "$S" ]; then
  cp ../"$S" .
  cp ../"$E" .
  ROOT="${S%_0000.rad}"
fi

case "$CASE" in
  nan-probe)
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
    P=${CASE#extreme-}
    B=$BEH/JCRK.mfront
    case $P in s*) B=$BEH/CowperSymondsPlasticity.mfront;; esac
    for side in mfront native; do
      rm -rf s_$side && mkdir s_$side && cd s_$side
      cp ../../${side}_${P}_0000.rad ${side}_0000.rad
      cp ../../${side}_${P}_0001.rad ${side}_0001.rad
      timeout 280 $R "$B" ${side}_0000.rad ${side}_0001.rad . > run.log 2>&1
      [ $? -ne 0 ] && { echo "$CASE $side FAILED"; tail -3 run.log; exit 1; }
      cd ..
    done
    E1=$(grep -aE "^ +[0-9]+ +[0-9]\.[0-9]+E-[0-9]+ +[0-9]\.[0-9]+E-[0-9]+ +NODE +[0-9]+ " s_mfront/mfront_0001.out | tail -1 | awk '{print $7}')
    E2=$(grep -aE "^ +[0-9]+ +[0-9]\.[0-9]+E-[0-9]+ +[0-9]\.[0-9]+E-[0-9]+ +NODE +[0-9]+ " s_native/native_0001.out | tail -1 | awk '{print $7}')
    C1=$(grep -a 'TOTAL NUMBER OF CYCLES' s_mfront/mfront_0001.out | grep -oE '[0-9]+' | tail -1)
    C2=$(grep -a 'TOTAL NUMBER OF CYCLES' s_native/native_0001.out | grep -oE '[0-9]+' | tail -1)
    if [ "$C1" != "$C2" ]; then echo "$CASE FAILED (cycles $C1 vs $C2)"; exit 1; fi
    echo "$CASE cycles=$C1 energy=$E1 mdiff=$(python3 -c "print(f'{abs($E1-$E2)/max(abs($E2),1e-30)*100:.2e}')")"
    ;;
  multi-material)
    # two numbered behaviours (USER7 + USER12) prebuilt into lib/;
    # rebuild if missing, then run starter+engine directly (the deck
    # references two /MAT/USER cards, no single behaviour rebuild
    # applies)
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
    cd "$D" || exit 1
    T=2400 MAXTIME=2400 ./run.sh > run_metric.log 2>&1
    if [ $? -ne 0 ]; then
      echo "$CASE FAILED"; tail -3 run_metric.log; exit 1
    fi
    lasta=$(ls -v wk/polycrystalA[0-9][0-9][0-9] 2>/dev/null | tail -1)
    echo "$CASE $($TOOL metrics wk/polycrystal_0001.out ${lasta:+$lasta})"
    ;;
  *)
    T=${T:-280}
    timeout $T $R "$B" "$S" "$E" . > run.log 2>&1
    if [ $? -ne 0 ]; then
      echo "$CASE FAILED"; tail -3 run.log; exit 1
    fi
    echo "$CASE $(metrics mfront)"
    ;;
esac
