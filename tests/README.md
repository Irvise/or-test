# OpenRadioss / MFront Interface — Test Suite

This directory contains the validation suite for the MFront → OpenRadioss
user material law interface (`mfront/src/OpenRadiossInterface.cxx` in the
TFEL tree, branch `734-openradioss-finite-strain`). It compares MFront
user laws against native Radioss laws on identical decks, checks failure
modes, measures performance, and guards against regressions with a
golden baseline.

**Start here if you are new**: read [AGENTS.md](AGENTS.md) for the
interface internals and findings, then this README for how to run and
extend the tests.

## Requirements

- MFront built with the OpenRadioss interface
- OpenRadioss or OpenCourant starter/engine + `userlib_sdk`
- `gmsh` (only for regenerating meshes), `anim_to_vtk` (shipped with the solver)
- python3 (the shared analysis tool)

All runners source `tests/lib/env.sh`, which resolves the common layout
and exports every setting. Nothing is hardcoded to a user's home
directory: set the variables below to override the probing.

| Variable | Default source |
|---|---|
| `MFRONT_BIN` | sibling `OpenCourant/tfel-build`, `tfel-build`, or `tfel-install`; then `PATH` |
| `MTEST_BIN` | same sibling builds; then `PATH` |
| `OPENRADIOSS_PATH` | sibling `OpenCourant/OpenCourant`, `OpenRadioss`, or `OpenCourant` |
| `RAD_TOOLS_PATH` | `$OPENRADIOSS_PATH/Tools` or a sibling `Tools` checkout |
| `RAD_USERLIB_SDK_PATH` | `$RAD_TOOLS_PATH/userlib_sdk/userlib_sdk` |
| `RAD_USERLIB_ARCH` | `linux64_gfortran` |
| `ANIM_TO_VTK` | `$RAD_TOOLS_PATH/exec/anim_to_vtk_linux64_gf` |
| `FC` / `CXX` | `gfortran` / `g++` |
| `PYTHON` | `python3` from `PATH` |
| `OMP_NUM_THREADS` | `8` (the threads test pins its own values) |

`tests/lib/env.sh` also puts the detected TFEL `bin/` and `lib/` on
`PATH`/`LD_LIBRARY_PATH` and prepends the solver runtime libraries. This
is enough for the normal sibling layout; the table above is the complete
override surface.

The MTest replay gates (`mtest-replay/`, the optional cross-check in
`crystal-relax`, `crystal/mtest-orient`, ...) additionally need the
Python `mtest` module. Build TFEL with `-Denable-python-bindings=ON`,
or put the built `bindings/python` directory on `PYTHONPATH`. When the
module is absent, `run_all.sh` reports `mtest-replay` as `SKIP` and
`crystal-relax` skips only its optional MTest cross-check; the solver
physics gates still run.

## Directory layout

```
run_test.sh (repo root)   the 4-phase runner:
                          behaviour -> user library -> starter -> engine
run_all.sh                pass/fail summary over the fast subset (~15-20 min);
                          FULL=1 adds the 12 slow gates (see the script header)
check_baseline.sh         golden-baseline regression check (--update to
                          regenerate; --cases a,b for targeted verify/update)
run_metric.sh             one case -> one metrics line (used by the baseline;
                          run_all diffs every line against the baseline inline
                          via baseline_diff.py)
baseline_diff.py          one metric line vs baseline/results.txt (tolerances
                          as in check_baseline.sh)
interface-contract/      generation-only negative/contract tests
                          (keywords, material numbers, hypothesis, ownership)
deck_audit.py             static deck audit: driven-group BC rule (see below)
path_audit.py             script path-reference audit (+ --selftest)
lib/env.sh                shared environment resolver (sourced by every runner)
tools/mfrontrun.py        THE shared analysis tool (see below)
tools/suite_env.py        Python-side path resolver for standalone gates
baseline/results.txt      golden values (cycles / energy / stress per case)

Additional interface-stress matrices run in the fast suite:

- `interface-contract/` — generation-only keyword/ownership/hypothesis
  validation;
- `single-element/interface-regressions/` — `BULKV`, `SIGY`, one-time
  warning/latch and tiny-`rdt` regressions;
- `single-element/energy/` — runtime `@InternalEnergy` /
  `@DissipatedEnergy` scratch-storage regression;
- `single-element/multi-material-matrix/` — small-strain, finite-strain
  and orthotropic laws in one user library;
- `single-element/finite-strain-policy/` — `native` vs `behaviour`
  volumetric correction, plus the `Ismstr=12` FPS guard;
- `single-element/restart-matrix/` — restart continuity for finite
  strain, orthotropic and damage/erosion.

ParaView visualization of any run:
  python3 tests/tools/mfrontrun.py vtk <test-dir> [<root> ...]
  converts <root>A### animation files to <root>A###.vtk NEXT TO them
  (legacy VTK, TIME/CYCLE field data). Open the file series in ParaView
  (legacy VTK reader); .vtk is gitignored, so converted files stay
  uncommitted. The crystal-rates series are pre-converted as the
  flagship example.

behaviours/               MFront behaviour files (shared across tests)
  ElasticTest.mfront                linear elasticity (small-strain regression)
  CowperSymondsPlasticity.mfront    LAW44-equivalent, Implicit DSL (Newton)
  JCRK.mfront                       LAW2-equivalent, RungeKutta DSL (rk54)
  JohnsonCookPlasticity.mfront      LAW2-equivalent, Implicit DSL
  CSRK.mfront                       Cowper-Symonds, RungeKutta (rk54; default
                                    after tet10 stage-overflow NaNs with rk2)
  CSNative.mfront                   Cowper-Symonds, Default DSL, one-pass
                                    closed-form radial return (native parity)
  JCRK-500 / JohnsonCook-500        dp0=5e4 variants for implicit-vs-rk
  GeneralizedMaxwell.mfront         viscoelasticity (finite-strain law)
  Ogden.mfront                      hyperelasticity (finite-strain law,
                                    Python-validated, has @SpeedOfSound)
  NaNProbe.mfront                   failure probe: NaN stress above a strain
                                    threshold (not a physical law)

single-element/           single 8-node brick cases (fast, diagnostic)
  interface-regressions/  codegen/runtime regression gates for the interface
  energy/                 runtime @InternalEnergy/@DissipatedEnergy gate
  multi-material-matrix/   NN-numbered small-strain + finite-strain +
                          orthotropic laws in ONE user library
  finite-strain-policy/   native vs behaviour volumetric policy, Ismstr=12 guard
  restart-matrix/         restart continuity for finite strain, ortho, damage
  kin/                ElasticTest regression (mfront only)
  law44-shear/        Cowper-Symonds, pure shear (mfront vs LAW44 pair)
  law2-jc/            JCRK, confined tension+shear (mfront vs LAW2 pair)
  maxwell/            GeneralizedMaxwell (mfront only)
  ogden-fs/           Ogden, Ismstr=10 (mfront only; native LAW42 broken in
                      this build) + x10/ x15/ tension and c50/ c75/ compression
  extreme/            amplitude-sweep pairs (mfront vs native decks):
                      xA5/xA10/xA20/x300 tension, x50ts/x300ts Ismstr=10,
                      s200/s60ts/s200ts shear, x50c/x90c/x50cs compression
                      cmp_pair.sh: run both sides + compare
  rates/              strain-rate sweep 5e2..5e5 /s (run.sh)
  cyclic/             load-unload-reload, per-frame stress diff (run_cmp.sh)
  restart/            2-phase .rst restart vs single-shot, mfront+native
                      control (run_restart.sh)
  threads/            -nt 1 vs -nt 4 bit-identical check (run_threads.sh)
  nan-probe/          NaN stress -> clean abort check
  temperature/        temperature channel: /MAT USER T vs the law's
                      external state variable (energy must exceed 1e6)
  propcount/          property-count stress test: many-parameter laws
                      read correctly through the list-directed READ
                      (propcount_check.py; final stress vs analytic)
  soundsp/            @SpeedOfSound override: post-law dt ratio 2.00+-0.05
                      (soundsp_check.py)
  glossary-wiring/    all four data channels in one law: PLA/DMG/BROKEN/
                      SIGY wiring + the Broken-route deletion
                      (glossary_check.py)
  divergence-probe/   sub-stepping exhaustion: expected abort with the
                      DivergenceException diagnostic, no segfault
  multi-material/     two laws in one library (@OpenRadiossMaterialNumber):
                      multi/ the pair deck, dispatch/ the USER07-vs-USER12
                      law-number dispatch gate (>20% apart)
  implicit-vs-rk/     implicit Newton vs RungeKutta on stiff
                      viscoplasticity (run.sh; the rk divergence is the
                      documented result - the gate asserts the pair)
  erosion-block/      2x2x2 gmsh block: Damage isv -> OFF deletion, 3 of 8
                      elements erode mid-run (erosion_gate.py; FULL=1)
  defstr/             JCRK-vs-LAW2 pair under Ismstr=4 (mfront-side pin)
  bulkv-study/        orthotropic bulk-modulus study: exact K vs the Voigt
                      average (22.5x error measured; the fix is in tfel)
  sigo-study/         old-stress (SIGO) channel consistency: incremental vs
                      total-strain ortho laws, 0.000% per-frame (run.sh)
  ortho/              orthotropic suite: run_cmp.sh the mfront-vs-native
                      pair, frame-study/ the frame-policy datapoint,
                      sigo-study/ the SIGO channel study
  damage/             native MFront damage mechanism (IsotropicDamage
                      brick): MTest 3.9e-6 + engine softening/deletion
                      gates (run.sh; wired in the fast subset)
  damage36/           native /MAT/LAW36 vs the MFront Law36Twin on the
                      dogbone: identical erosion counts, <0.74% gauge
                      stress (run.sh; FULL=1)
  crystal/            Meric-Cailletaud FCC single crystal (finite-strain
                      brick), Ismstr=10 (mfront only)
  crystal-schmid/     single-brick crystal suite {fcc,bcc} x [001]/[011]/
                      [111] (gen_decks.py; run_all_schmid.sh + check.py);
                      uniaxial-strain decks (all nodes BC-fixed)
  crystal-restart/    true /RERUN mid-run continuation vs single-shot
                      (run_restart.sh; deck-name run-number mechanics)
  crystal-robust/     crystal threads determinism (run_threads.sh)
  crystal-relax/      viscoplastic relaxation: ramp+hold, n=10/30 pair
                      (run.sh/check.py; lateral-confinement findings);
                      uniaxial-strain decks (all nodes BC-fixed)
  crystal-rates/      strain-rate sweep 50/100/200/500 s^-1 on the
                      crystal brick (run.sh; same-strain monotone gate
                      + MAS.ERR health check); uniaxial-strain decks
  ismstr4-investigation/  Ismstr=4 user-law degradation root cause
                      (instrumented reproduction + engine source trace)

crystal/                  crystal-plasticity geometry tests (README inside)
  dogbone-fcc/        Gmsh tet10 dogbone, crystal [001] vs [111] through
                      /PROP/TYPE6 + /SKEW/FIX: Schmid ratio 1.54 vs 1.5
  polycrystal/        Python Voronoi RVE, 8 oriented grains (hexa),
                      FCC + BCC laws in one library via
                      @OpenRadiossMaterialNumber; per-grain TYPE6 skews
  flow-study/         flow-stress investigation (B.5): the open point
                      RESOLVED — naive estimate omitted hardening
  mtest-orient/       law-side crystal-rotation check (MTest confined)
  dogbone-hexa/       structured-hexa crystal bar (pure-Python mesh):
                      fcc/hcp/huang/hexbar x [001]/[111] Schmid pairs
                      (check.py)
  huang-erosion/      crystal-law DPLA -> native /FAIL/JOHNSON channel:
                      the erode deck deletes the element right after
                      yield onset on a clean trajectory (run.sh; FULL=1)
  objective-study/    objective frame-policy finite-strain coverage +
                      restart pickup under /PROP/TYPE6 (run.sh; FULL=1)

mtest-replay/             MTest replay validation: capture the engine's
                          exact per-call law history (capture.sh +
                          parse_debug.py, MFRONT_OR_DEBUG dumps), replay
                          it through the generic-interface build and
                          compare stress histories (check_replay.sh fast,
                          replay_rates.sh the rate-sweep extremes; laws
                          and tolerances in laws_table.sh)

rubber-seal/              Ogden hyperelastic rubber + /INTER/TYPE7
                          contact + per-node joint-setting displacement
                          (26k nodes, 17k bricks; run.sh; FULL=1; gate =
                          completion + zero mass scaling - no analytic
                          reference yet). 823 cycles for the 4 ms settle.

dogbone/                  3D tensile sample (Gmsh meshes)
  tet4/               ~12k first-order tets (fast benchmark mesh)
  tet10/              second-order tets (realistic-mesh stress test)
bench/                  native-vs-mfront performance benchmark (bench.sh)
mtest/                  cross-validation through MTest's generic interface
```

## Running tests

```bash
cd tests

# everything fast (~15-20 min), with a pass/fail summary
./run_all.sh

# one case (behaviour + decks must be in the case dir)
./run_test.sh behaviours/JCRK.mfront \
  single-element/law2-jc/mfront_0000.rad \
  single-element/law2-jc/mfront_0001.rad \
  some/work/dir

# one mfront-vs-native comparison
cd single-element/extreme
./cmp_pair.sh xA5 ../../behaviours/JCRK.mfront

# guard against regressions (strict; exits non-zero on drift)
./check_baseline.sh

# regenerate the baseline AFTER an intended interface/law change
./check_baseline.sh --update
```

Threading: all runs default to 8 OpenMP threads (`run_test.sh`;
override with OMP_NUM_THREADS). Verified bit-exact against the pinned
baselines (`single-element/threads`, `crystal-robust` test thread
invariance by design). Two caveats: the engine's ERROR-exit path
segfaults under threads and the unflushed listing then hides the
diagnostic — abort-expecting gates (nan-probe) are pinned to 1 thread
in run_metric.sh; and the extreme-pair metric extraction matches the
cycle table by any element id (the trailing id varies with thread
scheduling).

`MAXTIME=<seconds> ./run_test.sh ...` adds a wall-clock guard (recommended
for long decks; the runner aborts if the engine exceeds it).

Baseline procedure (when the interface changes):

1. `./check_baseline.sh` must PASS before any interface change.
2. Make the change; run `./run_all.sh` and confirm the intended
   differences are the only ones.
3. `./check_baseline.sh --update` regenerates `baseline/results.txt`
   (fast single-element cases 280s each; geometry cases
   dogbone-fcc/fcc111, polycrystal, hexbar-001/111 get 2400s).
4. Commit `baseline/results.txt` together with the interface change
   and note the cause of the drift in the commit message. NEVER
   regenerate to mask an unexplained diff.
5. New case: add it to `run_metric.sh` (with a timeout override if it
   is a mesh case), to the `check_baseline.sh --update` list, and pin
   its entry in `baseline/results.txt`.

## Analysing results: tools/mfrontrun.py

One stable CLI shared by every script — use it directly for any ad-hoc
analysis instead of writing throwaway parsers:

```bash
# one-line metrics of a run (cycles, final I-ENERGY, last-frame stress)
tools/mfrontrun.py metrics <dir>/mfront_0001.out <dir>/mfrontA010

# mfront vs native comparison (energy %, worst stress component %,
# CHECK flag when over tolerance)
tools/mfrontrun.py pair mfront_0001.out native_0001.out mfront_dir mfront native_dir native

# metrics table for every *_0001.out under a tree
tools/mfrontrun.py runs .

# per-frame stress comparison between two animation series (cyclic tests)
tools/mfrontrun.py frames mfront_anim mfront native_anim native

# restart continuity (cycle counts of full vs p1 vs p2)
tools/mfrontrun.py boundary full_0001.out p1_0001.out p2_0001.out
```

Metric conventions (the contract the baseline depends on):

- **cycles**: `TOTAL NUMBER OF CYCLES` of the run
- **energy**: `I-ENERGY` of the last cycle-table row (rows are identified
  by `NODE`/`SOLID` and >= 12 fields). User-law caveat: I-ENERGY
  overcounts vs EXT-WORK by a growing factor (12x..85x observed) even on
  stable runs, and the cycle-table ERROR% column is meaningless for
  user-law runs — never gate on ERROR%; use MAS.ERR != 0 as the
  blow-up health signal instead.
- **stress**: 9-component element stress of the last animation frame,
  extracted via `anim_to_vtk`
- **stress diffs** are normalised by the max |stress| component, so
  zero-vs-noise components never produce spurious percentages
- `pair` flags `CHECK` when the energy or stress diff exceeds 5%

## Test-case conventions

- mfront-vs-native pairs are deck sets named `mfront_<case>_0000.rad` and
  `native_<case>_0000.rad` (+ `_0001.rad` engine decks)
- the engine deck's `/RUN/<root>/1` root must match the starter deck's
  file prefix (restart runs additionally rely on the automatic `.rst`
  pickup — there is no /RESTART keyword)
- the `/PART` line is `<prop_id> <mat_id> 0` (gmsh-exported meshes use the
  set id as the part id)
- `/BRICK` lines carry the element id as their first field
- FUNCT data lines are fixed-format (20-char fields); a field-width error
  silently corrupts the ramp
- decks use ONE `/IMPDISP` per direction on distinct node groups (two
  IMPDISP cards on the same group are fragile)
- crystal-plasticity SINGLE-ELEMENT decks: every imposed-displacement
  node must carry at least one BC constraint; the suite convention is
  full fixation (111, uniaxial-strain style, as in crystal/) — the
  laterally-fixed relax decks are the validated exception.
  Driven nodes with NO boundary condition blow up shortly after
  yield onset (K-ENERGY explosion), the /DT/NODA/CST mass scaling tames
  the blow-up and the run "recovers" into a plausible-looking but bogus
  state (stresses scatter +-16% with the recovery path). Finite-strain
  crystal decks at coarser relative dt (dogbone meshes) are unaffected.
  Other law families (JC, damage, maxwell, ortho) are validated with the
  free-top style and need no change. Fixed 2026-09
  Evidence chain (2026-09 debugging): (a) the free-top decks blow up at
  ANY rate — 50/s and 500/s alike, so this is not a rate effect; (b) the
  tieprobe experiment (the crystal deck with the shear /IMPDISP removed,
  pure tension, fixed_all) is stable at both 50/s and 500/s with zero
  mass scaling — so the tied-slip-system ambiguity is present but
  harmless under the fixed_all kinematics, i.e. the tied systems are not
  the trigger by themselves; (c) with every driven node BC-fixed the
  whole crystal family (rates/schmid/relax-probe) is stable and
  monotone; (d) the enforcement is automated in tests/deck_audit.py;
  (e) the dt-window hypothesis was tested and FALSIFIED: the free-top
  r50 deck rerun with the /DT/NODA/CST scale factor dropped 0.90 -> 0.50
  -> 0.25 still yields corrupted stresses at eps~4% (575 -> 331.65 ->
  331.65 vs the clean 6877.1) — the kinetic explosion is suppressed at
  smaller dt but the run then requires +124%..+495% nodal mass scaling
  to hold the dt target, which corrupts the response instead. The
  instability is therefore CONFIGURATIONAL: an unconstrained driven face
  cannot run this law at any dt without mass-scale poisoning; the
  leading open question is why partial constraint (the lateral-fixed
  relax decks) suffices at slow rates.
- `Ismstr` in `/PROP/SOLID` selects the element strain formulation and
  MUST match the law family: strain-based laws are validated for
  `Ismstr=1` (cleanest) and work under the default `Ismstr=4` and
  `Ismstr=2`; finite-strain laws (Ogden) REQUIRE `Ismstr=10` (the engine
  only exports the deformation gradient F to user laws for
  `Ismstr=10/12`). Full explanation in the doxygen comment block at the
  top of `mfront/src/OpenRadiossInterface.cxx` in the TFEL tree
- GMT meshes: `gmsh -3 block.geo -o deck_0000.rad -format rad`; the
  exporter's set ids double as part ids; strip unused /SHELL sets

## What the tests have established

See AGENTS.md for the full findings; the headline results:

- **volumetric formulation**: strain-based laws must receive the
  native-consistent volumetric measure (`mu = 1 - RHO/RHO0`), not the
  accumulated corotational volumetric strain (~ln J) — the interface does
  this automatically; without it, pressures diverge by ln(J)/(J-1)
  beyond lambda~2
- **agreement**: all JC-law cases agree with native to <=0.2% energy /
  <=0.02% stress at all tested deformations (lambda up to 3, compression
  to lambda=0.1, Ismstr=1 and 10); Cowper-Symonds shear cases 0.8-2.3%
  (law-level rate-treatment difference)
- **performance**: the integration algorithm dominates — implicit Newton
  6.4x native, RungeKutta rk54 3.4x, one-pass closed-form (Default DSL)
  1.4x native; see bench/README.md
- **failure modes**: NaN stress and RK divergence abort cleanly with
  diagnostics; erosion via DPLA (native /FAIL) and OFF (Broken/Damage
  state variables) works, including partial multi-element erosion
- **restart**: bit-exact continuation for both user-law and native paths
- **threads**: bit-identical results with -nt 1 and -nt 4

## Adding a new case

1. Create a directory with the deck pair (`mfront_<case>_000{0,1}.rad`
   and/or `native_<case>_000{0,1}.rad`); generate meshes with gmsh
   (`-format rad`) when needed
2. Run both sides with `run_test.sh` and compare with
   `tools/mfrontrun.py pair`
3. If the case belongs in the golden baseline, add its name to the case
   list in `check_baseline.sh` (and `run_metric.sh` if it needs a
   dispatch entry) and run `./check_baseline.sh --update`
4. Document the case in this README and in AGENTS.md
