# bench

Performance comparison: native Radioss laws vs their MFront equivalents.
Identical decks except the material card; identical cycle counts (same
dt) so the engine-time ratio is the per-call cost of the law.

| case | mesh | law | native | mfront | ratio |
|---|---|---|---|---|---|
| cube10 | 1000 hexa, 1001 cyc | JCRK (rk54) vs /MAT/LAW2 | 0.44s | 2.20s | **5.0x** |
| dogbone | ~12k tet4, 1001 cyc | CowperSymonds (implicit Newton) vs /MAT/LAW44 | 2.60s | 16.67s | **6.4x** |
| dogbone | ~12k tet4, 1001 cyc | CSRK (explicit rk2) vs /MAT/LAW44 | 2.60s | 4.66s | **1.8x** |

Single thread (OMP_NUM_THREADS=1). Profile evidence (perf, dogbone
mfront run): 52.9% of engine time is the implicit law's 7x7 Newton
solver, wrappers/gb layer only ~7.7% — the cost is the integration
ALGORITHM, not the interface marshalling. Explicit RungeKutta laws
(rk2) close most of the gap: CSRK is 3.6x faster than the implicit
version, agrees with it to 0.05% (single-element shear) and tracks
native LAW44 more closely (tau_xy 468 vs 478 native; implicit 467).

Guidance: for performance-critical laws prefer explicit formulations
(RungeKutta DSL, rk2 where the rate form is not too stiff) or large
@Epsilon; exponential overstress forms (JC VP=1) are too stiff for rk2
(JCRK2 NaN'd at cycle 2 — caught by the interface NaN check) and need
rk54. Re-run with `./bench.sh`.
