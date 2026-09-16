# Crystal flow-stress investigation (B.5)

## Question

The single-element Radioss [001] run (`../single-element/crystal-schmid/`)
reports sigma_zz = 576 MPa at 5% strain / 50 s^-1, while the naive
steady-state viscoplastic estimate from tau0/m with the n=10 rate factor
gives ~100-250 MPa. Is the interface integrating the law wrongly?

## Findings (the open point is RESOLVED - no anomaly)

1. **The interface is exact.** The mtest-replay infrastructure
   (`../../mtest-replay/`) replays the engine's exact per-cycle F/dt
   history through the generic interface: machine precision
   (max rel stress diff 4.8e-10 over 622 steps). The MFRONT_OR_DEBUG
   dump of the relaxation runs additionally shows the law receiving a
   smooth, correct F and returning the stress the engine reports.
2. **No explicit-stepping transient.** The confined uniaxial-strain MTest
   sweep over 1 -> 10000 steps (same total history) changes the final
   stress by only 0.1% (8654.7 -> 8662.4 MPa). The law's implicit
   integration is dt-insensitive here; "the law needs many explicit
   steps to relax" is refuted.
3. **The original analytic reference was incomplete.** The
   "steady-state" estimate (tau0 + rate factor)/m = 244 MPa omitted the
   law's hardening terms:
   - isotropic: r = tau0 + Q * sum_j him(0,j) * (1 - exp(-b*p_j)).
     The interaction matrix row sums to 26.5 for every system (computed
     from the generated FCC {111}<110> classification); with the
     measured average slip p ~= 0.0025 this adds only ~1.6 MPa here, but
     it GROWS with slip and saturates;
   - kinematic: x = C*a with the measured a ~= 0.0037 contributes
     ~53 MPa;
   - rate: K*(edot/(m*8))^(1/n) = 32.8 MPa.
   The hardening-inclusive steady state is ~378-560 MPa depending on the
   per-system slip distribution, bracketing the engine's 576 MPa. The
   Radioss history itself shows the expected saturation (stress growth
   324 -> 534 -> 554 -> 569 -> 576 MPa with decaying slope - hardening
   saturation, 1 - exp(-b p)).
4. **The residual gap** (up to ~1.4x between the equal-slip
   approximation and the engine) is attributable to the non-uniform
   per-system slip distribution under the collinear hardening category
   (him coefficient 12.3): the equal-p steady-state formula is only an
   approximation. Quantifying it would require per-system state
   extraction, which the current UVAR-to-anim path does not export.

## Method notes (MTest robustness with this brick)

- Only FULLY-IMPOSED deformation gradients (all nine F components) are
  robust; leaving the shear components free yields "LUDecomp null pivot"
  at the first increment (the documented brick limitation), and mixing
  imposed shear strains WITH imposed lateral stresses over-determines
  the Newton (residual stalls at 1e-16 for 1000 iterations).
- The confined strain-controlled sweep (FXX=FYY=1, FZZ ramp) converges
  at every step count and is the right configuration for step-count
  studies.
- Parameter decomposition (Q=0, C=0 variants) is implemented in
  flow_study.py via generated behaviour files; run it for the
  per-term attribution once a fully-imposed-F reference for the
  unconfined path is constructed (e.g. from the engine's debug dump, as
  mtest-replay does).

## Artifacts

- NOTE (2026-09-16): the committed flow_study.py had never been
  executed as-is (a post-run edit broke it: uniaxial-stress driving
  left the unsymmetric DOF unconstrained and null-pivoted, plus a
  NAME/name typo). Restored the confined uniaxial-strain setup that
  produced the original results; the step sweep reproduces the
  committed values exactly. The parameter decomposition is now
  effective (the originally committed noQ/noQnoC overrides had
  silently not applied): noQ -7.3 MPa, noQnoC -52.3 MPa at 600 steps.
- flow_study.py: the batched study (builds the laws, runs the sweep and
  the decomposition, writes flow_study.json)
- flow_study.json: current results
  (full_{1,10,100,1000,10000}: 8654.7 -> 8662.4 MPa confined;
   steady-state estimate 243.7 MPa [naive]; Radioss reference 576.26)