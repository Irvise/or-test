# multi-material-matrix

Three MFront behaviours with **mixed formulations** in ONE dynamic user
library, each selected independently by `@OpenRadiossMaterialNumber` in
its own single-brick deck:

| law | behaviour | formulation | deck root | Ismstr |
|---|---|---|---|---|
| `/MAT/USER01` | `lib/ElasticityN1.mfront` | small-strain isotropic elasticity | `small_plast` | 1 |
| `/MAT/USER02` | `lib/OgdenN2.mfront` | finite-strain Ogden hyperelasticity | `mfront` | 10 |
| `/MAT/USER03` | `lib/OrthoHookeN3.mfront` | orthotropic elasticity (9 constants) | `ortho` | 1 |

The behaviours are numbered variants of `behaviours/`
`ElasticTest.mfront`, `Ogden.mfront` and `OrthoHooke.mfront`.  The
numbering keyword makes mfront emit `lecmuser01..03.f`,
`luser01..03.f` and the corresponding C wrappers
(`openradioss_luser01..03_interface`) from the same `mfront --build`
run, so a single `libraduser_linux64.so` serves all three laws.

## Layout

```
lib/
  ElasticityN1.mfront   USER01, small strain
  OgdenN2.mfront        USER02, finite strain (@DSL DefaultFiniteStrain)
  OrthoHookeN3.mfront   USER03, orthotropic
  build.sh              mfront --build + one build_userlib.bash
small_plast_0000/0001.rad   elastic brick      (adapted from kin/)
mfront_0000/0001.rad        finite-strain brick (adapted from ogden-fs/)
ortho_0000/0001.rad         orthotropic brick  (adapted from ortho-law/)
```

Each deck's `/PART` references material ID 1; the law number is the
`USERnn` suffix of the `/MAT/USERnn/1` card.

## Build and run

```bash
cd tests/single-element/multi-material-matrix
./run.sh
```

`run.sh` builds the library with `lib/build.sh` when it is missing or
older than a `.mfront` (mfront `--build` against the userlib SDK, then
`build_userlib.bash` with all three starter/engine pairs), then runs
each starter and engine directly in its own run directory
(`wk/elastic/`, `wk/fs/`, `wk/ortho/`) with a copy of the library.  It
does NOT use `run_test.sh`, which would rebuild a one-behaviour library
per deck.

The gate checks, per run:

- the starter wrote `<root>_0000_0001.rst`;
- the engine exited 0;
- the cycle table reports `TOTAL NUMBER OF CYCLES > 0`;
- `tests/tools/mfrontrun.py metrics` reports finite, non-zero final
  energy and stress;
- `openradioss_luser01/02/03_interface` are all defined in the library
  and none is left undefined;
- the three final stress tensors are pairwise distinct (the laws are
  actually dispatched, not all falling through to one routine).

## Expected result

Verified output (`./run.sh`):

```
elastic: cycles=7011 energy=29490   max|stress|=114.404
fs:      cycles=1097 energy=6904    max|stress|=52.8498
ortho:   cycles=763  energy=8.967e+06 max|stress|=31064.5
```

The finite-strain numbers match the `ogden-fs` baseline exactly
(1097 cycles, energy 6904), confirming that the numbered variant is
the same law and that the shared library dispatches to it.
