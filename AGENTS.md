# OpenRadioss / MFront Interface — Test Suite

This directory contains tests for the MFront → OpenRadioss user material
law interface (branch `734-openradioss-interface-shear-fix` and
descendants).

## Quick start

```bash
# Run a single test (behaviour + decks must be in the test dir)
../../run_test.sh ../../behaviours/CowperSymondsPlasticity.mfront \
  mfront_0000.rad mfront_0001.rad .

# Run all single-element tests
for d in single-element/*/; do
  echo "=== $d ==="
  (cd "$d" && ../../run_test.sh \
    ../../behaviours/$(basename $d).mfront \
    mfront_0000.rad mfront_0001.rad .) || echo "FAILED"
done
```

## Directory layout

```
behaviours/           MFront behaviour files (shared across tests)
  ElasticTest.mfront              — isotropic linear elasticity (regression)
  CowperSymondsPlasticity.mfront  — von Mises + Cowper-Symonds rate (LAW44 equiv.)
  JohnsonCookPlasticity.mfront    — von Mises + Johnson-Cook rate (LAW2 equiv.)
  JCRK.mfront                     — same as above, RungeKutta DSL (no Newton)
  GeneralizedMaxwell.mfront       — generalized Maxwell viscoelasticity
  Ogden.mfront                    — Ogden hyperelasticity (finite strain)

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
| /MAT/USER01 needs ≥1 param | Even for NUPARAM=0 laws (hm_reader quirk) |
| TETRA10 ITET10=1000 | Default tet10 formulation; USERBUF may need cycle-0 guard |

## Building and running

```bash
# Prerequisites (one-time)
export OPENRADIOSS_PATH=/path/to/OpenRadioss
export RAD_USERLIB_SDK_PATH=$OPENRADIOSS_PATH/Tools/userlib_sdk/userlib_sdk
export RAD_USERLIB_ARCH=linux64_gfortran
export FC=gfortran

# Build MFront (with the OpenRadioss interface)
cd /path/to/tfel-build && make mfront -j$(nproc)

# Run a test
cd tests/single-element/law44-shear
../../run_test.sh ../../behaviours/CowperSymondsPlasticity.mfront \
  mfront_0000.rad mfront_0001.rad .
```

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

## Robustness / failure-mode test results

| Test | Result |
|---|---|
| NaN in stress (NaNProbe.mfront) | Wrapper detects NaN, aborts with element/cycle diagnostics (added to interface after this probe exposed silent propagation) |
| RK divergence (stiff viscoplasticity, dp0 >> dt) | Wrapper aborts cleanly with DivergenceException + state dump (dt, rdt, strain/stress) |
| Implicit vs RK head-to-head (implicit-vs-rk/) | Implicit Newton survives stiff viscoplastic ODEs (dp0=5e4-5e5 /s) where explicit rk2 diverges; at dp0=1.0 both agree exactly |
| Rate sweep (rates/, 5e2-5e5 /s) | mfront vs native identical at all rates; rate factor clearly visible (sigma_z 8.7 vs 77 GPa) |
| Cyclic load-unload-reload (cyclic/) | per-frame stress agreement ~0.02% typical, ~0.3% at sign reversals (near-zero denominators) |
| Restart (restart/) | 2-phase run with automatic .rst pickup == single-shot run (identical energy+stress) |
| Thread determinism (threads/) | -nt 1 vs -nt 4: bit-identical animation files |
| Erosion (erosion/) | Native LAW44 carries built-in failure (EPS_max/ETA1/ETA2) and can erode; /MAT/USER01 has NO failure fields - user laws cannot signal erosion (Phase 4 TODO). Note: could not trigger erosion with a single fully-confined element. |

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
- TETRA10 with fine meshes is computationally expensive due to sub-stepping
- Two /IMPDISP cards on the SAME node group are fragile (only one takes effect
  reliably); single-element decks should use one IMPDISP per direction with
  distinct groups, or a single combined ramp
- FUNCT data lines are fixed-format: field width errors shift columns and
  silently corrupt the ramp (symptom: no imposed motion, energies near zero)
