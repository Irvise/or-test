#!/bin/bash
OR_TEST_ROOT="${OR_TEST_ROOT:-$(git -C "$(dirname "${BASH_SOURCE[0]}")" rev-parse --show-toplevel 2>/dev/null)}"
if [ -z "$OR_TEST_ROOT" ]; then
    echo "or_test: cannot locate the repository root; run from a git checkout" >&2
    return 1 2>/dev/null || exit 1
fi
. "$OR_TEST_ROOT/tests/lib/env.sh"
or_require_mfront || exit 1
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

PY="${PY:-$PYTHON}"
if ! "$PY" -c 'import mtest; mtest.MTest' >/dev/null 2>&1; then
  echo "mtest-replay requires the Python mtest module;" >&2
  echo "build TFEL with -Denable-python-bindings=ON or put bindings/python on PYTHONPATH" >&2
  exit 1
fi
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