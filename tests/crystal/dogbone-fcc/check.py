#!/usr/bin/env python3
"""Physics check for the GMSH single-crystal dogbone pairs.

Pulls the last animation frame of each run via anim_to_vtk, averages the
axial stress sigma_xx over the gauge section (18 < x < 42 mm), and gates
the Schmid ratio:

    sigma_gauge(ax111) / sigma_gauge(ax001) ~ 1.5

(FCC {111}<110>: m(001) = m(011) = 0.408, m(111) = 0.272). The isotropic
elastic constants make the elastic response identical, so the ratio
isolates the slip-system physics. Accepted within +-15%: the remainder is
rate-form (Ns^(1/n) viscoplastic overstress differs between orientations)
and hardening-interaction differences.

The vtk parsing / gauge averaging live in tests/tools/mfrontrun.py
(one stable parser for the whole suite; handles tet and brick cells).

Also reports the I-ENERGY ratio as a cross-check (same volume, same
kinematics -> energy ratio ~= mean stress ratio).

Usage: ./check.py   (after run.sh)
"""
import glob
import os
import re
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
TOOLDIR = os.path.abspath(os.path.join(HERE, "..", "..", "tools"))
sys.path.insert(0, TOOLDIR)
import mfrontrun  # noqa: E402

TOOL = os.path.join(TOOLDIR, "mfrontrun.py")
GAUGE = (18.0, 42.0)
RATIO_LO, RATIO_HI = 1.5 * 0.85, 1.5 * 1.15


def cycles_energy(out_path):
    r = subprocess.run([sys.executable, TOOL, "metrics", out_path],
                       capture_output=True, text=True)
    d = dict(re.findall(r"(\w+)=([^ ]+)", r.stdout))
    return int(d["cycles"]), float(d["energy"])


def main():
    res = {}
    for variant in ("ax001", "ax111"):
        frames = sorted(glob.glob(f"dogbone_{variant}A[0-9][0-9][0-9]"))
        if not frames:
            print(f"NO FRAMES for {variant}")
            return 1
        s, n = mfrontrun.gauge_sigma_xx(frames[-1], GAUGE)
        cyc, en = cycles_energy(f"dogbone_{variant}_0001.out")
        res[variant] = (s, n, cyc, en)
        print(f"{variant}: cycles={cyc} energy={en:.5g} "
              f"gauge sigma_xx={s:.4g} MPa ({n} elements)")
    r = res["ax111"][0] / res["ax001"][0]
    er = res["ax111"][3] / res["ax001"][3]
    print(f"Schmid ratio sigma111/sigma001 = {r:.3f} (ideal 1.5)")
    print(f"I-ENERGY ratio                 = {er:.3f}")
    ok = RATIO_LO <= r <= RATIO_HI
    print("SCHMID CHECK " + ("PASSED" if ok else "FAILED"))
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())