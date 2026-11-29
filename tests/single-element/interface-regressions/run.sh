#!/bin/bash
# Regression tests for the OpenRadioss interface fixes:
#   - BULKV <= 0 disables the native pressure replacement;
#   - SIGY falls back to 1e30 without a YieldStrength state variable;
#   - FPSCHK/TEMPCHK are real one-time SAVE flags;
#   - the sub-step count is protected against a tiny rdt;
#   - error_msg is cleared between calls.
OR_TEST_ROOT="${OR_TEST_ROOT:-$(git -C "$(dirname "${BASH_SOURCE[0]}")" rev-parse --show-toplevel 2>/dev/null)}"
if [ -z "$OR_TEST_ROOT" ]; then
    echo "or_test: cannot locate the repository root; run from a git checkout" >&2
    return 1 2>/dev/null || exit 1
fi
. "$OR_TEST_ROOT/tests/lib/env.sh"
set -u
or_require_mfront || exit 1
or_require_solver || exit 1
or_require_sdk || exit 1

HERE="$(cd "$(dirname "$0")" && pwd)"
R="$OR_TEST_ROOT/run_test.sh"
TOOL="$OR_TEST_ROOT/tests/tools/mfrontrun.py"
BEH="$OR_TEST_ROOT/behaviours"
PASS=0
FAIL=0
ok() { printf '%-36s PASS\n' "$1"; PASS=$((PASS + 1)); }
ko() { printf '%-36s FAIL (%s)\n' "$1" "$2"; FAIL=$((FAIL + 1)); }

G="$(mktemp -d "${TMPDIR:-/tmp}/or_regressions_XXXXXX")"
trap 'rm -rf "$G"' EXIT

generate() {  # source.mfront, outdir
    local src="$1"
    local out="$2"
    rm -rf "$out"
    mkdir -p "$out"
    cp "$src" "$out/case.mfront"
    ( cd "$out" && "$MFRONT_BIN" --interface=OpenRadioss case.mfront \
        > gen.log 2>&1 )
}

# --- code-generation checks ------------------------------------------------
if generate "$HERE/PlasticNoYield.mfront" "$G/plastic"; then
    if grep -Fq 'SIGY(IDX) = 1.E30' "$G/plastic/src/luser01.f"; then
        ok "SIGY fallback emitted"
    else
        ko "SIGY fallback emitted" "1e30 assignment missing"
    fi
else
    ko "SIGY fallback emitted" "generation failed"
fi

if generate "$BEH/FullWiring.mfront" "$G/fullwiring"; then
    if grep -Fq 'SIGY(IDX) = STATEV_ETS(SIGYIDX)' \
            "$G/fullwiring/src/luser01.f"; then
        ok "SIGY channel from YieldStrength"
    else
        ko "SIGY channel from YieldStrength" "state-variable copy missing"
    fi
else
    ko "SIGY channel from YieldStrength" "generation failed"
fi

if generate "$HERE/OrthoMissingBulk.mfront" "$G/bulk"; then
    luser="$G/bulk/src/luser01.f"
    if grep -Fq '(BULKV.GT.0.D0)' "$luser" &&
       grep -Fq 'correction (disabled' "$luser"; then
        ok "BULKV<=0 guard emitted"
    else
        ko "BULKV<=0 guard emitted" "guard/warning missing"
    fi
    if [ "$(grep -c 'error_msg\[0\]' "$G/bulk/src/luser01-interface.cxx")" -ge 2 ]; then
        ok "error_msg cleared before calls"
    else
        ko "error_msg cleared before calls" "at least two clears"
    fi
    if grep -Fq 'rdt_request' "$G/bulk/src/luser01-interface.cxx" &&
       grep -Fq '>= 100.0' "$G/bulk/src/luser01-interface.cxx"; then
        ok "sub-step count capped before cast"
    else
        ko "sub-step count capped before cast" "guard missing"
    fi
else
    ko "BULKV<=0 guard emitted" "generation failed"
fi

if generate "$BEH/Ogden.mfront" "$G/ogden"; then
    luser="$G/ogden/src/luser01.f"
    if grep -Fq 'SAVE TEMPCHK, FPSCHK' "$luser" &&
       ! grep -Fq 'FPSCHK = .TRUE.' "$luser" &&
       ! grep -Fq 'TEMPCHK = .TRUE.' "$luser"; then
        ok "one-time FPS/TEMP latch"
    else
        ko "one-time FPS/TEMP latch" "SAVE/reset pattern missing"
    fi
else
    ko "one-time FPS/TEMP latch" "generation failed"
fi

# --- BULKV <= 0: native and behaviour must agree ---------------------------
for side in native behaviour; do
    b="$HERE/OrthoMissingBulk.mfront"
    [ "$side" = behaviour ] && b="$HERE/OrthoMissingBulkBehaviour.mfront"
    if ( cd "$HERE/bulk/$side" && "$R" "$b" mfront_0000.rad mfront_0001.rad . \
            > run.log 2>&1 ); then
        ok "BULKV $side run"
    else
        ko "BULKV $side run" "engine/starter failure"
        tail -4 "$HERE/bulk/$side/run.log"
    fi
done
if [ -f "$HERE/bulk/native/mfront_0001.out" ] &&
   [ -f "$HERE/bulk/behaviour/mfront_0001.out" ]; then
    a=$(cd "$HERE/bulk/native" && "$TOOL" metrics mfront_0001.out)
    b=$(cd "$HERE/bulk/behaviour" && "$TOOL" metrics mfront_0001.out)
    if [ -n "$a" ] && [ "$a" = "$b" ]; then
        ok "BULKV native == behaviour"
        echo "  $a"
    else
        ko "BULKV native == behaviour" "native='$a' behaviour='$b'"
    fi
fi

# --- FPS empty: exactly one diagnostic -------------------------------------
if ( cd "$HERE/fps" && OMP_NUM_THREADS=1 "$R" "$BEH/Ogden.mfront" mfront_0000.rad mfront_0001.rad . \
        > run.log 2>&1 ); then
    ko "FPS one-time guard" "run unexpectedly succeeded"
else
    n=$(grep -a -c 'deformation gradient (FPS)' "$HERE/fps/engine.log" || true)
    if [ "$n" -eq 1 ] && grep -aq 'ERROR TERMINATION' "$HERE/fps/engine.log"; then
        ok "FPS one-time guard"
    else
        ko "FPS one-time guard" "diagnostic count=$n"
        tail -5 "$HERE/fps/engine.log"
    fi
fi

# --- Temperature warning: exactly one --------------------------------------
if ( cd "$HERE/temp" && "$R" "$BEH/ElasticTest.mfront" small_plast_0000.rad \
        small_plast_0001.rad . > run.log 2>&1 ); then
    n=$(grep -a -c 'temperature is zero or unset' "$HERE/temp/engine.log" || true)
    if [ "$n" -eq 1 ]; then
        ok "temperature one-time warning"
    else
        ko "temperature one-time warning" "diagnostic count=$n"
    fi
else
    ko "temperature one-time warning" "run failed"
    tail -4 "$HERE/temp/run.log"
fi

# --- Tiny rdt: clean sub-stepping exhaustion -------------------------------
if ( cd "$HERE/rdt" && OMP_NUM_THREADS=1 "$R" "$HERE/RdtTiny.mfront" \
        divprobe_0000.rad divprobe_0001.rad . > run.log 2>&1 ); then
    ko "tiny rdt clean abort" "run unexpectedly succeeded"
else
    rc=$?
    n=$(grep -a -c 'persistent dt reduction request' "$HERE/rdt/engine.log" || true)
    if [ "$n" -eq 1 ] &&
       grep -aq 'ERROR TERMINATION' "$HERE/rdt/engine.log" &&
       ! grep -aq 'Segmentation' "$HERE/rdt/engine.log"; then
        ok "tiny rdt clean abort"
    else
        ko "tiny rdt clean abort" "diagnostic count=$n"
        tail -6 "$HERE/rdt/engine.log"
    fi
fi

printf '\nINTERFACE REGRESSIONS: %d passed, %d failed\n' "$PASS" "$FAIL"
[ "$FAIL" -eq 0 ]
