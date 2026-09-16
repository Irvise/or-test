# MTest replay validation

Validates the OpenRadioss law path against MTest by replaying the
exact per-cycle gradient history the engine fed the law.

1. Build the law library with -DMFRONT_OR_DEBUG (the C++ wrapper dumps
   every law call with %.17g precision to stderr).
2. Run the single-element deck; parse the MFRONTDBG blocks from the
   engine log, chaining accepted calls through internal-state-variable
   continuity.
3. Replay the same gradient sequence in MTest (python bindings) with
   the same law built via the generic interface.
4. Compare the stress history: both laws agree to <1e-9 relative
   (machine precision).

## Law-family extension (2026-09, B1)

The replay now covers the whole crystal family: FCC crystal, olh,
**BCC, HCP and Huang**. New committed tooling:

- `capture.sh <law.mfront> <starter> <engine> <out.json>`: builds the
  law, recompiles the generated wrapper with -DMFRONT_OR_DEBUG, reruns
  the engine and parses the dumps into a per-call timeline
  (`parse_debug.py`). Must run in a directory containing the decks
  (e.g. a copy of a crystal-schmid case).
- `parse_debug.py`: chains accepted law calls through internal-state
  continuity (exact %.17g chaining; the TFEL debug dump prints isvs at
  %.17g since 2026-09). Sub-step segments are kept: the wrapper chains
  e0/sig0/isv0 between sub-steps, so the recorded segments reproduce
  the engine trajectory exactly. The engine's sub-stepped segments are
  flagged `sub=1`.
- `replay.py`: generic replay (env GENERIC_LIB + BEHAVIOUR_NAME,
  argv timeline out) — works for any finite-strain crystal-family law.

Gate results: crystal 4.8e-10, olh 4.8e-10, hcp 4.9e-10 (machine
precision); bcc 3.65e-8 (one outlier at the transition into
sub-stepping, median 3.4e-10); huang 6.7e-3 worst-case per component —
the huang_001 deck RINGS through a stiff stress reversal there (the
engine's own explicit response oscillates 58k -> 8.7k -> -4.1k MPa);
the replay tracks the same trajectory to <=0.05% of the local swing and
matches at 1e-10 on every other segment. Per-law tolerances in
check_replay.sh document this.
