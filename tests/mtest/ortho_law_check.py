#!/usr/bin/env python3
"""Analytic gate for the OrthotropicLinearHardening (Hill-in-law) MTest
uniaxial runs (ortho_law_uni{x,y,z}.mtest).

Uniaxial strain-driven tension along material axis i: while elastic,
sigma = E_i*eps; after yield (sigma*sqrt(H_i) = s0 + R*p) the response
follows the closed form

    p(eps) = (eps - s0/(E_i*sqrt(H_i))) / (R/(E_i*sqrt(H_i)) + sqrt(H_i))
    sigma  = (s0 + R*p)/sqrt(H_i)

(valid for the tension branch; linear hardening, associated Hill flow
with n_i = sqrt(H_i) for uniaxial stress).
"""
import math
import sys

# the law's constants (behaviours/OrthotropicLinearHardeningOpenRadioss)
E = (7.8e4, 2.64233e5, 3.32e5)
NU = (0.13, 0.24, 0.18)
G = (4.8e4, 1.16418e5, 7.8e4)
# TFEL Hill convention (Lemaitre-Chaboche difference form):
#   seq^2 = H_F(s11-s22)^2 + H_G(s22-s33)^2 + H_H(s33-s11)^2
#           + 2 H_L s12^2 + 2 H_M s13^2 + 2 H_N s23^2
# Uniaxial stress along axis i: seq = sqrt(Hi_eff) * |sigma_i| with
#   Hi_eff(1) = H_F+H_H, Hi_eff(2) = H_F+H_G, Hi_eff(3) = H_G+H_H
# (verified empirically: seq/|sigma| = 2.1031 = sqrt(0.371+4.052)).
HF, HG, HH = 0.371, 0.629, 4.052
HEFF = (HF + HH, HF + HG, HG + HH)
S0, R = 150.0, 1.5e5
TOL = 1e-4  # relative

# MTest .res: col 1 = t, cols 2-7 = EXX..EZZ, cols 8-13 = SXX..SZY
# (TFEL stensor order XX YY ZZ XY XZ YZ); stress of interest per axis:
STR = (2, 3, 4)   # EXX EYY EZZ columns (1-based)
SIG = (8, 9, 10)  # SXX SYY SZZ


def analytic(eps, Ei, Hi):
    """Uniaxial stress response along axis i (tension branch)."""
    eps_y = S0 / (Ei * math.sqrt(Hi))
    if eps < eps_y:
        return Ei * eps
    p = (eps - eps_y) / (R / (Ei * math.sqrt(Hi)) + math.sqrt(Hi))
    return (S0 + R * p) / math.sqrt(Hi)


def main():
    fail = 0
    for ax, (si, hi, Ei) in enumerate(zip(STR, HEFF, E)):
        rows = []
        for l in open(f"ortho_law_uni{'xyz'[ax]}.res"):
            if l.startswith("#") or not l.strip():
                continue
            rows.append([float(x) for x in l.split()])
        sc = SIG[ax] - 1  # 0-based stress column for this axis
        worst, we = 0.0, None
        for r in rows:
            eps, s_m = r[si - 1], r[sc]
            s_a = analytic(eps, Ei, hi)
            if abs(s_m) < 1.0:
                continue  # noisy near-zero rows
            d = abs(s_m - s_a) / abs(s_a)
            if d > worst:
                worst, we = d, (eps, s_m, s_a)
        ok = worst < TOL
        print(f"uni{'xyz'[ax]}: worst rel diff {worst:.2e} "
              f"{'PASS' if ok else 'FAIL (at ' + str(we) + ')'}")
        fail += 0 if ok else 1
    print("ORTHO-LAW ANALYTIC CHECK " + ("PASSED" if fail == 0 else "FAILED"))
    return 0 if fail == 0 else 1


if __name__ == "__main__":
    sys.exit(main())