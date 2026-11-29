# interface-contract

Generation-only negative tests for the OpenRadioss interface. These do
not run the solver, so they are cheap and isolate the validation rules in
`mfront/src/OpenRadiossInterface.cxx`.

Covered:

- valid minimal behaviour;
- extra external state variable (only temperature is supported);
- non-tridimensional modelling hypothesis;
- missing elastic data for `STIFINT`/`SOUNDSP`;
- invalid `@OpenRadiossVolumetricCorrection`;
- invalid `@OpenRadiossFramePolicy`;
- `@OpenRadiossMaterialNumber` outside `[1:99]` and non-integer values;
- two-digit material numbers (99);
- a keyword restricted to another interface;
- duplicate material number in one directory;
- regeneration of the same behaviour in place;
- missing terminating semicolon.

Usage:

```bash
tests/interface-contract/run.sh
```

The script sources `tests/lib/env.sh`, uses `MFRONT_BIN`, and works in a
private `${TMPDIR:-/tmp}` directory. It needs no solver or user-library
SDK.
