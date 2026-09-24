#!/usr/bin/env python3
"""Physics check for the LAW36 vs MFront-twin comparison.

Gates (after run.sh):
  - the mid-gauge stress evolution (frames 3, 5, 7, 9, 11): the two runs
    must agree within 2% per frame
  - the erosion counts at the last frame: identical element counts
  - the cycle counts: identical
"""
import glob
import os
import re
import subprocess
import sys

ANIM_TO_VTK = os.environ.get(
    "ANIM_TO_VTK",
    os.environ.get("ANIM_TO_VTK", os.path.join(os.environ.get("OPENRADIOSS_PATH", "/home/fernando/Build/OpenRadioss"), "Tools", "exec", "anim_to_vtk_linux64_gf")))
TOL_STRESS = 2.0  # percent
FRAMES = (3, 5, 7, 9, 11)


def cell_gauge(a):
    out = subprocess.run([ANIM_TO_VTK, a], capture_output=True,
                         timeout=120).stdout.decode()
    lines = out.splitlines()
    try:
        i = next(k for k, l in enumerate(lines) if l.startswith("POINTS"))
    except StopIteration:
        return None
    npts = int(lines[i].split()[1])
    nums = []
    k = i + 1
    while len(nums) < 3 * npts:
        try:
            nums += [float(x) for x in lines[k].split()]
        except ValueError:
            pass
        k += 1
    pts = [(nums[j], nums[j + 1], nums[j + 2]) for j in range(0, 3 * npts, 3)]
    try:
        i = next(k for k, l in enumerate(lines) if l.startswith("CELLS"))
    except StopIteration:
        return None
    ncells = int(lines[i].split()[1])
    cells = []
    k = i + 1
    while len(cells) < ncells:
        t = lines[k].split()
        nv = int(t[0])
        if nv in (3, 4):
            cells.append([int(x) for x in t[1:1 + nv]])
        k += 1
    if "TENSORS" not in out:
        return None
    i = next(k for k, l in enumerate(lines) if "3DELEM_Stress" in l)
    sv = []
    k = i + 1
    while len(sv) < 9 * ncells:
        try:
            sv += [float(x) for x in lines[k].split()]
        except ValueError:
            pass
        k += 1
    s = []
    for c, cell in enumerate(cells):
        cx = sum(pts[nn][0] for nn in cell) / len(cell)
        if 28 < cx < 34:
            s.append(sv[9 * c])
    return sum(s) / len(s) if s else None


def erosion_count(root):
    a = sorted(glob.glob(root + "A[0-9][0-9][0-9]"))[-1]
    out = subprocess.run([ANIM_TO_VTK, a], capture_output=True,
                         timeout=120).stdout.decode()
    i = out.find("EROSION_STATUS")
    if i < 0:
        return -1
    vals = []
    for l in out[i:].splitlines()[2:]:
        try:
            vals += [int(float(x)) for x in l.split()]
        except ValueError:
            if vals:
                break
        if len(vals) >= 1000:
            break
    return sum(1 for v in vals if v == 0)


def cycles_of(root):
    m = re.search(r"TOTAL NUMBER OF CYCLES\s+:\s+(\d+)",
                  open(f"{root}_0001.out", errors="ignore").read())
    return int(m.group(1)) if m else -1


def main():
    fail = 0
    # cycles
    c1, c2 = cycles_of("law36"), cycles_of("twin")
    print(f"cycles: law36={c1} twin={c2}")
    if c1 != c2:
        print("  CYCLES DIFFER")
        fail = 1
    # erosion
    e1, e2 = erosion_count("law36"), erosion_count("twin")
    print(f"eroded: law36={e1} twin={e2}")
    if e1 != e2:
        print("  EROSION COUNTS DIFFER")
        fail = 1
    # gauge stress
    worst = 0.0
    for f in FRAMES:
        s1 = cell_gauge(f"law36A{f:03d}")
        s2 = cell_gauge(f"twinA{f:03d}")
        if s1 is None or s2 is None:
            print(f"frame {f}: MISSING")
            fail = 1
            continue
        d = abs(s1 - s2) / max(1.0, abs(s1)) * 100.0
        worst = max(worst, d)
        print(f"frame {f}: gauge law36={s1:9.4g} twin={s2:9.4g} "
              f"({d:.2f}%)")
    print(f"worst gauge stress difference: {worst:.2f}%")
    if worst > TOL_STRESS:
        print("  STRESS GATE FAILED")
        fail = 1
    print("LAW36 COMPARISON CHECK " + ("PASSED" if fail == 0 else "FAILED"))
    return fail


if __name__ == "__main__":
    sys.exit(main())