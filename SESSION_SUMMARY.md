# Session summary — OpenRadioss/MFront interface: crystal test suite + close-out

Branches: tfel `734-openradioss-finite-strain` (head `0784e0d91`),
or_test `main` (head `22dd12e`). Full `run_all.sh` green: 22/22 cases.

## 1. Crystal-plasticity test family (or_test)

Behaviours added (`behaviours/`):

| file | law | notes |
|---|---|---|
| `MericCailletaudBCCSingleCrystal.mfront` | BCC `{110}<111>` | dual of FCC (same parameters); direction must lie IN the plane (`<111>{1-10}`) |
| `MericCailletaudBCCSingleCrystalN2.mfront` | BCC | `@OpenRadiossMaterialNumber 2` for the polycrystal library |
| `MericCailletaudHCPSingleCrystal.mfront` | HCP basal+prismatic+pyramidal | 4-index `@SlipSystems`, one orbit representative per family (symmetry expansion: 3+3+6), 18 uniform interaction coefficients; numodis validates systems with the PLAIN 4-index dot product |
| `HuangSingleCrystal.mfront` | FCC power-law (gallery) | parameters as `@Parameter` defaults |
| `MericCailletaudSingleCrystalN30.mfront` | FCC n=30 | stiffer rate sensitivity for relaxation |

Test families (all green):

- `single-element/crystal-schmid/` — 10 single-brick runs. FCC/BCC
  duality 0.1% ([001]/[111]), 10% ([011]); [001] uniaxiality 0.00%;
  HCP 274 MPa, Huang 355 MPa vs FCC 576. SCOPE: rigid-face translation
  only loads along cube axes; the Schmid RATIO lives on the dogbone.
- `single-element/crystal-restart/` — TRUE `/RERUN` continuation
  (deck-name run numbers; `/RUN` pickup `<root>_<n-1>_<proc>.rst`,
  `/RERUN` `<root>_<n>_<proc>.rst`; a /RERUN leg writes no output, so
  the resumed trajectory is surfaced via a follow-up `/RUN` leg).
  Pickup fidelity 0.000% over 50 frames; final stress 0.000%; energy
  within 4.6% (dt-path drift, Radioss-internal).
- `single-element/crystal-relax/` — ramp+hold relaxation (n10/n30):
  monotone decay 11.2%/4.7%, ordering 0.42. Findings: free single
  elements RING laterally under ramp+hold (fix: `/BCS/2 011` lateral
  confinement); FUNCT blank-line termination + 20-char field gotchas.
- `single-element/crystal-robust/` — -nt 1 vs -nt 4 bit-identical.
- `crystal/dogbone-fcc/` — Gmsh tet10 dogbone, crystal [111] through
  `/PROP/TYPE6`+`/SKEW/FIX`: **Schmid ratio 1.540 vs ideal 1.5**.
- `crystal/polycrystal/` — Python Voronoi RVE, 8 grains, FCC USER01 +
  BCC USER02 in ONE library; orientation spread 1.37, families 14.7%.
- `crystal/mtest-orient/` — law-side rotation check (stress 5%, slip
  27%); confined MTest is not Schmid-comparable (documented).
- `crystal/flow-study/` — **the flow-stress open point RESOLVED**: the
  naive estimate omitted hardening (interaction row sums 26.5 →
  hardening-inclusive steady state ~378-560 MPa brackets 576);
  interface exonerated (replay 4.8e-10, no stepping transient).
- `single-element/ismstr4-investigation/` — Ismstr=4 root cause:
  JLAG=1 always (sgrtails.F:707), sforc3.F:833 reference updates, OFFG
  lifecycle, Euler-corrected DEPS; **dt decays from the first cycles**
  (1.439→1.339e-6); recommendation (explicit Ismstr in decks) now has
  its mechanism.

Baselines pinned: crystal-schmid-fcc, crystal-bcc, dogbone-fcc,
dogbone-fcc111, polycrystal (strict; deterministic).

## 2. TFEL interface work (committed 0784e0d91)

`@OpenRadiossFramePolicy objective|legacy` for orthotropic behaviours.
Empirics encoded: USERBUF%R11..R33 = material frame in global coords
under TYPE6, all zeros without it. Objective mode stores R in 9 extra
UVAR slots and re-expresses stored tensors via Q = R_new^T R_old
(single-sided two-point tensors, two-sided Kelvin strains), snapping to
identity for fixed frames. **Default = legacy** (bit-exact: ortho-law,
crystal, crystal-bcc baselines exact; dogbone 1.540): the objective
path is experimental — first validation on the ortho/LAW12 shear gate
degraded the response (both Q directions tested); the engine's DEPS
measure under the ISORTH lifecycle needs deeper study.

Also fixed in passing: the small-strain branch always emits the
EPS_ETS end-of-step strain (a restructure had dropped it from the
objective branch, feeding the wrapper an uninitialized gradient —
diagnosed via an in-place FDUMP of the generated Fortran).

## 3. Investigations with standing conclusions

- **A.3 data channels (confirmed)**: ULAWINTBUF
  (Tools/userlib_sdk/source/modules/law_userso.F) is the COMPLETE
  engine<->law channel list. No user work buffer exists for solids.
  Persistent per-element data => UVAR (starter NUVAR); model data =>
  UPARAM (starter NUPARAM from /MAT) + tables/functions. Documented in
  AGENTS.md.
- **A.4 erosion survey** (AGENTS.md, nothing wired): ~40 native
  /FAIL models; law-side Damage/Broken (OFF=0) vs /FAIL/<model>
  consuming DPLA vs native law-internal failure; guidance written.
- **mtest-replay gate bug fixed**: compare() matched 'PASS (max=...)'
  against the literal 'PASS' — the gate had been silently failing
  since the detailed output format was introduced.

## 4. Remaining work (follow-ups, none blocking)

1. **Frame-objective validation (open)**: understand the engine's
   DEPS measure under the ISORTH formulation lifecycle (tie into the
   ismstr4 findings: OFFG/SMSTR bookkeeping, sdefo3 Euler correction).
   Until then keep `legacy`; the objective path is opt-in.
2. **Ismstr=4 upstream print**: an engine-side notice when a USER99 law
   runs under auto-switching would need an upstream contribution.
3. **Hexa dogbone variant**: the original request mentioned hexas; the
   dogbone stayed tet10 (hexa realized in the polycrystal voxel grid).
   A hexa square-bar variant would complement it if wanted.
4. **Baseline hygiene**: check_baseline.sh --update still needs a run
   after any future interface change; the geometry-case entries are in
   place.
5. **Upstream**: the TFEL branch (head 0784e0d91) is ready for a PR
   against the OpenRadioss/TFEL mainline when desired.

## 5. Key deck-writing gotchas (accumulated this session)

- `/NODE` and `/FUNCT` fields are 20-char; `/FUNCT` data must be
  terminated by the next keyword card (blank line = extra (0,0) point);
  full-precision float reprs overflow 20-char fields (use %.8E).
- Restart: run number from the ENGINE DECK NAME; /RUN picks up
  `<root>_<n-1>_<proc>.rst`, /RERUN `<root>_<n>_<proc>.rst` (Tstop
  from .rst); /RESTART is not a keyword; /RERUN legs write no output.
- Free-standing single elements ring laterally under ramp+hold —
  confine laterally (`/BCS` on the top group) for hold/cyclic tests.
- metric timeouts: 280s kills the 10k-element dogbone crystal runs
  (~SIGTERM surfacing as 'User or system abort detected (CTRL-C)').
- HCP: `@SlipSystems` needs ONE orbit representative per family;
  multi-family = 18 interaction coefficients; the numodis orthogonality
  test is the plain 4-index integer dot product.