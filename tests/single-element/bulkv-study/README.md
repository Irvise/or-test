# bulkv-study — the orthotropic effective bulk modulus (A4)

The OpenRadioss interface computes an "effective bulk modulus" (BULKV)
for orthotropic behaviours, used by the opt-in
`@OpenRadiossVolumetricCorrection native` policy (the density-based
pressure replacement). It was a **Voigt average of the stiffness
matrix** — known to overestimate K for anisotropic materials.

## Measurement (extreme anisotropy: E = 70000/4000/400, nu = 0.3,
G = 2000 — a 175:1 ratio)

| quantity | value |
|---|---|
| K_exact = 1/(S11+S22+S33+2(S12+S13+S23)) | **385.04 MPa** |
| former BULKV (Voigt average) | 8662.3 MPa (22.5x K_exact) |
| fixed BULKV (exact formula, dumped from the wrapper) | **385.0385 MPa** ✓ |

## The fix (tfel, mfront/src/OpenRadiossInterface.cxx)

BULKV = 1/(S11+S22+S33+2(S12+S13+S23)) — computed from the same
compliance entries the wrapper already assembles. No baseline impact
for laws that do not enable the correction (BULKV is computed but
unused; the crystal-family baselines are unchanged).

## Additional finding: the `native` correction policy assumes
near-isotropic compressibility

A hydrostatic-compression deck with the correction enabled and the
extreme-anisotropy law goes UNSTABLE (negative I-ENERGY at ~cycle 100):
the density-based pressure replacement (with the exact K = 385, far
softer than the material's stiffest column response C11 ~ 70 GPa)
breaks energy consistency for strongly anisotropic compressibility.
The `native` policy remains suitable for near-isotropic laws; for
strongly anisotropic behaviours use the `behaviour` policy (the law's
own hydrostatics) or no correction. Out of interface scope to fix
(the engine's AMU-based bookkeeping is what it is).

## Files

- `bulkv_*.rad` — the hydrostatic single-brick deck (10% compression
  per axis)
- `rebuild.sh` — rebuild + rerun for the instrumented BULKV dump
- the OrthoHookeBulkv.mfront variant (with `native` correction) is
  generated in `../../behaviours/` for the instability experiment
