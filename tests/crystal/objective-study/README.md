# objective-study — `@OpenRadiossFramePolicy objective` finite-strain coverage (A2)

Covers the previously untested objective-mode paths for FINITE-STRAIN
laws (the frame-study closed the small-strain ISORTH question):

1. **objective vs legacy, rotating frame**: the crystal law (finite
   strain, Ismstr=10) with `@OpenRadiossFramePolicy objective` vs the
   default legacy build, on `/PROP/TYPE6` + confined tension+shear
   (rotating element frame), 623 cycles.
   **Result: 0.000% per-frame stress difference** — the objective
   transforms are observationally a no-op for this law/deck family
   (the hexbar ax111 deck reproduces its baseline bit-exactly too).
2. **restart pickup**: the frame R lives in extra UVAR slots; a split
   run (Tstop 5e-4, then `/RUN objs2/2`) reproduces the single-shot
   trajectory **bit-exactly** (0.00e+00 worst matched-time stress
   difference across ALL frames, including the post-restart half) —
   the R slot pickup through the restart machinery is correct. Frames
   are matched by TIME, not index (the restarted run restarts its
   frame counter and appends one extra final frame).

The decks: `objs_*.rad` (single brick, /PROP/TYPE6, Ismstr=10,
confined tension+shear — the crystal deck with the property swapped),
`objs2_*.rad` (the split-leg variants). The objective law variant is
`MericCailletaudSingleCrystalObj.mfront` (the reference law + the
policy keyword).

Verdict: the `objective` policy is FUNCTIONAL for finite-strain laws
(runs, restarts, no deviations from legacy on the tested decks); it
stays opt-in-experimental pending a deck family where the transforms
actually change the answer (the ISORTH small-strain question remains
closed — see ../../single-element/ortho/frame-study/).

Usage: `./run.sh`
