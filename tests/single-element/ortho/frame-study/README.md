# frame-study — DEPS-measure dissection for the ISORTH path (Phase 1)

## Setup

- `nat12_0000/0001.rad` — the native LAW12 twin (the committed
  `native_ortho_*.rad` decks are LAW44 and unrelated to the README
  claim). Same 9 constants, same geometry/BCs/PROP, purely elastic
  (yield stresses 1.E30). **Native last-frame global stress: SXX=16999
  (frame A010) / 20703 (frame A011).**
- `instrument.py` patches the generated `luser01.f` with a per-call
  dump (`wk/frame_dump.dat`, 977 calls): NCYCLE, dt, USERBUF R11..R33,
  DEPS(6), engine ES(6), strain rate EPSP(6), SIGO(6), the wrapper's
  accumulated ACC_EPS(6, Kelvin) and the returned SIG_ETS(6, Kelvin).
- `rebuild_and_run.sh` rebuilds the patched library and reruns.
- `analysis.py` — the candidate-accumulation comparison.

## Established facts (Ismstr=1, ISORTH=1, /PROP/TYPE6 ORTH=1)

1. **The frame R rotates with the element** (MREPLOC from the current
   geometry): theta(Y) 0 -> 14.04 deg over gamma=0..0.6. R is
   local->global (columns = material axes in global coords), verified
   against `mreploc.F` and `mrotens.F` (E_l = R^T E_g R).
2. **The DEPS shear increment tracks the current-local projection** of
   the global shear rate: deps_zx declines 6.14e-4 -> 4.34e-4 as the
   frame rotates (un-rotation residual 4.3%). The normal components do
   NOT match the projection (deps_xx ~ 2x the projected value): the
   ISORTH measure carries formulation-lifecycle artifacts beyond the
   frame rotation (reference-config updates under JLAG=1).
3. **The engine's own accumulated ES = the raw sum of the local
   increments** — identical to the interface's legacy accumulation to
   1e-5. It is NOT a clean objective measure the interface could adopt.
4. The law is self-consistent: the returned sigma = A * acc matches the
   dumped SIG_ETS (sxz: 3768 predicted vs 3771 observed).
5. SIGO (USERBUF%SIGO = SIGL) is NOT the law's previous returned
   stress: the diagonals are shifted by ~-sxz relative to it — the
   engine's local-stress buffer has its own bookkeeping (unused by
   total-strain laws, but relevant for incremental ones).

## Candidate accumulations at gamma=0.6, theta_end=14.04 deg

Accumulated local strain (engine order XX YY ZZ XY YZ ZX):

| recipe | acc |
|---|---|
| legacy (raw sum, current default) | [0.1635, 0, -0.0749, 0, 0, 0.5327] |
| A (Q E Q^T + deps; current TFEL objective) | [0.2223, 0, -0.1338, 0, 0, 0.4792] |
| B (Q^T E Q + deps) | [0.1007, 0, -0.0122, 0, 0, 0.5470] |
| TRUE projection R_end^T eps_g R_end | [0.1412, 0, -0.1412, 0, 0, 0.5292] |
| engine ES | [0.1635, 0, -0.0749, 0, 0, 0.5333] |

The candidate machinery is mathematically correct (the iterated Q
product telescopes to R_end^T (. ) R_end), but **none of the recipes
reproduces the native response**: the native local stress
(R_end^T S_native R_end) = diag(19826, 4978, 6675) with sxy=+1493,
sxz=-3509, syz=+5970 — components (XY/YZ shear of either sign) that no
accumulation of the exposed DEPS channel can produce. The native
LAW12's internal orthotropic measure under the rotating MREPLOC frame
is simply not exposed to user laws.

## Conclusion (Phase 1, definitive)

The ISORTH (Ismstr=1) small-strain path hands user laws a DEPS whose
measure is the current-local projection of the global small-strain
rate PLUS lifecycle artifacts, and the native ground truth is not
reconstructible from the exposed channels. Therefore:

- `@OpenRadiossFramePolicy objective` stays **opt-in-experimental**;
  `legacy` remains the default (bit-exact with all baselines).
- The ortho guidance stands: for orthotropic MFront laws under finite
  rotation, put the orthotropy inside the law (Hill-type anisotropy in
  the global frame, see ortho-law/) or keep the element frame fixed.
- Follow-up (upstream): the native LAW12 measure under /PROP/TYPE6
  (SIGL/S8UPD11T12 bookkeeping) would need engine-side documentation;
  out of scope for the interface.

## Files

- `nat12_*.rad` — the LAW12 native twin decks (elastic, same constants)
- `instrument.py`, `rebuild_and_run.sh`, `env.sh` — the dump tooling
- `wk/` — the instrumented legacy run (frame_dump.dat, 977 calls)
- `analysis.py` — the candidate comparison (this README's tables)