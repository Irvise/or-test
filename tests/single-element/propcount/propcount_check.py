#!/usr/bin/env python3
"""Property-count gate: 40 material properties delivered as an array.

The deck provides the values 1..40 (two 20-char fields per line, with
comment lines interleaved - the list-directed READ crosses the
~80-char line boundary repeatedly). The law computes the index-weighted
sum s = sum(i * q[i]) = 22140 for the ordered deck and scales the
elastic stress by s/sref (= 1). Any ordering corruption or line-boundary
READ failure changes f and the response.

Gate: the run completes and the final-frame axial stress matches
E * eps(frame) within 2% (eps read from the node positions).
"""
import glob
import os
import subprocess
import sys

ANIM_TO_VTK = os.environ.get(
    "ANIM_TO_VTK",
    os.environ.get("ANIM_TO_VTK", os.path.join(os.environ.get("OPENRADIOSS_PATH", "/home/fernando/Build/OpenRadioss"), "Tools", "exec", "anim_to_vtk_linux64_gf")))
E = 205000.0


def main():
    anims = sorted(glob.glob("propcountA[0-9][0-9][0-9]"))
    if not anims:
        print("NO FRAMES")
        return 1
    a = anims[-1]
    out = subprocess.run([ANIM_TO_VTK, a], capture_output=True,
                         timeout=120).stdout.decode()
    lines = out.splitlines()
    i = next(k for k, l in enumerate(lines) if l.startswith("POINTS"))
    npts = int(lines[i].split()[1])
    nums = []
    k = i + 1
    while len(nums) < 3 * npts:
        try:
            nums += [float(x) for x in lines[k].split()]
        except ValueError:
            pass
        k += 1
    zmax = max(nums[2::3])
    eps = zmax / 10.0 - 1.0
    i = next(k for k, l in enumerate(lines) if "3DELEM_Stress" in l)
    sv = []
    k = i + 1
    while len(sv) < 9:
        try:
            sv += [float(x) for x in lines[k].split()]
        except ValueError:
            pass
        k += 1
    s_zz = sv[8]
    s_an = E * eps
    d = abs(s_zz - s_an) / abs(s_an) * 100.0
    print(f"eps_zz={eps:.5f} s_zz={s_zz:.5g} analytic={s_an:.5g} "
          f"({d:.2f}%)")
    ok = d < 2.0
    print("PROPCOUNT GATE " + ("PASSED" if ok else "FAILED"))
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())