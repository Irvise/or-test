# huang-erosion — crystal-law DPLA wired into a native failure model

Demonstrates the third erosion route for crystal laws: the law's
accumulated viscoplastic slip exposed as `USERBUF%DPLA` and consumed
by a native `/FAIL/JOHNSON` model.

- the wiring is ONE LINE in `HuangSingleCrystal.mfront`:
  `gc.setGlossaryName("EquivalentViscoplasticStrain")` — the interface
  maps the glossary to the law's `gc` state slot (PLAIDX) and exports
  `DPLA = gc(t+dt) - gc(t)` per call; no state-layout change, no
  re-validation of the law's numerics needed.
- `huang_001_*.rad`: the plain schmid [001] deck (414 cycles);
  `huerode_*.rad`: the same deck + `/FAIL/JOHNSON` (D1..D5 = 0.02).
  The element erodes at cycle 75 (EROSION CHECK PASSED: early
  termination vs the plain run).

Findings from the (abandoned) hexbar erosion attempt
(`../dogbone-hexa/erosion/`, not committed): the hexbar [111] deck at
50/s barely flows plastically with the Huang law (gc ~ 2e-4 over the
whole run — the response is nearly elastic), so no erosion occurs
there regardless of D; the single-brick 600/s deck is the right
demonstrator. NOTE: /FAIL/JOHNSON's D-parameters multiply as
(D1+D2 pdot*)(D3+D4 sig*)(D5+T*), so with D2..D5 = 0 the criterion
degenerates — keep all five D's equal and non-zero.

Suite: wired as `huang-erosion` in run_all.sh FULL=1.