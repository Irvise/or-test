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

TOOL = os.path.abspath(os.path.join(
    os.path.dirname(os.path.abspath(__file__)), "..", "..", "tools",
    "mfrontrun.py"))
ANIM_TO_VTK = os.environ.get(
    "ANIM_TO_VTK",
    os.path.join(os.environ.get("OPENRADIOSS_PATH",
                                "/home/fernando/Build/OpenRadioss"),
                 "Tools", "exec", "anim_to_vtk_linux64_gf"))
GAUGE = (8.0, 32.0)
RATIO_LO, RATIO_HI = 1.5 * 0.85, 1.5 * 1.15


def gauge_sigma_xx(anim_path):
    vtk = subprocess.run([ANIM_TO_VTK, anim_path], capture_output=True,
                         timeout=300).stdout.decode("utf-8", "replace")
    lines = vtk.splitlines()
    i = next(k for k, l in enumerate(lines) if l.startswith("POINTS"))
    npts = int(lines[i].split()[1])
    vals = []
    k = i + 1
    while len(vals) < 3 * npts:
        vals += [float(x) for x in lines[k].split()]
        k += 1
    pts = [(vals[j], vals[j + 1], vals[j + 2])
           for j in range(0, 3 * npts, 3)]
    i = next(k for k, l in enumerate(lines) if l.startswith("CELLS"))
    ncells = int(lines[i].split()[1])
    cells = []
    k = i + 1
    while len(cells) < ncells:
        t = lines[k].split()
        nv = int(t[0])
        if nv in (4, 8):
            cells.append([int(x) for x in t[1:1 + nv]])
        k += 1
    i = next(k for k, l in enumerate(lines) if "3DELEM_Stress" in l)
    sv = []
    k = i + 1
    while len(sv) < 9 * ncells:
        sv += [float(x) for x in lines[k].split()]
        k += 1
    sel = []
    for c, cell in enumerate(cells):
        cx = sum(pts[nn][0] for nn in cell) / len(cell)
        if GAUGE[0] < cx < GAUGE[1]:
            sel.append(sv[9 * c])
    return sum(sel) / len(sel), len(sel)


def cycles_energy(out_path):
    r = subprocess.run([sys.executable, TOOL, "metrics", out_path],
                       capture_output=True, text=True)
    d = dict(re.findall(r"(\w+)=([^ ]+)", r.stdout))
    return int(d["cycles"]), float(d["energy"])


def main():
    res = {}
    for variant in ("ax001", "ax111"):
        frames = sorted(glob.glob(f"hexbar_{variant}A[0-9][0-9][0-9]"))
        if not frames:
            print(f"NO FRAMES for {variant}")
            return 1
        s, n = gauge_sigma_xx(frames[-1])
        cyc, en = cycles_energy(f"hexbar_{variant}_0001.out")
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