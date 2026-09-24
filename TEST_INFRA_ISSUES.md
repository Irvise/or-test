# Test-infrastructure issues — 2026-09 review and resolution log

The 2026-09-24 full review recorded the findings below; all sections
have since been carried out (commits referenced inline). This file now
tracks the RESIDUAL open items only — the historical detail is in git
history (the original review text is preserved in the commit that
introduced this file, 3b5dd8c).

## Resolved (summary, with the fixing commits)

1. Never-fail gates — `f35fbdb` (rates/cyclic/restart gated via
   mfrontrun --tol + pipefail), `15316ea` (flow-study completion gate,
   extreme-branch extraction hardening), `b70a7ae` (the A0?? frame-glob
   truncation class fixed in 8 gates + a static detector: gates were
   reading frame 99 of 101 for >=100-frame runs).
2. run_all integrity — `540461e` (the record/$? diagnostic-loss bug,
   inline baseline drift checking via baseline_diff.py, honest FULL
   header).
3. Baseline gaps — `b9c5a81` (temperature line added, dispatch pruned
   from --update: gated in-branch, checker fixes).
4. Hardcoded paths — `2b7e427` (47 files: self-contained SUITE blocks,
   env-overridable MFRONT_BIN/OPENRADIOSS_PATH/ANIM_TO_VTK, python
   env-resolution incl. heredocs) + path_audit detectors for
   hardcoded-/home/ paths, SUITE-depth errors and unanchored frame
   globs (`b70a7ae`, `bd49071`). The install-path defaults are the only
   accepted /home literals.
5. mtest-replay — `bfc268e` (laws_table.sh single source of truth,
   dual-shape replay.py, mktemp workspaces + trap cleanup, compare.py
   dead branch + clean FAIL verdicts), `7eb850c` (damage law at
   machine precision; per-law property injection needed for maxwell).
6. Hygiene — `1674483`/`43220b9` (legacy plasticity/rubber/kin tree,
   empty maxwell, stale erosion, gitignore consolidation), `b57bfbb`
   (capwk snapshots).
7. README — `1fab208` (vtk/ParaView workflow, missing dir rows,
   de-duplication, honest timing/FULL description).

## Open items

- **Root-cause mechanism** of the free-top crystal instability: proven
  configurational (not dt-limited, not rate-limited), but WHY partial
  constraint suffices at slow rates (the relax decks) is unresolved —
  documented in tests/README.md.
- **Replay coverage pending**: GeneralizedMaxwell (needs per-law
  material-property injection into the generic replay), Ogden and
  Law36Twin (their captures need investigation: ogden parsed a single
  usable segment, the law36 dogbone capture errored mid-run).
- **rubber-seal**: wired with a completion + mass-scaling health gate
  only (`bd49071`) — no analytic reference for the seal response yet.
- **CI**: `.github/workflows/suite.yml` is aspirational — the repo has
  no remote yet; the workflow documents the exact environment.
- **PR_HANDOFF.md in-tree**: a session/PR-process artifact committed in
  the TFEL repo — decide whether it ships in the PR or moves to the
  PR description.
- **Parallelizing run_all.sh**: declined for now by decision (2026-09);
  the race-prone shared-workdir pattern (run_test.sh builds
  libraduser in the invoking directory) is documented and would need
  per-case isolation first.
