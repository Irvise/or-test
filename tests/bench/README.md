# bench

Performance comparison: native Radioss laws vs their MFront equivalents.
Identical decks except the material card; identical cycle counts (same
dt) so the engine-time ratio is the per-call cost of the law.

| case | mesh | law | native | mfront | ratio |
|---|---|---|---|---|---|
| cube10 | 1000 hexa, 1001 cyc | JCRK (rk54) vs /MAT/LAW2 | 0.44s | 2.20s | **5.0x** |
| dogbone | ~12k tet4, 1001 cyc | CowperSymonds (implicit Newton) vs /MAT/LAW44 | 2.60s | 16.67s | **6.4x** |
| dogbone | ~12k tet4, 1001 cyc | CSRK (explicit rk2) vs /MAT/LAW44 | 2.60s | 4.66s | **1.8x** |
| dogbone | ~12k tet4, 1001 cyc | CSRK (explicit rk54) vs /MAT/LAW44 | 2.60s | 8.84s | **3.4x** |
| dogbone | ~12k tet4, 1001 cyc | CSNative (closed-form, Default DSL) vs /MAT/LAW44 | 2.60s | 3.63s | **1.4x** |

### Damage-law datapoint (2026-09, damage36 dogbone)

| case | native | mfront | ratio |
|---|---|---|---|
| dogbone 12k tet4, 10001 cyc, 8 threads | /MAT/LAW36 4.14s | Law36Twin (Implicit softening) 10.57s | **2.6x** |

The twin's ratio sits between the closed-form CSNative (1.4x) and the
implicit Newton CS (6.4x): the residual-based return with the
principal-strain FAIL factor adds Newton cost over the closed form,
but the frozen activation gate keeps it far from the full implicit
iteration count.

### Thread scaling (2026-09, 16-core host)

| case | 1 thread | 8 threads | speedup |
|---|---|---|---|
| cube10 mfront (ENGINE runtime) | 2.20s | 0.55s | 4.0x |
| dogbone mfront (implicit) | 16.60s | 2.53s | 6.6x |
| dogbone csrk (explicit rk2) | 8.19s | 1.42s | 5.8x |

Run with `OMP_NUM_THREADS=8 ./bench.sh`. The suite default is 8
threads (verified bit-exact against the pinned baselines).

Single thread (OMP_NUM_THREADS=1). Profile evidence (perf, dogbone
mfront run): 52.9% of engine time is the implicit law's 7x7 Newton
solver, wrappers/gb layer only ~7.7% — the cost is the integration
ALGORITHM, not the interface marshalling. Explicit RungeKutta laws
(rk2) close most of the gap: CSRK is 3.6x faster than the implicit
version, agrees with it to 0.05% (single-element shear) and tracks
native LAW44 more closely (tau_xy 468 vs 478 native; implicit 467).

Guidance: for performance-critical laws prefer explicit formulations
(RungeKutta DSL) or large @Epsilon. rk2 works for polynomial overstress
forms (CS) but is unstable for exponential ones (JC VP=1 NaN'd — caught
by the interface NaN check; rk54 required). rk54 CS: 3.4x native on
tet4. CSRK now defaults to rk54 after tet10 stage-overflow NaNs (caught
by the interface NaN check).

TETRA10 re-benchmark (post volumetric fix, dogbone tet10 ~12k TETRA10,
1001 cycles): native LAW44 12.6s; CowperSymonds implicit 59.6s (4.7x);
CSRK rk54 33.5s (2.7x); CSNative closed-form 16.5s (1.3x) — agreement
vs native: implicit 0.000% energy, CSNative 0.8% (probe stress 3.3%).

Restart continuity (single-element/restart/run_restart.sh): restarted
runs are bit-identical to single-shot for BOTH mfront (JCRK) and native
(LAW2) — final energy diff 0.00e+00%, stress 0.00e+00%, resumed cycle
counts match (695 = 348+347). The volumetric-adjustment state in UVAR
persists through the .rst.
