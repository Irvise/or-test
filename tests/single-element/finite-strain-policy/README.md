# finite-strain-policy

Finite-strain + volumetric-correction policy matrix.

`OgdenLog` is a copy of `behaviours/Ogden.mfront` whose volumetric
energy is

\[
W_v = \frac{K}{2}(\ln J)^2
\]

instead of the native-consistent `K/2 (J-1)^2`.  Its Cauchy pressure is
therefore measurably different from the density-based pressure
`K(1 - rho/rho0)` that the interface applies under the default `native`
policy.

The test runs the same law twice on the standard 5% uniaxial-strain
single-brick deck:

- `OgdenLogNative.mfront` — default `native` policy;
- `OgdenLogBehaviour.mfront` — `native` replacement disabled.

Both must terminate normally and the energy/stress must differ by at
least 2% (measured: ~9.8% energy, ~8.3% stress).

A second deck sets `Ismstr=12`.  The engine does not export `FPS` for
that flag, so the interface must abort through the FPS/Ismstr=10 guard.
The diagnostic must appear exactly once (the `FPSCHK` `SAVE` latch) and
the run must terminate cleanly, without a segfault.

Usage:

```bash
tests/single-element/finite-strain-policy/run.sh
```

The script sources `tests/lib/env.sh`; decks are copies of
`tests/single-element/ogden-fs/`.
