# damage36 — native /MAT/LAW36 vs the MFront Law36Twin on the dogbone

A full comparison of a **native Radioss damage-plasticity law** against
its **MFront twin** in a complex setup: the 12k-element tet4 dogbone
(the thin gauge section gives a strain gradient, so the erosion is
progressive), pulled quasi-statically.

## The twin (`../../behaviours/Law36Twin.mfront`)

Matches native LAW36 (PLAS_TAB) in its rate-less damage configuration:

- von Mises plasticity, closed-form hardening A=180, B=450, n=0.5
  (the native /FUNCT table sampled from the same function; the twin
  uses the closed form — the native's piecewise-linear interpolation of
  a dense table matches to <0.1%);
- the yield degraded linearly by the **largest principal total strain**
  between et1=0.015 and et2=0.04 — the native FAIL factor of sigeps36
  (Eps_t/Eps_m), implemented with the exact cubic eigen-solve (the
  deviatoric invariants + 3 Newton iterations from 1.75·epst, with the
  native's trivial-strain skip);
- erosion when the accumulated plastic strain exceeds ppmax=0.03 (the
  native Eps_p_max), through the `Broken` glossary (the interface
  deletes at Broken≠0);
- the stiffness INTENTIONALLY not degraded: LAW36 degrades only the
  yield. A true damage model (the brick's IsotropicDamage) degrades the
  elastic modulus too — measured: the deformation then localises into a
  softening band, the erosion stops early (32 vs 111 elements) and the
  comparison diverges. Yield-only degradation reproduces the native
  erosion extent.

## Results

| metric | native LAW36 | MFront twin |
|---|---|---|
| cycles | 10001 | 10001 |
| eroded elements | 50 | **50 (identical)** |
| gauge stress, frames 3-11 | 187.7 → 227.7 MPa | 189 → 228.4 MPa (<0.7%) |

Gates (check.py): identical cycles, identical erosion counts, the
mid-gauge stress within 2% per frame. **PASSED.**

### Erosion-timing nuance

The deletion MECHANISMS differ in timing by design: the native LAW36
decays OFF multiplicatively (`OFF *= 0.8` per cycle once PLA > Eps_p_max
— ~13 cycles from crossing to removal), while the twin's Broken wiring
deletes IMMEDIATELY (one cycle after p crosses ppmax, the twin's
erosion trigger being start-of-step). The final counts converge (the
quasi-static pull gives every gauge element time to cross), but the
per-element removal times differ by up to ~10 cycles — visible as a
slight erosion-front phase shift between the runs (the first native
erosion appears ~2% of the pull later than the twin's). The identical
final counts and the <0.74% stress agreement show the difference is
timing-only, not behavioural.

## Lessons (native-card and law-design)

1. **The LAW36 card layout** (from qa-tests/miniqa/ACCELEROMETRES): the
   third card has SIX fields (N_funct, F_smooth, C_hard, F_cut, Eps_f,
   **VP**) and the fourth has FIVE (fct_IDp, Fscale, **Fct_IDE, EInf,
   CE**) — omitting VP/Fct_IDE/EInf/CE shifts every downstream UPARAM
   (the softening thresholds, the bulk modulus) with garbage results.
   The rate curves (func_ID1..5 at Eps_dot_j) are the yield curves at
   each rate; fct_IDp=0 disables the extra hardening function. With
   N_funct=1 the single "rate curve" must be a REAL yield curve (the
   static curve itself at Eps_dot=0) — a dummy flat curve makes the
   native stress rate-extrapolate wildly (1252 MPa observed).
2. **Newton structure for softening plasticity** (learned the hard way):
   - the plastic-loading activation MUST be frozen from the trial state
     in `@InitLocalVariables` — a gate on the iterating `seq > rp`
     flips during the Newton and diverges; an always-assembled residual
     is unsatisfiable at elastic states (fp<0 forever, dp drifts
     negative);
   - `p^(n-1)` with n=0.5 is singular at p=0: floor p_ at 1e-13 with a
     **plain real** — a `stress(...)`-typed floor drags TFEL's quantity
     system into `pow` and corrupts the units;
   - the erosion trigger must NOT read `p+dp` (a Newton unknown): a
     threshold crossing during the Newton flips the damage target
     discontinuously; use the start-of-step p (the erosion fires one
     step late — the native's OFF*=0.8 decay is also multi-cycle);
   - a fully-softened yield (fail=0) is degenerate for ANY Newton: keep
     the softening band open (et2 above the strain at the erosion
     threshold) so erosion removes elements before full softening;
   - the cubic eigen-solve needs the zero-strain skip (0/0 at the
     trivial state), as the native's `IF(EPST+EPST < EPSR1DAV) CYCLE`.
3. The free-standing tet4 dogbone RINGS under fast pulls (see
   ../crystal-relax): the comparison needs the quasi-static 10 ms pull.

## Files

- `law36_000{0,1}.rad` — the native deck pair (/MAT/LAW36 + /FUNCT
  curves; the mesh/groups included from ../../dogbone/tet4/, the pull
  funct LOCAL (groups.rad, 3 mm / 10 ms))
- `twin_000{0,1}.rad` — the twin deck pair (/MAT/USER01)
- `Law36TwinGeneric.mfront` — the generic-interface variant (for any
  future MTest gate; the @Interface OpenRadioss + generic codegen
  collide)
- `check.py`, `run.sh`

Usage: `./run.sh` (~10 min at 8 threads; two 12k-element 10k-cycle runs)
