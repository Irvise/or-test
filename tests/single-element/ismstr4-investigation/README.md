# Ismstr=4 user-law degradation investigation (A.2)

## Reproduction (law2-jc, JCRK, single brick, 3.5% confined tension+shear)

| metric | Ismstr=1 | Ismstr=4 (default) | gap |
|---|---|---|---|
| cycles (T=1e-3) | 695 | 717 | +3% |
| final I-ENERGY | 2.077e7 | 1.585e7 | -23.7% |
| last-frame stress | (see pair) | (see pair) | 39.4% max component |
| dt at cycle 0 | 1.439e-6 | 1.439e-6 | identical |
| dt at cycle 100 | 1.439e-6 (const) | 1.435e-6 | decaying |
| dt at cycle 700 | 1.439e-6 (const) | 1.339e-6 | -7% |

The dt decay starts from the FIRST cycles (not at a mid-run threshold)
and the energy gap is already ~9% at cycle 100 (10% strain).

## Engine mechanism (source-traced)

1. **JLAG is always 1 for solid user laws**: the starter sets
   `JLAG=1` for every non-ALE solid (`sgrtails.F:707-708`), and it is
   carried into `usermat_solid.F` (MTN==99 branch).
2. **Ismstr=4 keeps the small-strain bookkeeping machinery active**:
   `sforc3.F:833` — `IF (ISMSTR <= 3 .OR. (ISMSTR==4 .AND. JLAG>0))`
   calls `S8SAV3` ("Update the reference configuration") — the same
   call as Ismstr<=3 — while the formulation flag OFFG (element buffer)
   switches between small-strain (OFFG=1) and total-strain (OFFG=2,
   set by `sderi3.F:260` on negative Jacobian, `smallb3.F:65` on the
   ISMSTR=1/3 small-strain path) lifecycles.
3. **The strain increment passed to user laws under Ismstr=4** is the
   small-strain measure with the explicit 2nd-order Euler correction
   (`sdefo3.F:193-201`: `D -= dt/2 * E^2` terms, active when IMPL_S==0)
   while the reference-configuration update runs concurrently. The
   resulting DEPS differs from BOTH the pure small-strain measure
   (Ismstr=1) and the total-strain measure (Ismstr=10, where F is
   handed to the law directly).
4. **The interface's self-accumulated strain is measure-sensitive**: it
   sums DEPS into UVAR slots across cycles; under Ismstr=4 the summed
   measure does not correspond to either clean formulation, so the
   law's total strain — and with it the flow response — drifts.
   Isotropically-elastic volumetrics are partially masked by the mu
   replacement, but the deviatoric history diverges.
5. **The dt decay** (SSP path changes with the formulation lifecycle)
   additionally shifts the whole loading-rate history (717 vs 695
   cycles for the same end time).

## Conclusion

The divergence is an ENGINE-side formulation bookkeeping artifact for
user laws under the auto-switching flag. User laws receive a DEPS whose
measure is neither the clean small-strain nor the clean total-strain
measure, and the interface's self-accumulated strain faithfully sums
whatever arrives — it cannot compensate. Native laws are unaffected
(their internal handling is flag-independent, verified for LAW2).

**Recommendation (unchanged, now with mechanism)**: decks with
/MAT/USER1i laws should set Ismstr explicitly — 1 for small-strain
MFront laws, 10 (or 12) for finite-strain MFront laws. The interface
already aborts cleanly for finite-strain laws that receive an empty FPS
under Ismstr not in {10, 12}; small-strain laws have no such runtime
signal — hence this documentation.

## Possible follow-ups (not implemented)

- an interface-side starter-time check is not possible (the starter's
  LECMUSER does not read /PROP);
- an engine print when a USER99 law runs with Ismstr==4 would need an
  upstream change (candidate for an OpenRadioss contribution);
- quantifying the exact measure mismatch would require instrumenting
  the engine's OFFG/SMSTR state per cycle (MFRONT_OR_DEBUG dumps only
  cover the law-side inputs).

## Law-side detection feasibility (2026-09, closed: NOT possible)

Audited every channel the SDK exposes to a user law:

- `ULAWINTBUF` (law_userso.F): no formulation flag — NCYCLE/element
  ids, R frame, EPSP/EPS/FPS/UPS/DEPS, SIGO, RHO0/TEMP/DVOL, TB/BFRAC,
  SIGN/SIGV/DPLA only;
- `ENG_GET_LAW_USER_VAR_2` (eng_get_law_user_var.F): FPS/UPS/TEMP/
  DVOL/BFRAC + 80 reserved VAR slots, all BID (null) from the engine
  call site (usermat_solid.F:906). A stale
  `!DEC$ ATTRIBUTES REFERENCE :: ISMSTR` line lists ISMSTR, but the
  actual SUBROUTINE signature (line 198) does not take it;
- the starter's LECMUSER reads the /MAT card only (no /PROP, so no
  Ismstr — and Ismstr is per-/PROP anyway, not per-/MAT).

The only runtime discriminator is FPS != 0 (Ismstr in {10,12}), which
the interface already uses to abort finite-strain laws cleanly.
Ismstr=4 is indistinguishable from 1 at law level.

## Upstream contribution draft (engine-side print)

Minimal patch sketch, for filing against OpenRadioss (issue or PR):

```
! usermat_solid.F, MTN==99 branch entry (or the starter's LECMUSER
! successor): one-time notice when a user solid law runs with the
! auto-switching flag
IF (ISMSTR == 4 .AND. NCYCLE == 0) THEN
   CALL ANCMSG(MSGID=<new>, ANMODE=ANINFO,
        C1='/MAT/USER99', C2='Ismstr=4 (default): user laws receive a
        DEPS measure that is neither the clean small-strain nor the
        total-strain measure (JLAG=1 reference updates stay active);
        set Ismstr explicitly (1 for small-strain laws, 10/12 for
        finite-strain laws).')
END IF
```

Evidence to attach: this README (reproduction table, source trace,
dt-decay mechanism) and the deck pair in this directory
(ismstr1/ismstr4_0000/0001.rad). Suggested wording mirrors the
interface's own abort for finite-strain laws under Ismstr not in
{10,12}.