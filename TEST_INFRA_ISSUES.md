# Test-infrastructure issues (2026-09 full review)

Findings of the 2026-09-24 infrastructure review, recorded so they can be
fixed incrementally. Verified against the code (file:line references are
as of commit `6557788`). Order inside each section is by severity.

## 1. Never-fail / vacuous gates (highest value to fix)

Three suites cannot fail, so their PASS is meaningless:

- `tests/single-element/restart/run_restart.sh:71-73` — the verdict of
  the `pair`/`boundary` analysis tool is swallowed: the pipeline
  `timeout 120 $TOOL pair ... | sed "s/^/${ROOT} /"` makes `$?` report
  **sed's** status (always 0), and the `boundary` verdict (line 69) is
  discarded entirely. The restart gate has never been able to fail.
- `tests/single-element/rates/run.sh:18-20` — the `pair` verdict goes
  through a pipe and the last command is `rm -rf`, so the script's exit
  code is always `rm`'s (0). `mfrontrun.py pair` also always returns 0
  (CHECK flag is informational only).
- `tests/single-element/cyclic/run_cmp.sh:14-15` — same pattern as rates.
- `tests/crystal/flow-study/flow_study.py:149` — unconditionally
  `return 0`; `run_all.sh:153-157` records it as a PASS/FAIL gate, so
  that entry is always green.
- `tests/run_metric.sh:125-126` (extreme branch) — the mfront-vs-native
  mdiff is computed and printed but never enforced in-branch (the final
  echo exits 0); the baseline is the only mdiff guard.
- Same pipe/`rm` trap exists unwired in `extreme/cmp_pair.sh` and
  `ortho/run_cmp.sh` (informational scripts).

Fix sketch: make the analysis tools exit non-zero past tolerance, run
them without a verdict-swallowing pipe (`set -o pipefail`), and drop the
trailing `rm -rf` as exit-status carrier.

## 2. run_all.sh integrity

- `run_all.sh:37-74` — diagnostic-loss bug: the pattern
  ```
  out=$(... )
  record NAME $?
  [ $? -ne 0 ] && echo "$out" | tail -3
  ```
  tests **record's** own exit status (printf → always 0), so the failure
  evidence (`tail -3`) is never printed. Affected gates: mtest-replay,
  rates, cyclic, restart, threads, crystal-schmid, crystal-threads,
  crystal-restart. The later gates (crystal-relax onward) correctly use
  `rc=$?`. Fix: capture `rc=$?` right after the command, pass it to
  `record`, test `$rc`.
- `run_all.sh` never invokes `check_baseline.sh`, so the 9 metric-only
  cases (kin, law44-shear, law2-jc, maxwell, crystal, ortho-law,
  defstr-mfront, ogden-fs, multi-material) have no in-suite protection —
  their only guard is a check nobody runs in the suite.
- Header comment (line 6) says FULL "adds dogbone/tet4"; FULL actually
  adds 11 gates (rates-replay, dogbone-fcc/hexa, polycrystal,
  mtest-orient, flow-study, dogbone-tet4, huang-erosion, damage36,
  erosion-block, implicit-vs-rk).
- Serial only; no global timeout; a broken environment pays the full
  ~1-2 h before the single summary exit.
- Race hazard for any future parallelization: `run_test.sh:50-84`
  rebuilds `libraduser_linux64.so` in the CURRENT directory and many
  runners invoke it with workdir `.` inside the shared case dir.

## 3. Baseline gaps / out-of-sync

- `temperature` is in the run_metric CASES table and the fast loop but
  has NO line in `tests/baseline/results.txt` and is absent from the
  `check_baseline.sh --update` list — violates the README's own
  baseline procedure.
- `dispatch` IS in the `--update` list but has no line in results.txt:
  the committed baseline (33 lines) is out of sync with its own
  regenerator (would produce 34). Regenerate or prune the list.
- `maxwell energy=0.0` — the energy metric is vacuous for this case
  (stress is still protected).
- `extreme-s60ts mdiff=2.18e+00`, `extreme-s200ts mdiff=2.34e+00` —
  218%/234% mfront-vs-native energy gaps (the two "energies" are not
  comparable); documented, but the header comment says "10% relative"
  while `TOL_MDIFF=10.0` is absolute percentage points (unit mismatch).
- `check_baseline.sh` abort-ok branch compares a `status` key that
  never exists (works only via the OR clause) — brittle.

## 4. Hardcoded absolute paths (blocking for CI)

90 occurrences in 55 files. Three classes:

(a) Repo-absolute `R=/home/fernando/Build/or_test/...` with NO override
    (~20 wired suites break on any other checkout):
    `single-element/rates/run.sh`, `cyclic/run_cmp.sh`,
    `threads/run_threads.sh`, `temperature/run.sh`,
    `extreme/cmp_pair.sh`, `ortho/run_cmp.sh`,
    `crystal-robust/run_threads.sh`, `crystal-schmid/run_all_schmid.sh`,
    `divergence-probe/run.sh`, `implicit-vs-rk/run.sh`,
    `bench/bench.sh`, `crystal/dogbone-fcc/run.sh`,
    `crystal/dogbone-hexa/run.sh`, `crystal/huang-erosion/run.sh`,
    `crystal/objective-study/run.sh`,
    `single-element/crystal-rates/run.sh`,
    `crystal/flow-study/flow_study.py`, `crystal/mtest-orient/mtest_orient.py`,
    plus the legacy root-level `plasticity/*`, `rubber/*` runners
    (outside path_audit's walk).

(b) Install paths as env-var fallbacks (`OPENRADIOSS_PATH`,
    `MFRONT_BIN`, `RAD_USERLIB_SDK_PATH`) — semi-portable, acceptable
    pattern: `run_test.sh`, `run_metric.sh`, `mtest-replay/*`,
    `crystal-restart`, `polycrystal`, `damage36`, `multi-material/lib`.

(c) Fully hardcoded tool paths, no override: the `anim_to_vtk_linux64_gf`
    literal in 8 gate scripts (`damage36/check.py`,
    `damage/engine_check.py`, `damage/cyclic_check.py`,
    `glossary-wiring/glossary_check.py`, `propcount/propcount_check.py`,
    `erosion-block/erosion_gate.py`, `ortho/frame-study/analysis.py`,
    `crystal-rates/run.sh`, `objective-study/run.sh`) — these bypass the
    correct `ANIM_TO_VTK`/`OPENRADIOSS_PATH` resolution that
    `tools/mfrontrun.py:37-40` already implements. Also
    `restart/run_restart.sh:15` hardcodes MFRONT without `${MFRONT_BIN:-}`,
    and `crystal-relax/run.sh:32`, `damage/run.sh:22`, `mtest/run.sh:8,16`
    call bare `mfront` from $PATH instead of `$MFRONT_BIN`.

Fix sketch: derive repo paths from `$HERE`; keep only the env-overridable
install-path fallbacks; route `anim_to_vtk` through the mfrontrun
resolution chain. Extend `path_audit.py` with a hardcoded-`/home/`
detector (it currently only detects stale relative depth and only walks
`tests/`) so this class cannot return.

## 5. mtest-replay machinery fragilities

- Two sources of truth for the crystal-law tolerance: `check_replay.sh`
  checks it at 1e-8, `replay_rates.sh:19` at 1e-6. Need one shared
  law -> (behaviour-name, timeline, dat, tolerance) table.
- `replay_rates.sh` temp dirs (`mktemp -d`) are removed only on the
  success path; both failure `continue`s leak them. Add a `trap`.
- `replay_rates.sh` reuses `$HERE/wk_crystal` if present — stale-library
  hazard if built from a different source state.
- `capture.sh` creates/removes `capwk/` in its CWD — invoking it from a
  tracked case dir litters that dir (this bit us: `capwk/` leftovers in
  crystal-rates, and a nested `capwk/capwk/` in crystal-relax).
- `parse_debug.py` scrapes `MFRONTDBG` tokens positionally from
  interleaved stderr; any wrapper format change or unflushed-buffer abort
  silently truncates the timeline (fewer rows, no error).
- `run_metric.sh:121-122` extreme-branch energy regex is the same
  unanchored-regex class that made the crystal-rates MAS.ERR check
  vacuous; empty grep results would silently PASS.
- `compare.py:20` — the `off = 10 if 'F1' in TL[0] else 7` branch is dead
  (parse_debug always writes `F1`); correctness rests entirely on the
  header-text rescan. `compare.py:39` crashes (traceback, not a clean
  verdict) on an empty/all-sub timeline.

## 6. Repo / doc hygiene

- Empty `tests/maxwell/`; stale `single-element/erosion/`; orphan
  `tests/rubber-seal/` (decks + law, no runner).
- Legacy root-level `plasticity/|rubber/|kin/|lib/|src/|include/` tree
  from the pre-restructure layout, with its own hardcoded-path runners
  invisible to path_audit.
- 13 gitignore files of one-off entries (`wk0/`, `p1/`, `nt1.anim`, ...)
  — consolidate into broad `wk*/`, `capwk/`, `*_wk*/` patterns.
- Intentionally committed reference data is fine but unlabeled:
  `mtest-replay/*_timeline.json`, `*_mtest.dat`, `crystal-relax/
  relax_timeline.json`, `tests/mtest/*.res`, `damage36/twtest.res` —
  the `.res` MTest outputs can silently go stale (no checker).
- Untracked scratch on disk at repo root (`wk_*` dirs, stray .out/.log
  from a repo-root run_test.sh invocation).

## 7. README gaps

Dirs wired into the suite but missing from the layout listing:
`single-element/temperature/`, `propcount/`, `soundsp/`,
`glossary-wiring/`, `divergence-probe/`, `multi-material/` +
`multi-material/dispatch/`, `single-element/ortho/` (its `run_cmp.sh`
and `frame-study/` are unlisted; `sigo-study/` is mislisted at
single-element level), `mtest-replay/` (the whole machinery),
`crystal/dogbone-hexa/`, `crystal/huang-erosion/`,
`crystal/objective-study/` (mislisted under single-element).
Duplicated entries: `crystal/dogbone-fcc` and `crystal/polycrystal`
appear twice in the crystal block. Header says "fast subset ~15 min"
(actual ~15-20) and the FULL description is wrong (see section 2).

## Recommended order of attack

1. Section 1 (never-fail gates) — ~10 lines each, converts three
   always-green suites into real gates.
2. Section 2 (run_all integrity + baseline wiring).
3. Section 4 (hardcoded-path purge + path_audit detector) — the
   enabler for everything CI-shaped.
4. Section 5 (mtest-replay hardening).
5. Sections 3, 6, 7 (baseline sync, hygiene, README).
