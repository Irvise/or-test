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
  ortho-law)    D="$BASE/single-element/ortho-law";   B=$BEH/OrthotropicLinearHardeningOpenRadioss.mfront; S=ortho_0000.rad; E=ortho_0001.rad ;;
  multi-material) D="$BASE/single-element/multi-material"; B="" ; S=""; E="";;
  extreme-*)    D="$BASE/single-element/extreme";     B="" ; S=""; E="";;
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
    timeout 280 $R "$B" "$S" "$E" . > run.log 2>&1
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
    E1=$(grep -aE "^ +[0-9]+ +[0-9]\.[0-9]+E-[0-9]+ +[0-9]\.[0-9]+E-[0-9]+ +NODE +1 " s_mfront/mfront_0001.out | tail -1 | awk '{print $7}')
    E2=$(grep -aE "^ +[0-9]+ +[0-9]\.[0-9]+E-[0-9]+ +[0-9]\.[0-9]+E-[0-9]+ +NODE +1 " s_native/native_0001.out | tail -1 | awk '{print $7}')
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
    rm -f multi_0000.out multi_0001.out multi_0000_0001.rst multi_0001_0001.rst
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
  *)
    timeout 280 $R "$B" "$S" "$E" . > run.log 2>&1
    if [ $? -ne 0 ]; then
      echo "$CASE FAILED"; tail -3 run.log; exit 1
    fi
    echo "$CASE $(metrics mfront)"
    ;;
esac
