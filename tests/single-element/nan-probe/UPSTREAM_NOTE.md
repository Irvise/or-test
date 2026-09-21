# Upstream contribution draft: engine error-exit segfault under OpenMP

## Symptom

When a user-law integration fails inside the OpenRadioss ENGINE while
running with `-nt > 1`, the engine's own error-exit path segfaults
instead of terminating cleanly. Two consequences:

1. the engine's listing file (engine.log / `<root>_0001.out`) is left
   UNFLUSHED and truncated — any diagnostic written to it before the
   abort (our NaN/integration-failure messages) is lost, breaking
   scriptable gates that grep the listing;
2. the shell-level exit code becomes 139 (SIGSEGV) rather than the
   clean nonzero error exit.

The wrapper's detection itself is thread-independent: the NaN /
integration-failure diagnostic fires identically under `-nt 1` and
`-nt 8` (verified on the single-brick NaN-probe deck).

## Reproduction

Deck pair: `tests/single-element/nan-probe/` in the MFront test suite
repo (NaNProbe.mfront — a law returning NaN stress above a strain
threshold — driven through the OpenRadioss interface).

- `-nt 1`: clean error termination; the listing contains the full
  "MFront/OpenRadioss error: NaN in stress component 1 element 1 at
  cycle 1" block and the MESSAGE ID footer.
- `-nt 8`: the same diagnostic fires (visible on the console when not
  redirected), then:
  "Segmentation Violation" + TRACE BACK + core dump; the redirected
  listing is EMPTY (buffered output lost at the abort).

## Suspected mechanism

The error-termination path (`ARRET`-family / the message machinery)
is not OpenMP-thread-safe when invoked from inside the element loop's
parallel region (the user-law integration runs per element within the
threaded material loop). The abort from a worker thread races the
buffered I/O flush and the MPI/message teardown.

## Suggested fix directions

- make the error-exit path thread-safe (flush + abort from the master
  thread only), or
- at minimum flush the listing before the abort so diagnostics
  survive.

## Workaround (test suite)

Abort-expecting gates run pinned to `-nt 1` (documented in
tests/run_metric.sh); the physics is thread-independent.
