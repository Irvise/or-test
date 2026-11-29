# shellcheck shell=bash
# Shared environment for the MFront/OpenRadioss interface suite.
#
# Source this file from any suite script.  Every value below is
# overridable from the caller's environment; when a value is not set,
# the helper probes the usual sibling build trees.  It never changes the
# working directory and never fails when sourced, so it is safe to use
# from small standalone helpers as well as from the top-level runners.
#
# Typical use:
#
#   OR_TEST_ROOT="${OR_TEST_ROOT:-$(git -C "$(dirname "${BASH_SOURCE[0]}")" rev-parse --show-toplevel)}"
#   . "$OR_TEST_ROOT/tests/lib/env.sh"
#
# The main entry points call the or_require_* helpers to turn a missing
# tool into an actionable message instead of a confusing failure deep in
# a generated Makefile.

if [ -n "${OR_TEST_ENV_LOADED:-}" ]; then
    return 0
fi
OR_TEST_ENV_LOADED=1

# Repository root (the directory containing tests/ and behaviours/).
OR_TEST_ROOT="${OR_TEST_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)}"
export OR_TEST_ROOT
# Historical Python gates used SUITE_ROOT; keep it as an alias.
: "${SUITE_ROOT:=$OR_TEST_ROOT}"
export SUITE_ROOT

# ---------------------------------------------------------------------------
# small helpers
# ---------------------------------------------------------------------------

or_first_exec() {
    local candidate
    for candidate in "$@"; do
        [ -n "$candidate" ] || continue
        [ -x "$candidate" ] || continue
        printf '%s\n' "$candidate"
        return 0
    done
    return 1
}

or_first_dir() {
    local candidate
    for candidate in "$@"; do
        [ -n "$candidate" ] || continue
        [ -d "$candidate" ] || continue
        printf '%s\n' "$candidate"
        return 0
    done
    return 1
}

# A Radioss tree is identified by its built starter and engine, not just
# by the directory name (the OpenCourant workspace contains the actual
# solver tree as a subdirectory).
or_first_solver() {
    local candidate
    for candidate in "$@"; do
        [ -n "$candidate" ] || continue
        [ -x "$candidate/exec/starter_linux64_gf" ] &&
            [ -x "$candidate/exec/engine_linux64_gf" ] || continue
        printf '%s\n' "$candidate"
        return 0
    done
    return 1
}

or_error() {
    printf 'or_test: %s\n' "$*" >&2
}

or_require_file() {
    local path=$1
    local what=${2:-file}
    if [ ! -e "$path" ]; then
        or_error "$what not found: $path"
        or_error "set the corresponding environment variable (see tests/README.md)"
        return 1
    fi
}

or_require_exec() {
    local path=$1
    local what=${2:-executable}
    if [ -z "$path" ] || [ ! -x "$path" ]; then
        or_error "$what not found or not executable: ${path:-<unset>}"
        or_error "set the corresponding environment variable (see tests/README.md)"
        return 1
    fi
}

or_require_mfront() {
    or_require_exec "${MFRONT_BIN:-}" "MFront binary (MFRONT_BIN)"
}

or_require_mtest() {
    or_require_exec "${MTEST_BIN:-}" "MTest binary (MTEST_BIN)"
}

or_require_solver() {
    if [ -z "${OPENRADIOSS_PATH:-}" ]; then
        or_error "OPENRADIOSS_PATH is not set and no sibling OpenRadioss/OpenCourant tree was found"
        return 1
    fi
    or_require_exec "$OPENRADIOSS_PATH/exec/starter_linux64_gf" "Radioss starter" &&
        or_require_exec "$OPENRADIOSS_PATH/exec/engine_linux64_gf" "Radioss engine"
}

or_require_sdk() {
    if [ -z "${RAD_USERLIB_SDK_PATH:-}" ] || [ ! -d "$RAD_USERLIB_SDK_PATH/$RAD_USERLIB_ARCH" ]; then
        or_error "user-library SDK not found: ${RAD_USERLIB_SDK_PATH:-<unset>}/$RAD_USERLIB_ARCH"
        or_error "set RAD_USERLIB_SDK_PATH (the directory containing linux64_gfortran)"
        return 1
    fi
    or_require_file "$RAD_USERLIB_SDK_PATH/$RAD_USERLIB_ARCH/build_userlib.bash" "SDK build_userlib.bash"
}

or_require_anim_to_vtk() {
    or_require_exec "${ANIM_TO_VTK:-}" "anim_to_vtk (ANIM_TO_VTK)"
}

# True when the optional Python MTest bindings can be imported.  The
# MTest replay gates are skipped (with a message) when they are absent;
# the Radioss solver gates do not depend on them.
or_have_mtest_module() {
    "${PYTHON:-python3}" -c 'import mtest; mtest.MTest' >/dev/null 2>&1
}

# Link flags for a generated OpenRadioss behaviour library.
or_tfel_link_flags() {
    local library_path
    if ! command -v tfel-config >/dev/null 2>&1; then
        or_error "tfel-config is not in PATH; point PATH at the TFEL installation"
        return 1
    fi
    library_path=$(tfel-config --library-path 2>/dev/null) || {
        or_error "tfel-config --library-path failed"
        return 1
    }
    printf '%s\n' "-L$library_path -lMFrontProfiling -lTFELMaterial -lTFELMath -lTFELUtilities -lTFELException -lTFELNUMODIS"
}

# Prepend existing directories to LD_LIBRARY_PATH without duplicates.
or_prepend_ld_library_path() {
    local dir
    for dir in "$@"; do
        [ -n "$dir" ] && [ -d "$dir" ] || continue
        case ":${LD_LIBRARY_PATH:-}:" in
            *":$dir:"*) ;;
            *) LD_LIBRARY_PATH="$dir${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" ;;
        esac
    done
    export LD_LIBRARY_PATH
}

# ---------------------------------------------------------------------------
# compile-time tools
# ---------------------------------------------------------------------------

# MFront: sibling TFEL build trees first, then PATH.
if [ -z "${MFRONT_BIN:-}" ]; then
    MFRONT_BIN=$(or_first_exec \
        "$OR_TEST_ROOT/tfel-build/mfront/src/mfront" \
        "$OR_TEST_ROOT/tfel-install/bin/mfront" \
        "$OR_TEST_ROOT/../OpenCourant/tfel-build/mfront/src/mfront" \
        "$OR_TEST_ROOT/../OpenCourant/tfel-install/bin/mfront" \
        "$OR_TEST_ROOT/../OpenRadioss/tfel-build/mfront/src/mfront" \
        "$OR_TEST_ROOT/../tfel-build/mfront/src/mfront" \
        "$OR_TEST_ROOT/../tfel/build/mfront/src/mfront" \
        "$OR_TEST_ROOT/../tfel-install/bin/mfront" || true)
    if [ -z "$MFRONT_BIN" ]; then
        MFRONT_BIN=$(command -v mfront 2>/dev/null || true)
    fi
fi
export MFRONT_BIN

# MTest: same sibling-build probing as MFront.
if [ -z "${MTEST_BIN:-}" ]; then
    MTEST_BIN=$(or_first_exec \
        "$OR_TEST_ROOT/tfel-build/mtest/src/mtest" \
        "$OR_TEST_ROOT/tfel-install/bin/mtest" \
        "$OR_TEST_ROOT/../OpenCourant/tfel-build/mtest/src/mtest" \
        "$OR_TEST_ROOT/../OpenCourant/tfel-install/bin/mtest" \
        "$OR_TEST_ROOT/../OpenRadioss/tfel-build/mtest/src/mtest" \
        "$OR_TEST_ROOT/../tfel-build/mtest/src/mtest" \
        "$OR_TEST_ROOT/../tfel-install/bin/mtest" || true)
    if [ -z "$MTEST_BIN" ]; then
        MTEST_BIN=$(command -v mtest 2>/dev/null || true)
    fi
fi
export MTEST_BIN

# Radioss: OpenCourant (the active continuation) or OpenRadioss, as a
# sibling.  An explicit OPENRADIOSS_PATH always wins.
if [ -z "${OPENRADIOSS_PATH:-}" ]; then
    OPENRADIOSS_PATH=$(or_first_solver \
        "$OR_TEST_ROOT/OpenCourant/OpenCourant" \
        "$OR_TEST_ROOT/OpenCourant" \
        "$OR_TEST_ROOT/OpenRadioss" \
        "$OR_TEST_ROOT/opencourant" \
        "$OR_TEST_ROOT/../OpenCourant/OpenCourant" \
        "$OR_TEST_ROOT/../OpenCourant" \
        "$OR_TEST_ROOT/../OpenRadioss" \
        "$OR_TEST_ROOT/../opencourant" || true)
fi
export OPENRADIOSS_PATH

# Put the likely TFEL installations on PATH so tfel-config resolves
# without a manual export.  Existing PATH entries keep precedence.
for _or_tfel_bin in \
    "$OR_TEST_ROOT/tfel-install/bin" \
    "$OR_TEST_ROOT/../OpenCourant/tfel-install/bin" \
    "$OR_TEST_ROOT/../tfel-install/bin"; do
    [ -d "$_or_tfel_bin" ] || continue
    case ":${PATH:-}:" in
        *":$_or_tfel_bin:"*) ;;
        *) PATH="$_or_tfel_bin${PATH:+:$PATH}" ;;
    esac
done
unset _or_tfel_bin
export PATH

# Tools checkout: inside OpenRadioss, or a sibling in the OpenCourant
# layout.  RAD_TOOLS_PATH is the directory holding userlib_sdk/ and
# exec/anim_to_vtk_linux64_gf.
if [ -z "${RAD_TOOLS_PATH:-}" ]; then
    RAD_TOOLS_PATH=$(or_first_dir \
        "${OPENRADIOSS_PATH:+$OPENRADIOSS_PATH/Tools}" \
        "${OPENRADIOSS_PATH:+$OPENRADIOSS_PATH/../Tools}" \
        "$OR_TEST_ROOT/Tools" \
        "$OR_TEST_ROOT/../Tools" || true)
fi
export RAD_TOOLS_PATH

if [ -z "${RAD_USERLIB_SDK_PATH:-}" ] && [ -n "${RAD_TOOLS_PATH:-}" ]; then
    RAD_USERLIB_SDK_PATH="$RAD_TOOLS_PATH/userlib_sdk/userlib_sdk"
fi
export RAD_USERLIB_SDK_PATH

: "${RAD_USERLIB_ARCH:=linux64_gfortran}"
export RAD_USERLIB_ARCH

if [ -z "${ANIM_TO_VTK:-}" ]; then
    ANIM_TO_VTK=$(or_first_exec \
        "${RAD_TOOLS_PATH:+$RAD_TOOLS_PATH/exec/anim_to_vtk_linux64_gf}" \
        "${OPENRADIOSS_PATH:+$OPENRADIOSS_PATH/Tools/exec/anim_to_vtk_linux64_gf}" \
        "${OPENRADIOSS_PATH:+$OPENRADIOSS_PATH/exec/anim_to_vtk_linux64_gf}" || true)
fi
export ANIM_TO_VTK

: "${RAD_CFG_PATH:=${OPENRADIOSS_PATH:+$OPENRADIOSS_PATH/hm_cfg_files}}"
export RAD_CFG_PATH
: "${RAD_H3D_PATH:=${OPENRADIOSS_PATH:+$OPENRADIOSS_PATH/extlib/h3d/lib/linux64}}"
export RAD_H3D_PATH

# ---------------------------------------------------------------------------
# runtime environment
# ---------------------------------------------------------------------------

: "${FC:=gfortran}"
export FC
: "${CXX:=g++}"
export CXX
: "${OMP_NUM_THREADS:=8}"
export OMP_NUM_THREADS
: "${OMP_STACKSIZE:=400m}"
export OMP_STACKSIZE

if [ -z "${PYTHON:-}" ]; then
    PYTHON=$(command -v python3 2>/dev/null || command -v python 2>/dev/null || true)
fi
export PYTHON

# Make the Python helpers importable from the gates without every
# script having to splice sys.path.
case ":${PYTHONPATH:-}:" in
    *":$OR_TEST_ROOT/tests/tools:"*) ;;
    *) PYTHONPATH="$OR_TEST_ROOT/tests/tools${PYTHONPATH:+:$PYTHONPATH}" ;;
esac
export PYTHONPATH

or_prepend_ld_library_path \
    "${RAD_H3D_PATH:-}" \
    "${OPENRADIOSS_PATH:+$OPENRADIOSS_PATH/extlib/hm_reader/linux64}" \
    "${OPENRADIOSS_PATH:+$OPENRADIOSS_PATH/extlib/h3d/lib/linux64}" \
    "$OR_TEST_ROOT/tfel-install/lib" \
    "$OR_TEST_ROOT/../OpenCourant/tfel-install/lib" \
    "$OR_TEST_ROOT/../tfel-install/lib"
