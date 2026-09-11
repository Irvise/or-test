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

Also reports the I-ENERGY ratio as a cross-check (same volume, same
kinematics -> energy ratio ~= mean stress ratio).

Usage: ./check.py   (after run.sh)
"""
import glob
import os
import subprocess
import sys

TOOL = os.path.abspath(os.path.join(
    os.path.dirname(os.path.abspath(__file__)), "..", "..", "tools",
    "mfrontrun.py"))
ANIM_TO_VTK = os.environ.get(
    "ANIM_TO_VTK",
    os.path.join(os.environ.get("OPENRADIOSS_PATH",
                                "/home/fernando/Build/OpenRadioss"),
                 "Tools", "exec", "anim_to_vtk_linux64_gf"))
GAUGE = (18.0, 42.0)
RATIO_LO, RATIO_HI = 1.5 * 0.85, 1.5 * 1.15


def last_anim(directory):
    frames = sorted(glob.glob(os.path.join(directory, "dogbone_ax*A[0-9][0-9][0-9]")))
    return frames[-1] if frames else None


def gauge_sigma_xx(anim_path):
    """Gauge-section averaged sigma_xx from the anim frame."""
    vtk = subprocess.run([ANIM_TO_VTK, anim_path], capture_output=True,
                         timeout=300).stdout.decode("utf-8", "replace")
    lines = vtk.splitlines()
    # points
    i = next(k for k, l in enumerate(lines) if l.startswith("POINTS"))
    npts = int(lines[i].split()[1])
    pts = []
    k = i + 1
    while len(pts) < 3 * npts:
        pts += [float(x) for x in lines[k].split()]
        k += 1
    pts = [(pts[j], pts[j + 1], pts[j + 2]) for j in range(0, 3 * npts, 3)]
    # cells (4-node linear tets written by anim_to_vtk)
    i = next(k for k, l in enumerate(lines) if l.startswith("CELLS"))
    ncells = int(lines[i].split()[1])
    cells = []
    k = i + 1
    while len(cells) < ncells:
        t = lines[k].split()
        if int(t[0]) == 4:
            cells.append([int(x) for x in t[1:5]])
        k += 1
    # stress tensors (9 components per cell)
    i = next(k for k, l in enumerate(lines) if "3DELEM_Stress" in l)
    vals = []
    k = i + 1
    while len(vals) < 9 * ncells:
        vals += [float(x) for x in lines[k].split()]
        k += 1
    sxx = [vals[9 * c] for c in range(ncells)]
    # gauge filter by cell center
    sel = [sxx[c] for c in range(ncells)
           if GAUGE[0] < sum(pts[n][0] for n in cells[c]) / 4 < GAUGE[1]]
    return sum(sel) / len(sel), len(sel)


def cycles_energy(out_path):
    r = subprocess.run([sys.executable, TOOL, "metrics", out_path],
                       capture_output=True, text=True)
    d = dict(re.findall(r"(\w+)=([^ ]+)", r.stdout)) if False else None
    import re
    d = dict(re.findall(r"(\w+)=([^ ]+)", r.stdout))
    return int(d["cycles"]), float(d["energy"])


def main():
    res = {}
    for variant in ("ax001", "ax111"):
        anim = last_anim(".")
        # frames are named dogbone_ax<variant>A###
        frames = sorted(glob.glob(f"dogbone_{variant}A[0-9][0-9][0-9]"))
        if not frames:
            print(f"NO FRAMES for {variant}")
            return 1
        s, n = gauge_sigma_xx(frames[-1])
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
