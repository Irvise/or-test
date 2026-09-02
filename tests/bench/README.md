# bench

Performance comparison: native Radioss laws vs their MFront equivalents.
Identical decks except the material card; identical cycle counts (same
dt) so the engine-time ratio is the per-call cost of the law.

| case | mesh | law pair | native | mfront | ratio |
|---|---|---|---|---|---|
| cube10 | 1000 hexa bricks, 1001 cycles | JCRK vs /MAT/LAW2 | 0.46s | 2.29s | **5.0x** |
| dogbone | ~12k tet4, 1001 cycles | CowperSymonds vs /MAT/LAW44 | 2.74s | 17.30s | **6.3x** |

Measured on the reference workstation (single thread, OMP_NUM_THREADS=1).
MFront user laws cost ~5-6x the equivalent native law in engine time:
per-element state marshalling (UVAR/stress/strain copies through the C
wrapper) plus the generic-behaviour dispatch, vs native's inlined
vectorized block Fortran. Starter time is unaffected.

Re-run with `./bench.sh` (requires the cube decks generated once via
gmsh; the dogbone decks are the existing dogbone/tet4 pair).
