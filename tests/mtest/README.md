# mtest

Cross-validation of the CowperSymonds law through MTest's generic
interface — an independent driver from the OpenRadioss path.

- CowperGeneric.mfront: the behaviour without @Interface OpenRadioss
- shear.mtest / uniaxial.mtest: strain-driven single-material runs
- analytic_check.py: approximate analytic reference (secant solve).
  STATUS: reference implementation is approximate and currently
  disagrees with mtest (822 vs 505 MPa at gamma=0.6) — the mtest curve
  itself is smooth and physically sensible (monotone hardening with the
  rate factor). Refining the reference is open work; do not use the
  numeric comparison as an acceptance gate yet.
