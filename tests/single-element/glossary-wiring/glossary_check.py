#!/usr/bin/env python3
"""Glossary-wiring gate: one law wiring all four failure channels.

- p (EquivalentPlasticStrain) -> USERBUF DPLA (consumed by /FAIL/JOHNSON)
- Broken (latches at p > pbrk) -> immediate element deletion
- Damage (ramps to 1 at pdam) -> deletion route (fires after Broken here)
- YieldStress -> engine SIGY (HEPH)

The stress history must follow the hardening law sy = A + H*(eps - A/E)
(pre-deletion frames; the deviation grows with the frame index because
the engine dt grows as the element softens and the anim frame falls
mid-cycle - quantization, not law error). The element must delete via
the Broken route (the first immediate route; /FAIL's OFF decay is
multi-cycle and Damage fires last).
"""
import glob
import os
import subprocess
import sys

ANIM_TO_VTK = os.environ.get(
    "ANIM_TO_VTK",
    os.environ.get("ANIM_TO_VTK", os.path.join(os.environ.get("OPENRADIOSS_PATH", "/home/fernando/Build/OpenRadioss"), "Tools", "exec", "anim_to_vtk_linux64_gf")))
E, A, H = 205000.0, 270.0, 20000.0
TOL = 6.0  # percent (dt-growth quantization allowance)


def frames():
    for a in sorted(glob.glob("glwireA[0-9][0-9][0-9]")):
        out = subprocess.run([ANIM_TO_VTK, a], capture_output=True,
                             timeout=120).stdout.decode()
        lines = out.splitlines()
        try:
            i = next(k for k, l in enumerate(lines)
                     if l.startswith("POINTS"))
        except StopIteration:
            continue
        npts = int(lines[i].split()[1])
        nums = []
        k = i + 1
        while len(nums) < 3 * npts:
            try:
                nums += [float(x) for x in lines[k].split()]
            except ValueError:
                pass
            k += 1
        eps = max(nums[2::3]) / 10.0 - 1.0
        if "3DELEM_Stress" not in out:
            yield a, eps, None
            continue
        i = next(k for k, l in enumerate(lines) if "3DELEM_Stress" in l)
        sv = []
        k = i + 1
        while len(sv) < 9:
            try:
                sv += [float(x) for x in lines[k].split()]
            except ValueError:
                pass
            k += 1
        yield a, eps, sv[8]


def main():
    fail = 0
    n_pre = 0
    deleted = False
    worst = 0.0
    we = None
    for a, eps, szz in frames():
        if szz is None:
            deleted = True
            print(f"{a}: eps={eps:.5f} deleted")
            continue
        if abs(szz) < 1.0:
            deleted = True
            continue
        n_pre += 1
        p_an = max(0.0, eps - A / E)
        sy_an = A + H * p_an
        d = abs(szz - sy_an) / max(1.0, sy_an) * 100.0
        if d > worst:
            worst, we = d, (a, eps, szz, sy_an)
    print(f"pre-deletion frames: {n_pre}, worst stress deviation "
          f"{worst:.2f}% at {we}")
    log = open("engine.log", errors="ignore").read() \
        if os.path.exists("engine.log") else ""
    brk = "deleted (Broken variable set)" in log
    print("deletion via Broken:", "YES" if brk else "NO")
    if n_pre < 2:
        print("  TOO FEW PRE-DELETION FRAMES")
        fail = 1
    if worst > TOL:
        print("  STRESS GATE FAILED")
        fail = 1
    if not brk or not deleted:
        print("  DELETION GATE FAILED")
        fail = 1
    print("GLOSSARY-WIRING CHECK " + ("PASSED" if fail == 0 else "FAILED"))
    return fail


if __name__ == "__main__":
    sys.exit(main())