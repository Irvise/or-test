# interface-regressions

Regression tests for interface fixes that are not covered by the
native-parity decks:

- `BULKV <= 0` (missing/invalid orthotropic constants) disables the
  native pressure replacement. The same deck is run with `native` and
  `behaviour` policies; both must produce identical metrics, proving the
  native policy did not strip the law's pressure.
- `SIGY = 1e30` is emitted for an elastoplastic law without a
  `YieldStrength` state variable, while `FullWiring` still copies the
  state-variable value.
- Generated code contains the `BULKV > 0` guard, the `error_msg` clears,
  and the capped sub-step count.
- `FPSCHK`/`TEMPCHK` are `SAVE`d and are not re-initialised on every
  call: the FPS-empty abort appears once, and the temperature warning
  appears once.
- A behaviour that always proposes a tiny `rdt` terminates cleanly
  through the sub-stepping-exhaustion `ARRET(2)` path, without a
  segfault. The run is pinned to one thread because the engine's error
  exit path is not safe under OpenMP.

Usage:

```bash
tests/single-element/interface-regressions/run.sh
```

The script sources `tests/lib/env.sh` and needs `MFRONT_BIN`, the solver,
and the user-library SDK.
