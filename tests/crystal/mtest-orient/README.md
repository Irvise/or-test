# mtest-orient — law-side crystal-rotation check (MTest, generic interface)

Runs the FCC finite-strain crystal law through MTest under the CONFINED
loading path that converges robustly (FXX=FYY=1 imposed, FZZ smoothstep
ramp to 1.02 over 0.3 ms + hold; see ../single-element/crystal-relax/
README.md for why other configurations do not converge with these stiff
parameters). Two orientations:

- [001]: crystal axes == global axes
- [111]: crystal rotated so crystal [111] points along the loading axis
  (rotation R with column 3 = (1,1,1)/sqrt3; the imposed F is R Fc R^T)

## What it gates

With the isotropic elastic constants used by the law, EVERY difference
between the two orientations comes from the rotated slip-system
projections — i.e. this validates the crystal-rotation machinery of the
sliding-system brick itself:

- SZZ differs by 5% (3609.5 vs 3430.3 MPa)
- total accumulated viscoplastic slip differs by 27%
  (0.0298 vs 0.0379 — different systems activate under the rotated
  confinement)

## SCOPE (read before changing the gates)

The quantitative Schmid ratio CANNOT be gated here:

- confined (uniaxial-strain) kinematics: the deviatoric stress state is
  not uniaxial tension, so the tau = m*sigma projection argument does
  not hold and the slip distribution across the 12 systems changes
  completely (measured: [111] accumulates MORE total slip here, while it
  is the HARDER orientation in uniaxial tension)
- unconfined (uniaxial-stress) MTest paths with the finite-strain brick
  and these parameters do not converge robustly (Newton stalls at
  residual ~1e-16 for 1000 iterations at the first increment — likely an
  MTest convergence-criterion stall, not a law failure)

The Schmid ratio validation therefore lives on the Radioss side:
../dogbone-fcc (unconfined gauge section through /PROP/TYPE6+/SKEW,
ratio 1.540 vs ideal 1.5). The dogbone runs are deterministic and
baseline-pinned.

## Gotchas encoded in mtest_orient.py

- MTest output columns: 13 = SZZ; 38-49 = EquivalentViscoplasticSlip
  (p, all non-negative); 50-61 = BackStrain. PlasticSlip[0..11]
  (columns 17-28) are NOT p.
- the imposed-evolution times list must pair 1:1 with the F values
  (an off-by-one zip produced a degenerate "resolution from 0 to 0"
  that looped forever)
- setImposedStress only accepts SXX SYY SZZ SXY SXZ SYZ (no SYX/SZX/SZY)
