#!/usr/bin/env python3
"""Analytic gate for the isotropic-damage behaviour (MTest side).

The IsotropicDamageHookeOR law softens the Hooke stress by (1-d) with

    ee  = |eps| * sqrt(2(1+2 nu^2)/3)   (von Mises equivalent strain,
                                         uniaxial state)
    d   = 0                       for ee <= e0
          (ee - e0)/(ef - e0)     for e0 < ee < ef
          1                       for ee >= ef

Gates the MTest uniaxial run (mtest_gate.mtest, EXX 0 -> 1.2% in 1 ms)
against sigma = (1-d) E eps over the whole history.
"""
import sys

E, NU, E0, EF = 70000.0, 0.3, 0.004, 0.01
K = (2 * (1 + 2 * NU * NU) / 3) ** 0.5
TOL = 1e-4


def main():
    rows = []
    for l in open("mtest_gate.res"):
        if l.startswith("#") or not l.strip():
            continue
        rows.append([float(x) for x in l.split()])
    worst, we = 0.0, None
    for r in rows:
        e, s = r[1], r[7]
        ee = abs(e) * K
        d = 0.0 if ee <= E0 else (1.0 if ee >= EF else (ee - E0) / (EF - E0))
        s_an = (1 - d) * E * e
        if abs(s_an) < 1.0:
            continue  # noisy near-zero rows past full damage
        drel = abs(s - s_an) / abs(s_an)
        if drel > worst:
            worst, we = drel, (e, s, s_an)
    ok = worst < TOL
    print(f"damage mtest gate: worst rel diff {worst:.2e} at (eps,s,s_an)="
          f"{we} -> {'PASS' if ok else 'FAIL'}")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())