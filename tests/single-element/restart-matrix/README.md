# Restart-continuity matrix

Restart continuity for three MFront/OpenRadioss formulations: a run is
stopped half-way, resumed from the phase-1 `.rst` file, and compared with
a single-shot full run.

| case | behaviour | starter / engine decks | root | phase Tstop | full Tstop |
|------|-----------|------------------------|------|-------------|------------|
| `ogden-fs` | `behaviours/Ogden.mfront` (finite strain, Ismstr=10) | `tests/single-element/ogden-fs/mfront_0000.rad`, `mfront_0001.rad` | `mfront` | 0.025 | 0.05 |
| `ortho` | `behaviours/OrthoHooke.mfront` (orthotropic) | `tests/single-element/ortho-law/ortho_0000.rad`, `ortho_0001.rad` | `ortho` | 0.0005 | 0.001 |
| `damage` | `behaviours/IsotropicDamageHookeOR.mfront` (damage/erosion) | `tests/single-element/damage/dmg_0000.rad`, `dmg_0001.rad` | `dmg` | 5.0e-4 | 1.0e-3 |

Run it from this directory:

```sh
./run.sh
```

The script sources `tests/lib/env.sh` through the repository root and
needs the usual environment (`MFRONT_BIN`, `OPENRADIOSS_PATH`,
`RAD_USERLIB_SDK_PATH`); nothing is hardcoded.

## Procedure per case

All work happens in `wk/<case>/`:

1. **p1** — copy the starter deck and generate a phase engine deck from
   the full engine deck (only the `Tstop` line after `/RUN/<root>/1` is
   replaced with the phase time). Run the standard `run_test.sh` with the
   behaviour, which builds `libraduser_linux64.so`, runs the starter and
   then the phase engine. It leaves the half-time restart
   `<root>_0001_0001.rst` in `wk/<case>/`.
2. **p2** — copy the user library and the phase-1 restart file. The
   engine pickup name for `/RUN/<root>/1` is `<root>_0000_0001.rst`, so
   the phase-1 file is placed under that name, the full engine deck is
   used, and the engine is run directly with `-nt 1`.
3. **pf** — the single-shot reference: the same engine invocation from
   the *starter's* `<root>_0000_0001.rst`, with the full engine deck.

The phase-1 `.rst` is the p2 pickup (renamed to the
`<root>_0000_0001.rst` name the engine expects); using the starter's
`.rst` for p2 as well would make p2 and pf identical and would not
exercise state restoration at the restart boundary.

Runs are serialized with `flock` on a lock file under `${TMPDIR:-/tmp}`,
because `wk/` is a fixed path: an overlapping suite run and manual run
would otherwise delete each other's work tree.

The p2 and pf comparison decks are copies of the full deck with
`/PRINT/1` so that the last cycle-table row is the final state (the
`mfrontrun.py pair` energy metric reads that row). p1 keeps the deck's
own print cadence.

## Gates

* `mfrontrun.py pair p2/<root>_0001.out pf/<root>_0001.out ... --tol 5,5,100`
  — final I-ENERGY and final-frame stress must agree within 5 %. The
  cycle tolerance is wide because a restarted engine renumbers its cycle
  table from zero for the new leg; cycle counts are therefore not
  comparable between p2 and pf.
* Cumulative cycle accounting, checked explicitly:
  `cycles(p1) + cycles(p2)` must equal `cycles(pf)` (1 % / 2-cycle
  allowance for the restart boundary).
* `damage` only: the p2 engine log must contain
  `** MFront/OpenRadioss: element ... deleted (Damage reached 1)`, so the
  resumed run reproduces the erosion seen in the single-shot run.

Note: `mfrontrun.py boundary` assumes the restarted run reports
cumulative cycle counts. OpenRadioss restarts report leg-local counts, so
the boundary tool is not used; the equivalent cumulative check above is
enforced instead.

## Layout after a run

```
wk/ogden-fs/   mfront_0000.rad, mfront_0001.rad (phase deck), libraduser_linux64.so,
               mfront_0001.out, mfront_0001_0001.rst, starter.log, engine.log, p1.log
wk/ogden-fs/p2/  full deck, pickup .rst, engine.log, mfront_0001.out, animations
wk/ogden-fs/pf/  single-shot reference (same files)
...
```

`wk/` is recreated on every run. `run.sh` exits non-zero if any gate
fails; the last line is `RESTART MATRIX CHECK PASSED` on success.
