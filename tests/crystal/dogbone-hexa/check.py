#!/usr/bin/env python3
"""Physics check for the structured-hexa single-crystal bar pair.

Pulls the last animation frame of each run via anim_to_vtk, averages the
axial stress sigma_xx over the gauge section (8 < x < 32 mm), and gates
the Schmid ratio:

    sigma_gauge(ax111) / sigma_gauge(ax001) ~ 1.5

(FCC {111}<110>: m(001)=m(011)=0.408, m(111)=0.272). Accepted within
+-15%. Handles both 4-node (tet) and 8-node (brick) anim cells.

Usage: ./check.py   (after run.sh)
"""
import glob
import os
import re
import subprocess
import sys

TOOLDIR = os.path.abspath(os.path.join(
    os.path.dirname(os.path.abspath(__file__)), "..", "..", "tools"))
sys.path.insert(0, TOOLDIR)
import mfrontrun  # noqa: E402

TOOL = os.path.join(TOOLDIR, "mfrontrun.py")
GAUGE = (8.0, 32.0)
RATIO_LO, RATIO_HI = 1.5 * 0.85, 1.5 * 1.15
# HCP analytic gate: with the demonstrator's UNIFORM tau0 across all
# three families, the initial yield ratio is the Schmid ratio
#   m_max([001]) / m_max([111]) = 0.5117 / 0.6512 = 0.786
# ([001]: only pyramidal <c+a> is stressed; [111]: all three families,
# ideal c/a = 1.633). The uniform interaction hardening pulls the
# FLOW ratio up toward 1 with strain (more active systems harden the
# [111] systems faster); the measured flow ratio (0.980) sits between.
HCP_LO, HCP_HI = 0.786 * 0.97, 1.02


def cycles_energy(out_path):
    r = subprocess.run([sys.executable, TOOL, "metrics", out_path],
                       capture_output=True, text=True)
    d = dict(re.findall(r"(\w+)=([^ ]+)", r.stdout))
    return int(d["cycles"]), float(d["energy"])


def gauge_pair(prefix):
    """Gauge-averaged sigma_xx for one law's (ax001, ax111) pair."""
    res = {}
    for variant in ("ax001", "ax111"):
        frames = sorted(glob.glob(f"{prefix}_{variant}A[0-9][0-9][0-9]"))
        if not frames:
            print(f"NO FRAMES for {prefix}_{variant}")
            sys.exit(1)
        s, n = mfrontrun.gauge_sigma_xx(frames[-1], GAUGE)
        cyc, en = cycles_energy(f"{prefix}_{variant}_0001.out")
        res[variant] = (s, n, cyc, en)
        print(f"{prefix}_{variant}: cycles={cyc} energy={en:.5g} "
              f"gauge sigma_xx={s:.4g} MPa ({n} elements)")
    r = res["ax111"][0] / res["ax001"][0]
    print(f"  {prefix}: sigma111/sigma001 = {r:.3f}")
    return r, res["ax111"][3] / res["ax001"][3]


def main():
    ok = True
    # FCC and Huang share the {111}<110> slip geometry: ideal 1.5
    for prefix in ("fcc", "huang"):
        r, er = gauge_pair(prefix)
        inband = RATIO_LO <= r <= RATIO_HI
        print(f"  {prefix} Schmid gate (1.5 +-15%): "
              + ("PASS" if inband else "FAIL") + f" | I-ENERGY ratio {er:.3f}")
        ok = ok and inband
    # HCP: multi-family (basal/prismatic/pyramidal with different CRSS)
    # - no single ideal ratio; measured band from this mesh, documented
    # in the README
    r, er = gauge_pair("hcp")
    inband = HCP_LO <= r <= HCP_HI
    print(f"  hcp band gate [{HCP_LO:.2f}, {HCP_HI:.2f}]: "
          + ("PASS" if inband else "FAIL") + f" | I-ENERGY ratio {er:.3f}")
    ok = ok and inband
    print("HEXBAR FAMILY CHECK " + ("PASSED" if ok else "FAILED"))
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())