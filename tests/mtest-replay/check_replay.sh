#!/bin/bash
# MTest replay validation: rebuild the reference laws via the generic
# interface and replay the committed high-precision Radioss histories
# (tests/mtest-replay/*.json) through them, comparing the stress
# history against the values the engine fed back into the element.
#
# Usage: ./check_replay.sh
#
# The timelines were captured with capture.sh (MFRONT_OR_DEBUG dumps,
# parsed by parse_debug.py). Per-law tolerances: crystal/olh/hcp are
# machine precision; bcc carries one 3.65e-8 outlier at the transition
# into sub-stepping; huang rings through a stiff stress reversal (the
# engine's own explicit response oscillates there) and matches to
# <=6.7e-3 relative per component (<=0.05% of the local swing) with
# machine precision on every other segment — see README.md.
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
. "$HERE/laws_table.sh"
SUITE="$(cd "$HERE/.." && pwd)"   # repo root
export MFRONT_BIN="${MFRONT_BIN:-/home/fernando/Build/tfel-build/mfront/src/mfront}"
export OPENRADIOSS_PATH="${OPENRADIOSS_PATH:-/home/fernando/Build/OpenRadioss}"
export ANIM_TO_VTK="${ANIM_TO_VTK:-$OPENRADIOSS_PATH/Tools/exec/anim_to_vtk_linux64_gf}"

PY="${PY:-/usr/bin/python3}"
MFRONT_BIN="${MFRONT_BIN:-/home/fernando/Build/tfel-build/mfront/src/mfront}"
BEH="$HERE/../../behaviours"

build_generic() {  # name, behaviour
  rm -rf "wk_$1"
  mkdir "wk_$1"
  ( cd "wk_$1" && timeout 280 $MFRONT_BIN --obuild --interface=generic \
      "$BEH/$2" > build.log 2>&1 )
  if [ ! -f "wk_$1/src/libBehaviour.so" ]; then
    echo "$1 GENERIC BUILD FAILED"; tail -3 "wk_$1/build.log"; exit 1
  fi
  echo "GENERIC_LIB=$(cd "wk_$1" && pwd)/src/libBehaviour.so"
}

compare() {  # name, replay-script, timeline, output-file, tolerance
  ( cd "$HERE" && $PY "$HERE/$2" "$HERE/$3" "$HERE/$4" > "$1.log" 2>&1 )
  if [ $? -ne 0 ] || [ ! -f "$HERE/$4" ]; then
    echo "$1 REPLAY FAILED"; tail -4 "$HERE/$1.log"; exit 1
  fi
  local rc
  rc=$($PY "$HERE/compare.py" "$HERE/$3" "$HERE/$4" "$5")
  echo "$1 $rc"
  [ "${rc%% *}" = "PASS" ]
}

# build the generic libraries (one wk_<name> per table row); a failed
# build does not abort the check — the row is skipped with a message
# so one broken law cannot hide the others' verdicts
failed_builds=""
while IFS='|' read -r name beh _cls _tl _dat _tol; do
  build_generic "$name" "$beh" || { failed_builds="$failed_builds $name"; }
done < <(replay_rows)

rc=0
# all rows replay through replay.py (BEHAVIOUR_NAME-driven), the same
# code path for every law
while IFS='|' read -r name beh cls tl dat tol; do
  case " $failed_builds " in
    *" $name "*)
      echo "$name SKIP (generic build failed)"; rc=1; continue ;;
  esac
  GENERIC_LIB="$(cd "wk_$name" && pwd)/src/libBehaviour.so" \
    BEHAVIOUR_NAME="$cls" \
    compare "$name" replay.py "$tl" "$dat" "$tol" || rc=1
done < <(replay_rows)
exit $rc