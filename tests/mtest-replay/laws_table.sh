OR_TEST_ROOT="${OR_TEST_ROOT:-$(git -C "$(dirname "${BASH_SOURCE[0]}")" rev-parse --show-toplevel 2>/dev/null)}"
if [ -z "$OR_TEST_ROOT" ]; then
    echo "or_test: cannot locate the repository root; run from a git checkout" >&2
    return 1 2>/dev/null || exit 1
fi
. "$OR_TEST_ROOT/tests/lib/env.sh"
# laws_table.sh — the single source of truth for the MTest replay
# validation. Sourced by check_replay.sh and replay_rates.sh.
#
# Each row: name|behaviour .mfront|behaviour class name|timeline json
#           |mtest output dat|relative tolerance
# The tolerance is the SAME number wherever the law is replayed (the
# former check_replay/replay_rates split had two sources of truth).
# The *Generic law copies strip the @Interface OpenRadioss line so the
# generic-interface replay build does not pull the solver Fortran stubs.
# PENDING: GeneralizedMaxwell — its generic build declares a law-specific
# vector of required material properties (ViscoelasticBulkModulus[i]...)
# the generic replay cannot supply; needs per-law property injection.
replay_rows() {
  cat <<'TABLE'
crystal|MericCailletaudSingleCrystal.mfront|MericCailletaudFiniteStrainSingleCrystalViscoPlasticity|radioss_timeline_hp.json|mtest_out_hp.dat|1e-8
olh|OrthotropicLinearHardeningOpenRadioss.mfront|OrthotropicLinearHardeningPlasticity|olh_timeline.json|olh_mtest.dat|1e-8
bcc|MericCailletaudBCCSingleCrystal.mfront|MericCailletaudBCCFiniteStrainSingleCrystalViscoPlasticity|bcc_timeline.json|bcc_mtest.dat|1e-7
damage|IsotropicDamageHookeORGeneric.mfront|IsotropicDamageHookeOR|damage_timeline.json|damage_mtest.dat|1e-8
hcp|MericCailletaudHCPSingleCrystal.mfront|MericCailletaudHCPFiniteStrainSingleCrystalViscoPlasticity|hcp_timeline.json|hcp_mtest.dat|1e-8
huang|HuangSingleCrystal.mfront|HuangFiniteStrainSingleCrystalViscoPlasticity|huang_timeline.json|huang_mtest.dat|1e-2
TABLE
}

# behaviour .mfront for one row name
row_beh() {  # name
  replay_rows | awk -F'|' -v n="$1" '$1 == n { print $2 }'
}

row_class() {  # name
  replay_rows | awk -F'|' -v n="$1" '$1 == n { print $3 }'
}

row_tol() {  # name
  replay_rows | awk -F'|' -v n="$1" '$1 == n { print $6 }'
}

