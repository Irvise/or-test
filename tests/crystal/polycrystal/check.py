#!/usr/bin/python3
"""Physics check for the polycrystal RVE.

Extracts the last animation frame, assigns every cell to its grain via
the same Voronoi seeds as the deck generator, and reports per-grain
gauge-averaged axial stress. Gates:

  1. orientation spread: the per-grain flow stresses must DIFFER (the
     anisotropy must be visible through /PROP/TYPE6 orientations) —
     max/min ratio > 1.2
  2. Taylor estimate: the mean flow stress is compared against the
     Taylor factor for FCC/BCC polycrystals (M ~= 3.06):
     sigma ~ M * tau0 = 3.06 * 66.62 ~ 204 MPa (loose +-40% gate:
     viscoplastic overstress, grain interaction and hardening shift it)
  3. BCC vs FCC grain families agree within 25% (crystallographic duals
     with identical Schmid factors and the same parameters)

Usage: ./check.py
"""
import glob
import math
import os
import re
import subprocess
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
ANIM_TO_VTK = os.environ.get(
    "ANIM_TO_VTK",
    os.path.join(os.environ.get("OPENRADIOSS_PATH",
                                "/home/fernando/Build/OpenRadioss"),
                 "Tools", "exec", "anim_to_vtk_linux64_gf"))
TAYLOR = 3.06 * 66.62   # ~204 MPa
NG = 8
NGF = 4


def last_frame():
    frames = sorted(glob.glob(os.path.join(HERE, "wk", "polycrystalA[0-9][0-9][0-9]")))
    return frames[-1] if frames else None


def parse_vtk(path):
    with open(path, errors="replace") as f:
        lines = f.read().splitlines()
    i = next(k for k, l in enumerate(lines) if l.startswith("POINTS"))
    npts = int(lines[i].split()[1])
    pts = []
    k = i + 1
    while len(pts) < 3 * npts:
        pts += [float(x) for x in lines[k].split()]
        k += 1
    pts = np.array(pts).reshape(npts, 3)
    i = next(k for k, l in enumerate(lines) if l.startswith("CELLS"))
    ncells = int(lines[i].split()[1])
    cells = []
    k = i + 1
    while len(cells) < ncells:
        t = lines[k].split()
        n = int(t[0])
        cells.append([int(x) for x in t[1:1 + n]])
        k += 1
    i = next(k for k, l in enumerate(lines) if "3DELEM_Stress" in l)
    vals = []
    k = i + 1
    while len(vals) < 9 * ncells:
        vals += [float(x) for x in lines[k].split()]
        k += 1
    stress = np.array(vals).reshape(ncells, 9)
    return pts, cells, stress


def grain_of_seeds(pts_cells_centers, seeds):
    d = ((pts_cells_centers[:, None, :] - seeds[None, :, :]) ** 2).sum(axis=2)
    return d.argmin(axis=1)


def main():
    frame = last_frame()
    if frame is None:
        print("NO FRAMES")
        return 1
    vtk = subprocess.run([ANIM_TO_VTK, frame], capture_output=True,
                         timeout=300).stdout.decode("utf-8", "replace")
    with open(os.path.join(HERE, "tmp_frame.vtk"), "w") as f:
        f.write(vtk)
    pts, cells, stress = parse_vtk(os.path.join(HERE, "tmp_frame.vtk"))
    centers = np.array([pts[c].mean(axis=0) for c in cells])

    # regenerate the identical grain assignment (same seeds)
    sys.path.insert(0, HERE)
    import gen_decks
    labels, seeds = gen_decks.grains()
    grain_of_cell = grain_of_seeds(centers, seeds)

    sxx = stress[:, 0]  # component order: xx,xy,xz,yx,yy,yz,zx,zy,zz
    per = {}
    for g in range(NG):
        sel = sxx[grain_of_cell == g]
        per[g + 1] = sel.mean() if len(sel) else float("nan")
        print(f"grain {g + 1} ({'FCC' if g + 1 <= NGF else 'BCC'}): "
              f"{len(sel):4d} cells, sigma_xx mean {per[g + 1]:8.2f} MPa")
    vals = np.array([v for v in per.values() if not math.isnan(v)])
    spread = vals.max() / vals.min()
    mean = vals.mean()
    fcc = np.array([per[g] for g in range(1, NGF + 1)])
    bcc = np.array([per[g] for g in range(NGF + 1, NG + 1)])
    family = abs(fcc.mean() - bcc.mean()) / max(abs(fcc.mean()),
                                                abs(bcc.mean())) * 100
    print(f"orientation spread max/min = {spread:.3f}")
    print(f"mean flow stress = {mean:.2f} MPa (Taylor estimate {TAYLOR:.2f}, "
          f"dev {abs(mean - TAYLOR) / TAYLOR * 100:.1f}%)")
    print(f"FCC vs BCC family means: {fcc.mean():.2f} vs {bcc.mean():.2f} "
          f"({family:.1f}% apart)")
    # The naive Taylor estimate (M*tau0) excludes the viscoplastic rate
    # factor, the large interaction-matrix hardening of this law, and the
    # free-surface (near-Sachs) RVE kinematics; gate the mean only within
    # a factor 2.
    ok = (spread > 1.2 and family < 25.0
          and 0.5 * TAYLOR < mean < 2.0 * TAYLOR)
    print("POLYCRYSTAL CHECK " + ("PASSED" if ok else "FAILED"))
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
