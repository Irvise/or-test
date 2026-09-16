# sigo-study — the old-stress channel (USERBUF%SIGO) for incremental laws

Question (A1): the frame-study dump suggested `USERBUF%SIGO` (the
engine's SIGL local-stress buffer) is not simply the law's previous
returned stress — its diagonals appeared shifted by ~-sxz. Incremental
laws (RungeKutta/Implicit families) integrate from exactly this
channel: is it usable under a rotating `/PROP/TYPE6` frame?

## Experiment

`OrthoHookeIncremental.mfront` — the OrthoHooke law with ONE line
changed: `sig = sig + K*deto` (advance the engine-provided old stress)
instead of `sig = K*etr` (recompute from the total strain). Both laws
run the ortho/LAW12 shear deck (Ismstr=1, ISORTH=1, frame rotating
0 -> -14 deg over gamma=0.6, 978 cycles):

| law | final SXX | energy | cycles |
|---|---|---|---|
| OrthoHooke (total strain) | 5824.37 | 1.230e6 | 978 |
| OrthoHookeIncremental (SIGO-driven) | 5824.37 | 1.230e6 | 978 |

**Per-frame stress difference: 0.000% over all 10 frames.**

## Conclusion

The old-stress channel is CONSISTENT for incremental laws on the
rotating-frame ISORTH path: the SIGO-driven accumulation reproduces
the total-strain formulation exactly. The frame-study's "shifted
SIGO" observation was a red herring (the SIGL buffer reflects the
engine's own bookkeeping state at dump time, not an inconsistency a
law accumulates). The earlier guidance "do not use incremental
behaviours with /PROP/TYPE6 under finite rotation" is RELAXED:
incremental laws may use the old-stress channel; note that the
rotating-frame response itself still deviates from the native LAW12
(the frame-study conclusion — a measure problem, not a SIGO problem).

## Files

- `inc_*.rad` / `mf_*.rad` — the shear deck pair (copies of the
  ortho/ LAW12-gate deck)
- `run.sh` — rerun both sides and gate on the per-frame agreement

Usage: `./run.sh` (after `gen` nothing — decks are committed).
