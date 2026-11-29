# OpenRadioss / MFront Interface — Test Suite

This directory contains tests for the MFront → OpenRadioss user material
law interface (branch `734-openradioss-finite-strain` and
descendants).

## Quick start

```bash
# Run a single test (behaviour + decks must be in the test dir)
cd tests/single-element/law44-shear
../../../run_test.sh ../../../behaviours/CowperSymondsPlasticity.mfront \
  mfront_0000.rad mfront_0001.rad .

# Compare mfront vs native for one extreme case (decks are prefixed pairs)
cd tests/single-element/extreme
./compare.sh x50ts ../../behaviours/JCRK.mfront

# Set MAXTIME to guard against runaway long runs (seconds)
MAXTIME=600 ../../../run_test.sh ...
```

Use `tests/run_all.sh` for the fast pass/fail suite. Each family also
has its own deck naming and pairing convention (see the layout below). Cases that pair
mfront vs native decks use the `mfront_*` / `native_*` prefixes; the
single-element families `kin`, `law44-shear`, `law2-jc`, `maxwell` are
mfront-vs-native pairs named `mfront_*` / `native_*`; `ogden-fs` and
`nan-probe` are mfront-side only.

## Directory layout

```
behaviours/           MFront behaviour files (shared across tests)
  ElasticTest.mfront              — isotropic linear elasticity (regression)
  CowperSymondsPlasticity.mfront  — von Mises + Cowper-Symonds rate (LAW44 equiv.)
  JohnsonCookPlasticity.mfront    — von Mises + Johnson-Cook rate, implicit
  JCRK.mfront                     — same as above, RungeKutta DSL (no Newton)
  JCRK-500.mfront / JohnsonCook-500.mfront — dp0=5e4 variants used by
                                    implicit-vs-rk/ (stiff viscoplasticity)
  GeneralizedMaxwell.mfront       — generalized Maxwell viscoelasticity
  Ogden.mfront                    — Ogden hyperelasticity (finite strain)
  NaNProbe.mfront                 — failure probe: NaN stress above a
                                    strain threshold (not a physical law)

tests/
  single-element/       Single 8-node brick tests (fast, diagnostic)
    kin/                Linear elasticity — regression baseline
    law44-shear/        Cowper-Symonds plasticity, pure shear loading
    law2-jc/            Johnson-Cook plasticity, confined tension
    ogden-fs/           Ogden hyperelasticity, finite strain (Ismstr=10)
                          + c50/ c75/ compression variants (mfront only;
                          native LAW42 is broken in this build)
  single-element/extreme/  Extreme-deformation pairs (mfront vs native decks)
                          x300/s200: lambda=3 stretch, gamma=2 shear (Ismstr=1)
                          x50ts/x300ts/s60ts/s200ts: same at Ismstr=10
                          x50c/x90c/x50cs: compression (lambda 0.5 / 0.1)
                          compare.sh: runs both sides, diffs final-cycle
                          I-ENERGY + the 9-component element stress from the
                          last animation frame (via anim_to_vtk)
  single-element/rates/    strain-rate sweep 5e2..5e5 /s (r0..r3 pairs);
                          run.sh runs the whole sweep
  single-element/cyclic/  load-unload-reload, per-frame stress diffing
                          (run_cmp.sh); run artifacts in *_anim/ (ignored)
  single-element/restart/ 2-phase run with automatic .rst pickup vs
                          single-shot (run_restart.sh; mfront side only)
  single-element/threads/ -nt 1 vs -nt 4 determinism (run_threads.sh)
  single-element/nan-probe/  NaNProbe single-element run (expects clean
                          engine abort; needs the interface NaN check)
  single-element/implicit-vs-rk/  implicit Newton vs RungeKutta JC law
                          head-to-head (decks only; run both behaviours
                          manually per the AGENTS results table)
  single-element/erosion/ erosion wiring decks: Damage-driven deletion
                          and native /FAIL/JOHNSON consuming DPLA
  dogbone/              3D dog-bone tensile sample (Gmsh mesh)
    tet4/               First-order tets (fast validation)
    tet10/              Second-order tets (user requested; slow)
  rubber-seal/          Full industrial seal model (~50k TETRA10 elements)

run_test.sh            Test runner script
```

## How the interface works

The OpenRadioss interface generates three files from a `.mfront` behaviour:

1. **`lecmuser01.f`** (starter) — reads material parameters from the deck
   (`READ(IIN,*)` with one value per line), sets `NUVAR` and computes
   `STIFINT` (longitudinal elastic stiffness λ+2μ for the initial time step).

2. **`luser01.f`** (engine) — per-element loop that:
   - Converts Radioss stresses/strains to MFront's Kelvin storage
     (√2 × shear components)
   - **Small strain**: accumulates DEPS in UVAR slots (last 6 entries)
     because Radioss' EPS is *not* the measure its own stress update
     integrates (ΣDEPS differs by up to 4.5× on shear under finite
     deformation)
   - **Finite strain**: stores/reads the deformation gradient in UVAR
     slots (last 9 entries); requires Ismstr=10
   - Calls the C wrapper `openradioss_luser01_interface()`

3. **`luser01-interface.cxx`** (wrapper) — sets up the
   `mfront_gb_BehaviourData` and calls the generated behaviour through
   `mfront::gb::integrate`. Features:
   - Sub-stepping on dt reduction proposal (r=0) or failure (r<0)
   - rdt=1.0 initialisation (critical: uninitialised rdt poisons the
     a-priori time step check)
   - dt=0 cycle-0 pass-through guard
   - Failure abort with error message and state dump
   - Optional per-call debug dump via `MFRONT_OR_DEBUG` compile flag

## Key Radioss conventions discovered

| Convention | Description |
|---|---|
| No Jaumann for isotropic | Radioss passes stress unrotated for isotropic solids |
| EPS ≠ ΣDEPS | Total strain EPS diverges from ΣDEPS (shear: 4.5× error) |
| LAW44/LAW2 use VP flag | VP=1: plastic strain rate, VP=2: total (default) |
| STIFINT = λ+2μ | Value, not index (lecm29.F docs "stiffness modulus") |
| CS/JC factor singularity | Exponents < 1 have infinite dR/dp at ε̇p→0 |
| hm_reader line limit | ~80 chars per line through IIN to Fortran |
| list-directed READ | The property READ consumes records until NUPARAM values are read; fewer values in the deck silently swallows the following cards - always provide exactly NUPARAM values |
| native LAW42 broken | Native Ogden reports I-ENERGY=NaN and stress 0.5 in this build; no native reference for Ogden |
| EXT-WORK undercounts | Imposed-displacement work is under-accounted for driven nodes (native too); use mfront-vs-native deltas, not the balance |
| Dynamic sound speed | Behaviours may define @SpeedOfSound (v_sound = ...); it flows through USERBUF and drives the engine dt. Ogden uses a native-LAW42-style eti heuristic. Requesting the consistent tangent via the gb interface instead is NOT safe for Implicit-DSL laws (perturbs their Newton) |
| VISCMAX | Unused for solid elements (only SPH//VISC paths consume it); solid dt is driven by SOUNDSP |
| /MAT/USER01 needs ≥1 param | Even for NUPARAM=0 laws (hm_reader quirk) |
| TETRA10 ITET10=1000 | Default tet10 formulation; USERBUF may need cycle-0 guard |

## Building and running

```bash
# Optional: the runners auto-detect the standard sibling layout
# (OpenCourant/OpenCourant, OpenRadioss, tfel-build, Tools).
# Override only what differs:
export OPENRADIOSS_PATH=/path/to/OpenRadioss-or-OpenCourant
export RAD_USERLIB_SDK_PATH=$OPENRADIOSS_PATH/Tools/userlib_sdk/userlib_sdk
export RAD_USERLIB_ARCH=linux64_gfortran
export MFRONT_BIN=/path/to/tfel-build/mfront/src/mfront
export FC=gfortran

# Build MFront (with the OpenRadioss interface)
cd /path/to/tfel-build && cmake --build . --target mfront -j"$(nproc)"

# Run a test
cd tests/single-element/law44-shear
../../../run_test.sh ../../../behaviours/CowperSymondsPlasticity.mfront \
  mfront_0000.rad mfront_0001.rad .
```

`tests/lib/env.sh` is the single source of truth for the defaults and
puts the detected TFEL `bin/`/`lib/` on `PATH`/`LD_LIBRARY_PATH`.

## Interpreting results

- The **starter** reads material parameters (via LECMUSER01), validates the
  mesh, and writes a restart file (`.rst`).
- The **engine** runs the explicit time integration, calling the behaviour
  through the C wrapper at each cycle for each element.
- Check the `.out` listing file for the energy balance table (CYCLE / TIME /
  I-ENERGY / K-ENERGY / EXT-WORK).
- The `.rst` restart file contains the final state (UVAR with accumulated
  strain / deformation gradient, stresses, state variables).
- For debug output, rebuild with `-DMFRONT_OR_DEBUG` and set
  `MFRONT_OR_DEBUG=1` before running the engine.

## Strain measure: self-accumulated DEPS + hydrostatic mu correction
## (final design)

Native Radioss solid laws never integrate volumetric strain: the element
routine strips the volumetric part of the strain rate (m2law.F:
DAV = -mean(D)) and the pressure is applied from the density ratio
(SIG -= K*AMU, AMU = RHO/RHO0 - 1 = J - 1, srho3.F). Strain-based MFront
laws receive accumulated corotational strain whose volumetric part tends
to ln(J): the pressures diverge by ln(J)/(J-1) at large stretch.

FINAL DESIGN (committed): strain-based laws receive the SELF-ACCUMULATED
corotational strain (sum of DEPS, cached in 6 UVAR slots) as their total
strain, and the engine routine replaces the hydrostatic part of the
returned stress by the native pressure K*(1-RHO/RHO0) = -K*AMU, with the
bulk modulus computed from the law's elastic properties (E/nu or K/G)
and shared via a COMMON block.

IMPORTANT: the engine's own accumulated strain (USERBUF%EPSXX..ZZ) is
ROTATED by the element spin W every step (usermat_solid.F:
STRAIN = R(W)*STRAIN + DE). Passing the rotated measure to the law (or
mixing it with our increments) corrupts the response under shear + spin
(s60ts measured 19.6%); self-accumulated DEPS avoids the artifact
(s60ts 2.18%). Do NOT switch the strain source to USERBUF%EPS.

Agreement (mfront vs native, self-accumulated + mu design):
- Ismstr=1: xA5 0.000%, xA10 0.042%, xA20 0.138%, x300 0.192%
- Ismstr=10: x50ts 0.000%, x300ts 0.045%, x50c 0.077%, x90c 0.156%,
  x50cs 0.090%
- shear Ismstr=10: s60ts 2.18% (CowperSymonds law-level rate-form
  difference; CSNative 0.33%, CSRK 0.7-2.2%)
- shear Ismstr=1: s200 0.81%

Ismstr=4 (default) limitation: user laws (via the SDK USER99 bridge)
show degraded agreement under the default auto-switching flag — the
element dt decays and the DEPS trajectory diverges (law2-jc: 23.8%,
detailed debug evidence in the session notes). Native laws are
flag-independent (LAW2 identical under Ismstr=1/2/4). Recommendation:
decks using /MAT/USER01-99 laws should set Ismstr explicitly (1 for
small-strain laws, 10 for finite-strain laws). Not fixable
interface-side; the engine USER-law bridge behavior under
auto-switching would need a Radioss-side investigation.

## Robustness / failure-mode test results

| Test | Result |
|---|---|
| NaN in stress (NaNProbe.mfront) | Wrapper detects NaN, aborts with element/cycle diagnostics |
| RK divergence (stiff viscoplasticity, dp0 >> dt) | Wrapper aborts cleanly with DivergenceException + state dump |
| Implicit vs RK head-to-head (implicit-vs-rk/) | Implicit Newton survives stiff viscoplastic ODEs where explicit rk2 diverges |
| Rate sweep (rates/, 5e2-5e5 /s) | see the agreement table above; rate factor verified |
| Cyclic load-unload-reload (cyclic/) | per-frame stress diff ~0.02% typical, ~0.3% at sign reversals (REAL: explicit filenames, unaffected by the E-array bug) |
| Restart (restart/) | VERIFIED post-E-array-fix: restarted == single-shot bit-exact for BOTH mfront (JCRK) and native (LAW2) control; run_restart.sh |
| Threads (threads/) | -nt 1 vs -nt 4: bit-identical animation files (cmp-based, REAL) |
| Erosion (erosion/) | Damage-driven OFF deletion works; /FAIL/JOHNSON consumes DPLA; native-only built-in LAW44 failure documented |

## Orthotropic laws (partially validated)

OrthoHooke.mfront: 9-constant orthotropic Hooke elasticity (Default DSL,
explicit stiffness matrix in the material frame). The law is validated
via MTest (generic interface): uniaxial stress along material z gives
sigma_zz = -9044 at eps_zz = -0.18 ≈ E3*eps_zz = -9000 ✓ (0.5%
numerical).

MREPLOC local frame rotates with the element (~14 deg under gamma=0.6
shear) and the self-accumulated strain is frame-blind, so orthotropic
results under /PROP/TYPE6 diverge from native LAW12 (5824 vs 17000 on
sig_xy). Isotropic laws are unaffected. See ortho/README.md for the
full analysis. A frame-objective accumulation is now implemented
(2026-09, tfel commit 0784e0d91): the @OpenRadiossFramePolicy keyword
selects 'objective' (store the local-frame rotation R in extra UVAR
slots and re-express the accumulated strain / previous F / persistent
deformation-gradient isvs with Q = R_new^T R_old before each law call)
or 'legacy' (default). EMPIRICAL: USERBUF%R11..R33 = the material frame
in global coordinates under /PROP/TYPE6 and ALL ZEROS without it — so
the transform is a safe no-op for PROP-less cases. CLOSED (2026-09,
ortho/frame-study/): the shear gate is NOT closeable at the interface
level. Established with an instrumented law dump (977 calls): the
MREPLOC frame rotates with the element (0->14 deg over gamma=0.6);
DEPS tracks the current-local projection of the global rate to 4.3%
(normals deviate ~2x — formulation-lifecycle artifacts); the engine's
own accumulated ES equals the legacy raw sum (same inconsistency); and
NO accumulation recipe (legacy / QEQ^T / Q^T E Q) reproduces the
native LAW12 response — its internal measure is not exposed to user
laws. 'objective' stays OPT-IN-EXPERIMENTAL; 'legacy' remains the
default (all baselines bit-exact; dogbone Schmid 1.540, hexbar 1.529).
Guidance unchanged: put the orthotropy inside the law (Hill tensor)
or keep the element frame fixed.

SIGO caveat (documented, no interface change): USERBUF%SIGO (the
old-stress channel = SIGL) is NOT the law's previous returned stress
re-expressed in the current frame — the dumped SIGO diagonals were
shifted by ~-sxz relative to it. Total-strain laws ignore SIGO, but
INCREMENTAL laws (RungeKutta/Implicit families, e.g. CSRK) integrate
from it: under a rotating /PROP/TYPE6 frame those laws carry an
engine-side old-stress measure that the interface cannot correct.
Do not use incremental-formulation behaviours with /PROP/TYPE6 under
finite rotation.

## Data channels: what the engine exposes to user laws (A.3, confirmed)

The COMPLETE channel set between the engine and a user law is the
ULAWINTBUF structure (Tools/userlib_sdk/source/modules/law_userso.F,
TYPE ULAWINTBUF): NCYCLE + element pointers, frame R11..R33, EPS/EPSP/
UPS/DEPS/FPS, old stress SIGO, RHO0, TEMP, DVOL, TB/BFRAC (high
explosive) in; SIGN/SIGV/DPLA out. There is NO user work buffer for
solids in this SDK (no BUFRW/BUFRD). Therefore:
- persistent per-element law data => UVAR, sized by NUVAR as declared
  in the starter's LECMUSER routine (the interface sets NUVAR =
  nstatev + interface slots);
- model-level data => UPARAM (NUPARAM values read by LECMUSER from the
  /MAT card) plus tables/functions via the standard starter mechanisms.
The user's premise is confirmed: anything a law needs beyond these
channels must be declared/stored in the starter subroutine.

## Failure/erosion strategies (A.4 survey — nothing wired)

The engine ships ~40 native failure models under
engine/source/materials/fail/ (johnson_cook, gene1/Gene1 criteria,
cockroft_latham, hoffman, hashin, lemaitre, mullins_or, puck, tsaihill,
tsaiwu, wierzbicki, wilkins, tensstrain, orthstrain, tabulated, ...).
They are driven by element quantities the user law can influence:
- USERBUF%DPLA (incremental equivalent plastic strain) — consumed by
  /FAIL/JOHNSON and friends (validated: erosion/ and erosion-block/);
- OFF (element deletion flag) — the law can write OFF=0 directly
  (validated via Broken/Damage isv wiring: Broken non-zero or Damage=1
  deletes the element);
- native law-internal failure (built-in laws like LAW44 do their own
  OFF handling; not available to user laws).
Strategy guidance: prefer law-side Damage/Broken when the failure
driver is a law-internal quantity (slip, damage variable); prefer
/FAIL/<model> when the driver maps onto DPLA or standard criteria.
Nothing further is wired into the interface.

## Temperature wire (validated)

Temperature is NOT a direct argument of LUSER01 — the only channel is
USERBUF%TEMP (engine `el_temp`). The interface reads it per element and
passes &T to MFront, where laws access it directly as T (the
auto-declared Temperature external state variable).

- Without /HEAT or an adiabatic temperature, the engine points el_temp
  at a ZEROED null vector: USERBUF%TEMP = 0.0 (verified by debug print,
  NOT NaN). T = 0.0 is passed through to the law AS-IS (the user may be
  working in Celsius or may deliberately use T=0); a one-time engine
  WARNING informs the user when the temperature is zero or unset, so
  laws using T know to define the initial temperature (e.g. /HEAT).
- Validated: TemperatureCheck.mfront (tests/single-element/temperature/)
  zeroes the stress only on NaN (wire failure); T = 0.0 passes through
  with the warning. Quantity gotcha: Temperature/K does not mix with
  double — use T.getValue() for numeric comparisons.
- Quantity gotchas: use T.getValue() for comparisons against plain
  numbers (Temperature/K does not mix with double in min/max/comparison
  operators); tprobe = T.getValue() for real state variables.
- JC thermal softening (m/Tmelt) and thermal expansion are law-side:
  laws read T and implement the terms; the interface provides T and the
  native-consistent strain.

## Native-parity law authoring (the performance answer)

Native Radioss laws integrate with a ONE-PASS closed-form radial return
(m2law.F/sigeps44.F): elastic DEVIATORIC predictor (the volumetric part
of the strain rate is stripped and the pressure applied from the density
ratio), rate factor evaluated ONCE from the strain-rate tensor
(MSTRAIN_RATE, VP=1), yield at the OLD plastic strain, single-pass
return R=min(1,YLD/VM), PLA += (1-R)*VM/(3G). No Newton, no sub-stages,
vectorized block Fortran.

MFront's Implicit (Newton) and RungeKutta (multi-stage ODE) DSLs do
2-6x this work per element by design. For native-parity performance,
author the law in the DEFAULT DSL with the closed-form return hand
written in @Integrator (CSNative.mfront):

- elastic trial on the elastic strain state (eto+deto-evp); the
  interface's native-consistent volumetric measure (mu = 1-RHO/RHO0)
  makes the law's K*mu equal native's -K*AMU pressure exactly
- eqrate = sqrt(2/3*(deto|deto))/dt (the strain-rate tensor over the
  step); RQ = 1+(eqrate/cs_c)^(1/cs_p) with cs_c declared as
  @Parameter strainrate (dimensionless ratio in pow)
- R = min(1, sy/seq) via ternary (quantity-aware); the return scales
  ONLY the deviatoric part; the hydrostatic K*trace(eel)/3 is added
  back unscaled (native applies R before the pressure)
- evp += 1.5*dpla*deviator(sig)/seq guarded by `if (r < 1)` (seq=0 in
  elastic steps -> 0/0 NaN otherwise)
- quantity gotchas: pow() requires dimensionless args (use
  @Parameter strainrate/real types so ratios are dimensionless);
  quantity min() overloads don't mix with double literals (use
  ternaries); materialize stensor Exprs with eval()

Results (dogbone tet4, 1001 cycles): native 2.60s, CSNative 3.63s
(1.4x), agreement 1.0% energy / 2.4% probe stress. tet10: native 12.6s,
CSNative 16.5s (1.3x), 0.8% energy. The remaining 1.3-1.4x is the
per-element dispatch (mfront_gb::integrate machinery vs native's
block-vectorized loops) — near parity achieved.

| implementation | native | ratio |
|---|---|---|
| implicit Newton (dogbone) | 2.60s | 6.4x |
| CSRK rk54 (dogbone) | 2.60s | 3.4x |
| CSNative closed-form (dogbone) | 2.60s | 1.4x |
| CSNative closed-form (tet10) | 12.6s | 1.3x |

## Performance benchmark (tests/bench/)

`bench.sh` compares native laws vs MFront equivalents on identical decks
(same cycle counts). perf profile evidence: ~53% of engine time is the
implicit law's 7x7 Newton solver; wrapper/gb marshalling is only ~7.7%.
The gap is the integration ALGORITHM:

| case | law | native | mfront | ratio |
|---|---|---|---|---|
| cube10 (1000 hexa) | JCRK (rk54) vs LAW2 | 0.44s | 2.20s | 5.0x |
| dogbone (12k tet4) | CowperSymonds (implicit Newton) vs LAW44 | 2.60s | 16.67s | 6.4x |
| dogbone (12k tet4) | CSRK (explicit rk2) vs LAW44 | 2.60s | 4.66s | 1.8x |

CSRK.mfront (explicit Cowper-Symonds, rk2) agrees with the implicit law
to 0.05% and tracks native LAW44 more closely. Guidance: prefer explicit
RungeKutta laws for performance; exponential overstress forms (JC VP=1)
are too stiff for rk2 (JCRK2 NaN'd, caught by the interface NaN check)
and need rk54. Batch integration would recover only ~5% - not worth it.

## MTest cross-validation (tests/mtest/)

The CowperSymonds law is also exercised through MTest's generic
interface (independent driver). Both strain-driven cases run SUCCESS.
The former analytic_check.py script was removed (2026-09): its hand
CS model (per-step secant solve with the plastic-strain-rate factor)
does not match the StandardElastoViscoPlasticity brick's
StrainRateSensitive hardening convention, and reconciling it would
mean re-deriving the brick's semantics for no gate value — the law is
already gated against native LAW44 (law44-shear, extreme pairs), the
strongest available ground truth.

## 2026-09 addition families (see tests/README.md for the full inventory)

- damage/ + damage36/: the native MFront damage mechanism (IsotropicDamage
  brick) and the native /MAT/LAW36-vs-MFront-twin dogbone comparison.
  Damage laws MUST use @OpenRadiossVolumetricCorrection behaviour (the
  native pressure replacement is undamaged-K and breaks softening).
  The twin's Newton needs: frozen trial-state activation, plain-real
  p^(n-1) floor, start-of-step erosion trigger, open softening band.
- bulkv-study/: BULKV was the Voigt average (22.5x error); tfel now
  computes the exact compliance-based K. The ortho-law baseline was
  regenerated (the only native-policy user).
- sigo-study/: the old-stress channel is CONSISTENT for incremental
  laws under /PROP/TYPE6 (corrects the frame-study caveat).
- objective-study/: the objective frame policy validated for
  finite-strain laws + restart pickup (bit-exact); still opt-in.
- path_audit.py: run after adding any suite script (catches the
  stale-relative-depth bug class).

## Golden baseline and suite runner

- `tests/baseline/results.txt`: strict golden values (cycles exact,
  energy/stress within 1e-4 relative, extreme mdiff within 10%)
- `tests/check_baseline.sh [--update]`: re-runs the case set and diffs;
  use `--update` ONLY after intended behaviour/interface changes
- `tests/run_all.sh`: pass/fail summary over the fast subset
  (~15-20 min); `FULL=1` adds dogbone/tet4

## Known limitations

- Only TRIDIMENSIONAL hypothesis
- Only one material per simulation (USER01, hardcoded)
- Only double precision
- External state variables: temperature only
- No orthotropic frame transport (Phase 3 TODO)
- Erosion/failure: state variables with glossary names are wired
  automatically — EquivalentPlasticStrain / EquivalentViscoplasticStrain
  (or a state variable named `p`) feed USERBUF%DPLA (native /FAIL
  models) and PLA (HEPH); `Broken` (non-zero) or `Damage` (reaches 1)
  set OFF=0, deleting the element. Laws without plastic strain get
  PLA=0/SIGY=1.E30 (HEPH recommendation).
- TETRA10 (dogbone tet10, post volumetric fix): implicit CowperSymonds
  4.7x native engine time (59.6s vs 12.6s), CSRK rk54 2.7x, agreement
  vs native 0.000% (implicit) / 1.5% (CSRK rk54); CSRK rk2 is unstable
  on tet10 (RK stage overflow at stress concentrations, NaN abort)
- Two /IMPDISP cards on the SAME node group are fragile (only one takes effect
  reliably); single-element decks should use one IMPDISP per direction with
  distinct groups, or a single combined ramp
- FUNCT data lines are fixed-format: field width errors shift columns and
  silently corrupt the ramp (symptom: no imposed motion, energies near zero)

## Crystal viscoplasticity (FiniteStrainSingleCrystal brick)

- Gallery laws using the `FiniteStrainSingleCrystal` brick
  (MericCailletaud etc.) require TWO adaptations for OpenRadioss:
  1. The brick's persistent `Fe` state variable must start at the
     identity — the engine zeroes UVAR, and a zero F is meaningless
     (det → 0 division). The interface now initialises every
     persistent variable of type DeformationGradientTensor to the
     identity at the first call (tfel 76e5749ca).
  2. The gallery's `if (f > 1.1 * K) return false;` overstress guard
     assumes quasi-static loading. Under explicit dynamics the elastic
     trial overstress far exceeds K (measured f=106 vs limit 27.5 at
     the first evaluations) and the guard rejects every Newton
     evaluation — remove it. Also relax `@Epsilon` from the gallery's
     1e-14 (absolute residual, below machine noise at MPa stress
     scales) to 1e-11 (the TFEL reference test law's value).
- Adapted law: `behaviours/MericCailletaudSingleCrystal.mfront` — runs
  to completion on the x50ts extreme deck (623 cycles).
- MTest note: for finite-strain behaviours driven by the full 3x3 F,
  ALL NINE F components must be imposed (unimposed skew components
  have no conjugate stress → singular global matrix, "null pivot").
- Debugging note: `std::cout` from the law .so segfaults inside the
  Fortran engine; use `std::fprintf(stderr, ...)` (unbuffered) for
  instrumented builds.

### Crystal test family (2026-09, see tests/crystal/README.md)

- BCC law added (`MericCailletaudBCCSingleCrystal.mfront`,
  `@SlidingSystem<1,1,1>{1,-1,0}` — the direction must lie IN the plane,
  `<111>{110}` is rejected as ill-defined). Numbered variant `...N2`
  (`@OpenRadiossMaterialNumber 2`) for multi-material libraries.
- Single-brick crystal suite (`crystal-schmid/`): FCC-vs-BCC duality
  validated to 0.1% on [001]/[111], 10% on [011]; [001] uniaxiality
  0.00% transverse. SCOPE: one brick with a rigidly translated face can
  only load along a cube axis — the [011]/[111] decks are mixed
  extension+shear states (documented in check.py); orientation-dependent
  Schmid ratios are validated on the dogbone instead.
- /PROP/TYPE6 + /SKEW/FIX WORKS for finite-strain user laws (Ismstr=10):
  the engine rotates F into the material frame (MREPLOC + MROTENSNS in
  usermat_solid.F MTN==99 branch) before the law and rotates the returned
  stress back (mrotens with transposed R). The wrapper is frame-blind and
  needs no changes. Dogbone evidence: crystal [111] vs [001] pull ratio
  1.540 vs ideal Schmid 1.5 (2.7%). Skew card: /SKEW/FIX takes Y' and Z'
  (X' = Y'xZ'); the TYPE6 card references skew_ID with REFPLANE=0/Iorth=0.
- True restart mechanics (crystal-restart/): the run number comes from
  the ENGINE DECK NAME (-i <root>_000N.rad); /RUN/<root>/<n> picks up
  <root>_<n-1>_<proc>.rst; /RERUN/<root>/<n> picks up <root>_<n>_<proc>.rst
  and takes Tstop from the .rst; a /RERUN leg produces NO cycle table and
  NO animations (output schedules restored from the .rst stop matching) —
  surface resumed trajectories through a follow-up /RUN leg. /RESTART is
  NOT a valid keyword in this build. Pickup fidelity: 0.000% stress over
  50 pre-restart frames; final stress 0.000%; energy within 4.6% (the
  /RERUN leg drifts in dt — Radioss does not restore the dt-growth
  limiter history; interface-independent).
- Threads determinism holds for the 33-slot crystal state (Fe 9 + p[12]
  + a[12] + interface F 9): -nt 1 vs -nt 4 bit-identical animations.
- Polycrystal RVE (Python Voronoi on a structured hexa grid, 8 grains,
  per-grain TYPE6 skews, FCC USER01 + BCC USER02 in ONE library):
  orientation spread 1.37 in grain flow stresses, FCC/BCC families within
  15%, mean flow 337 MPa (naive Taylor 204 — excludes rate factor,
  interaction hardening and free-surface kinematics; the former
  flow-stress open point is RESOLVED, see crystal/flow-study/:
  the naive steady-state estimate omitted hardening —
  hardening-inclusive 378-560 MPa brackets the engine's 576).
- Deck-writing gotchas added: /NODE and /FUNCT fields are 20-char; FUNCT
  data must be terminated by the next keyword card (a blank line reads as
  a (0,0) point); /GRNOD lists are packed 10/line; /PROP/TYPE6 Isolid
  line uses 10-char fields with 10-char gaps (Iframe cols 71-80).

## Orthotropic strain-based laws (Hill48)

- `behaviours/OrthotropicLinearHardeningOpenRadioss.mfront`: gallery
  OrthotropicLinearHardeningPlasticity adapted (3D hypothesis, MPa
  units). Works WITHOUT /PROP/TYPE6 — the orthotropy lives in the
  law's Hill tensor; the engine sees an isotropic element.
- Interface change (tfel): strain-based ORTHOTROPIC laws previously got
  BULKV=0, which strips the entire hydrostatic stress from the returned
  stress (PMU=0). The interface now computes the effective bulk as the
  Voigt average of the orthotropic stiffness matrix,
  K = (C11+C22+C33+2(C12+C13+C23))/9 with C = inv(S) built from
  YoungModulus1/2/3 and PoissonRatio12/23/13, and warns when those are
  absent. FIX 2026-09-04: the original formula had two sign-flipped
  cross terms (C12, C13); the generated BULKV was -44.7% off the
  reference for the ortho-law constants. Verified against a direct 3x3
  compliance inversion (172471.1 MPa for the ortho-law set).
- Interface change (tfel, 2026-09-04): NFUNC is now explicitly
  initialised to 0 in the generated lecmuser01.f (the starter passes it
  uninitialised), and the NUPARAM>MAXUPARAM error path calls ARRET(2)
  instead of returning with an overrun NUPARAM. The /MFRBULK/ COMMON
  block was removed (BULKV is a plain local). Exhausted sub-stepping in
  the C++ wrapper now terminates via the engine ARRET(2) instead of
  std::abort(). luser01.f warnings use WRITE(6,*) (IOUT does not exist
  in the engine routine).
- MTest replay validation (exact per-cycle history dumped via
  -DMFRONT_OR_DEBUG, %.17g, replayed through the python bindings):
  - MericCailletaudSingleCrystal (finite strain): 622 steps,
    max rel stress diff 4.8e-10, median 1.2e-10
  - OrthotropicLinearHardening (Hill48): 627 steps, max 4.8e-10,
    median 1.6e-10 — machine precision on both; this also exercises
    the orthotropic K_eff path and the Fe identity init.
- MTest small-strain imposed-strain names: EXX EYY EZZ EXY EXZ EYZ;
  MTest maps them to the MFront stensor components (√2 convention),
  matching the interface's DEPS/SQRT2 feeding. For small-strain
  behaviours MTest still requires Temperature to be set
  (StandardElasticity brick declares it).
