#!/usr/bin/env python3
"""Compare mtest shear.res against the analytic Cowper-Symonds viscoplastic
response (radial return, pure shear, constant strain rate 600 /s).
Reference implementation is approximate (secant solve per step); refine
before using as a strict acceptance test."""
import math, sys
ya, yb, yn, c, pexp = 180., 450., 0.5, 400., 5.
E, nu = 205000., 0.3
mu = E/(2*(1+nu))
gdot = 600.0
rows = [l.split() for l in open('shear.res') if not l.startswith('#') and l.strip()]
n = len(rows) - 1
dtl = 1e-3/n
p = 0.0
# integrate the same path as mtest (strain-driven, elastic-plastic split)
for i, r in enumerate(rows):
    gxy = float(r[4])
    sxy_e = mu*gxy
    seq = math.sqrt(3)*abs(sxy_e)
    lo, hi = 0., 1.0
    for _ in range(80):
        mid = 0.5*(lo+hi)
        sy = (ya + yb*(p+mid)**yn)*(1+((mid/dtl)/c)**(1/pexp))
        seq_el = math.sqrt(3)*mu*(gxy - math.sqrt(3)*(p+mid))
        if seq_el > sy: lo = mid
        else: hi = mid
    dp = 0.5*(lo+hi)
    p += dp
    sxy = mu*(gxy - math.sqrt(3)*p)   # epsp_xy = dp*sqrt(3)/2 -> gamma_p = 2*epsp_xy = dp*sqrt(3)
    mtest_sxy = float(r[10])
    print(f"EXY={gxy:.3f}  mtest={mtest_sxy:8.1f}  analytic={sxy:8.1f}")
