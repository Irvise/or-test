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
