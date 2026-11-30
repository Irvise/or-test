#!/bin/bash
# Generation-time contract tests for the OpenRadioss interface.
#
# These tests do not need a solver or the user-library SDK: they only
# invoke mfront and check the interface's validation and file ownership
# rules.  They are deliberately fast and cover the negative paths that
# the physics decks cannot reach.
OR_TEST_ROOT="${OR_TEST_ROOT:-$(git -C "$(dirname "${BASH_SOURCE[0]}")" rev-parse --show-toplevel 2>/dev/null)}"
if [ -z "$OR_TEST_ROOT" ]; then
    echo "or_test: cannot locate the repository root; run from a git checkout" >&2
    return 1 2>/dev/null || exit 1
fi
. "$OR_TEST_ROOT/tests/lib/env.sh"
set -u
or_require_mfront || exit 1

BASE="$OR_TEST_ROOT/behaviours/SoundSpBase.mfront"
W="$(mktemp -d "${TMPDIR:-/tmp}/or_contract_XXXXXX")"
trap 'rm -rf "$W"' EXIT
PASS=0
FAIL=0

new_case() {  # name
    mkdir -p "$W/$1"
    cp "$BASE" "$W/$1/case.mfront"
}

patch() {  # file, python expression body (read from stdin)
    local file="$1"
    shift
    "$PYTHON" - "$file" "$@" <<'PY'
import sys
from pathlib import Path
p = Path(sys.argv[1])
t = p.read_text()
# The extra arguments are simple sed-like replacements:
#   old1 new1 old2 new2 ...
for i in range(2, len(sys.argv), 2):
    old = sys.argv[i]
    new = sys.argv[i + 1]
    if old not in t:
        raise SystemExit(f"pattern not found in {p}: {old!r}")
    t = t.replace(old, new)
p.write_text(t)
PY
}

append_keyword() {  # dir, text
    local file="$W/$1/case.mfront"
    printf '\n%s\n' "$2" >> "$file"
}

ok() {  # name
    printf '%-24s PASS\n' "$1"
    PASS=$((PASS + 1))
}

fail() {  # name, reason
    printf '%-24s FAIL (%s)\n' "$1" "$2"
    FAIL=$((FAIL + 1))
}

run_ok() {  # name, expected-file (optional)
    local name="$1"
    local expected="${2:-}"
    if ( cd "$W/$name" && "$MFRONT_BIN" --interface=OpenRadioss case.mfront \
            > gen.log 2>&1 ); then
        if [ -z "$expected" ] || [ -e "$W/$name/$expected" ]; then
            ok "$name"
            return 0
        fi
        fail "$name" "missing $expected"
        return 1
    fi
    fail "$name" "unexpected generation failure"
    tail -4 "$W/$name/gen.log"
    return 1
}

run_fail() {  # name, expected diagnostic substring
    local name="$1"
    local pattern="$2"
    if ( cd "$W/$name" && "$MFRONT_BIN" --interface=OpenRadioss case.mfront \
            > gen.log 2>&1 ); then
        fail "$name" "generation unexpectedly succeeded"
        return 1
    fi
    if grep -Fq "$pattern" "$W/$name/gen.log"; then
        ok "$name"
        return 0
    fi
    fail "$name" "diagnostic missing: $pattern"
    tail -6 "$W/$name/gen.log"
    return 1
}

# 1. Valid baseline.
new_case valid
run_ok valid src/luser01.f

# 2. A second external state variable is rejected.
new_case extra-esv
patch "$W/extra-esv/case.mfront" \
    '@ModellingHypothesis Tridimensional;' \
    $'@ModellingHypothesis Tridimensional;\n@ExternalStateVariable real q;'
run_fail extra-esv "external state variables other than the temperature"

# 3. The interface only supports the tridimensional hypothesis.
new_case axisym
patch "$W/axisym/case.mfront" \
    '@ModellingHypothesis Tridimensional;' \
    '@ModellingHypothesis Axisymmetrical;'
run_fail axisym "Tridimensional' hypothesis is required"

# 4. No elastic property from which STIFINT/SOUNDSP can be derived.
mkdir -p "$W/noelastic"
cat > "$W/noelastic/case.mfront" <<'EOF'
@DSL Default;
@Behaviour NoElastic;
@Interface OpenRadioss;
@ModellingHypothesis Tridimensional;
@Integrator{
  sig = StressStensor(0.);
}
EOF
run_fail noelastic "No way to compute the longitudinal elastic stiffness"

# 5. Invalid volumetric-correction policy.
new_case bad-vmod
append_keyword bad-vmod \
    '@OpenRadiossVolumetricCorrection[OpenRadioss] nonsense;'
run_fail bad-vmod "invalid volumetric correction policy"

# 6. Invalid frame policy.
new_case bad-frame
append_keyword bad-frame \
    '@OpenRadiossFramePolicy[OpenRadioss] nonsense;'
run_fail bad-frame "invalid frame policy"

# 6b. Invalid stiffness policy and valid strict policy.
new_case bad-stiffness
append_keyword bad-stiffness \
    '@OpenRadiossStiffnessPolicy[OpenRadioss] nonsense;'
run_fail bad-stiffness "invalid stiffness policy"

new_case strict-stiffness
append_keyword strict-stiffness \
    '@OpenRadiossStiffnessPolicy[OpenRadioss] strict;'
run_ok strict-stiffness src/luser01.f

# 7/8. Material number range.
new_case bad-material-0
append_keyword bad-material-0 \
    '@OpenRadiossMaterialNumber[OpenRadioss] 0;'
run_fail bad-material-0 "invalid material number"

new_case bad-material-100
append_keyword bad-material-100 \
    '@OpenRadiossMaterialNumber[OpenRadioss] 100;'
run_fail bad-material-100 "could not read the material number"

new_case bad-material-fraction
append_keyword bad-material-fraction \
    '@OpenRadiossMaterialNumber[OpenRadioss] 2.5;'
run_fail bad-material-fraction "could not read the material number"

# 9/10. Two-digit material number.
new_case material-99
append_keyword material-99 \
    '@OpenRadiossMaterialNumber[OpenRadioss] 99;'
run_ok material-99 src/luser99.f

# 11. A keyword restricted to another interface must not affect this one.
new_case other-interface
append_keyword other-interface \
    '@OpenRadiossMaterialNumber[generic] 3;'
run_ok other-interface src/luser01.f
if [ -e "$W/other-interface/src/luser03.f" ]; then
    fail other-interface "restricted keyword was applied"
else
    ok other-interface-restriction
fi

# 12/13. Two behaviours cannot own the same material number; regenerating
# the same behaviour in place must still work.
mkdir -p "$W/duplicate"
cp "$BASE" "$W/duplicate/A.mfront"
cp "$BASE" "$W/duplicate/B.mfront"
patch "$W/duplicate/A.mfront" \
    '@Behaviour SoundSpBase;' $'@Behaviour A;\n@OpenRadiossMaterialNumber[OpenRadioss] 1;'
patch "$W/duplicate/B.mfront" \
    '@Behaviour SoundSpBase;' $'@Behaviour B;\n@OpenRadiossMaterialNumber[OpenRadioss] 1;'
if ( cd "$W/duplicate" && "$MFRONT_BIN" --interface=OpenRadioss A.mfront \
        > A.log 2>&1 ); then
    ok duplicate-first
else
    fail duplicate-first "first generation failed"
    tail -4 "$W/duplicate/A.log"
fi
if ( cd "$W/duplicate" && "$MFRONT_BIN" --interface=OpenRadioss B.mfront \
        > B.log 2>&1 ); then
    fail duplicate-second "second generation unexpectedly succeeded"
else
    if grep -Fq "has already been generated in this directory for another behaviour" \
            "$W/duplicate/B.log"; then
        ok duplicate-second
    else
        fail duplicate-second "ownership diagnostic missing"
        tail -5 "$W/duplicate/B.log"
    fi
fi
if ( cd "$W/duplicate" && "$MFRONT_BIN" --interface=OpenRadioss A.mfront \
        > A2.log 2>&1 ); then
    ok regeneration
else
    fail regeneration "same-behaviour regeneration failed"
    tail -4 "$W/duplicate/A2.log"
fi

# 14. Missing semicolon.
new_case missing-semicolon
append_keyword missing-semicolon \
    '@OpenRadiossMaterialNumber[OpenRadioss] 2'
run_fail missing-semicolon "unexpected end of file"

printf '\nINTERFACE CONTRACT: %d passed, %d failed\n' "$PASS" "$FAIL"
[ "$FAIL" -eq 0 ]
